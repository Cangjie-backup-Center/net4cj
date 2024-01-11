package hnu.commons.net.ftp

import hnu.commons.net.util.closeQuietly
from std import socket.StreamingSocket
from std import socket.ServerSocket
from std import socket.TcpServerSocket
from std import socket.TcpSocket
from std import regex.Regex
from std import convert.Parsable
from std import io.StringReader
from std import io.BufferedInputStream
from std import io.BufferedOutputStream
from std import collection.HashMap
from std import collection.HashSet
from std import collection.Set
from std import os.getEnv
from std import random.Random

public class FTPClient <: FTP {

    //一个常数，表示FTP会话希望所有传输都发生在客户端（本地）和服务器之间，并且服务器应连接到客户端的数据端口以启动数据传输。
    //这是创建FTPClient实例时的默认数据连接模式。
    public static let ACTIVE_LOCAL_DATA_CONNECTION_MODE: Int64 = 0

    //一个常量，指示FTP会话希望所有传输都发生在两个远程服务器之间
    //并且客户端连接的服务器应连接到另一个服务器的数据端口以启动数据传输。
    public static let ACTIVE_REMOTE_DATA_CONNECTION_MODE: Int64 = 1

    //指示FTP会话期望所有传输发生在客户端（本地）和服务器之间并且服务器处于被动模式的常数，
    //要求客户端连接到服务器的数据端口以启动传输。
    public static let PASSIVE_LOCAL_DATA_CONNECTION_MODE: Int64 = 2

    /**
     * A constant indicating the FTP session is expecting all transfers to occur between two remote servers and that the server the client is connected to is in
     * passive mode, requiring the other server to connect to the first server's data port to initiate a data transfer.
     */
    public static let PASSIVE_REMOTE_DATA_CONNECTION_MODE: Int64 = 3

    private static let PARMS_PAT = Regex("(\\d{1,3},\\d{1,3},\\d{1,3},\\d{1,3}),(\\d{1,3}),(\\d{1,3})")

    private var dataConnectionMode: Int64
    private var dataTimeout: Duration
    private var passiveHost = ""
    private var passivePort: UInt16 = 0
    private var activeMinPort: UInt16 = 0
    private var activeMaxPort: UInt16 = 0

    private let random: Random = Random()

    private var bufferSize = 0 // buffersize for buffered data streams

    private var activeExternalHost: ?String = None
    /** overrides __activeExternalHost in EPRT/PORT commands. */
    private var reportActiveExternalHost: ?String = None
    /** The address to bind to on passive connections, if necessary. */
    private var passiveLocalHost: ?String = None

    private var fileType: Int64

    private var fileFormat: Int64 // fields are written, but currently not read
    private var fileStructure: Int64 // field is written, but currently not read
    private var fileTransferMode: Int64 // field is written, but currently not read

    private var remoteVerificationEnabled: Bool = false

    private var restartOffset: Int64 = 0

    private var parserFactory: FTPFileEntryParserFactory

    private var sendDataSocketBufferSize: Int64 = 0

    private var receiveDataSocketBufferSize: Int64 = 0

    private var listHiddenFiles: Bool = false

    private var useEPSVwithIPv4: Bool = false // whether to attempt EPSV with an IPv4 connection

    // __systemName is a cached value that should not be referenced directly
    // except when assigned in getSystemName and __initDefaults.
    private var systemName: String = ""

    // __entryParser is a cached value that should not be referenced directly
    // except when assigned in listFiles(String, String) and __initDefaults.
    private var entryParser: ?FTPFileEntryParser = None

    // Key used to create the parser; necessary to ensure that the parser type is not ignored
    private var entryParserKey: String

    private var configuration: FTPClientConfig

    // Listener used by store/retrieve methods to handle keepalive
    private var copyStreamListener: ?CopyStreamListener = None

    // How long to wait before sending another control keep-alive message
    private var controlKeepAliveTimeout: Duration = Duration.Zero;

    // How long to wait for keepalive message replies before continuing
    // Most FTP servers don't seem to support concurrent control and data connection usage
    private var controlKeepAliveReplyTimeout: Duration = Duration.second * 1;

    // Debug counts for NOOP acks
    private var cslDebug: Array<Int64> = []

    /**
     * Enable or disable replacement of internal IP in passive mode. Default enabled using {code NatServerResolverImpl}.
     */
    // private var passiveNatWorkaroundStrategy : HostnameResolver=  NatServerResolverImpl(this);

    /** Controls the automatic server encoding detection (only UTF-8 supported). */
    private var autodetectEncoding: Bool = false

    private var ipAddressFromPasvResponse: Bool = true

    /** Map of FEAT responses. If null, has not been initialized. */
    private var featuresMap: ?HashMap<String, Set<String>> = None

    static func parsePathname(reply: String): String {
        let param: String = reply[(REPLY_CODE_LEN + 1)..reply.size];
        if (param.startsWith("\"")) {
            let sb: StringBuilder = StringBuilder();
            var quoteSeen: Bool = false;
            // start after initial quote
            let param_temp = param[1..param.size];
            for (c in param_temp) {
                let ch: Char = Char(c);
                if (ch == '"') {
                    if (quoteSeen) {
                        sb.append(ch);
                        quoteSeen = false
                    } else {
                        // don't output yet, in case doubled
                        quoteSeen = true
                    }
                } else {
                    if (quoteSeen) { // found lone trailing quote within string
                        return sb.toString();
                    }
                    sb.append(ch); // just another character
                }
            }
            if (quoteSeen) { // found lone trailing quote at end of string
                return sb.toString();
            }
        }
        // malformed reply, return all after reply code and space
        return param;
    }

    public init() {
        dataConnectionMode = PASSIVE_LOCAL_DATA_CONNECTION_MODE
        dataTimeout = Duration.Zero
        activeMinPort = 0
        activeMaxPort = 0
        fileType = FTP.ASCII_FILE_TYPE
        fileStructure = FTP.FILE_STRUCTURE
        fileFormat = FTP.NON_PRINT_TEXT_FORMAT
        fileTransferMode = FTP.STREAM_TRANSFER_MODE
        restartOffset = 0
        systemName = ""
        entryParser = None
        entryParserKey = ""
        featuresMap = None
        autodetectEncoding = false
        configuration = FTPClientConfig()
        parserFactory = DefaultFTPFileEntryParserFactory()
    }

    public func login(username: String, password: String): Bool {
        user(username)

        if (FTPReply.isPositiveCompletion(_replyCode)) {
            return true
        }

        if (!FTPReply.isPositiveIntermediate(_replyCode)) {
            return false
        }

        return FTPReply.isPositiveCompletion(pass(password))
    }

    protected func _parsePassiveModeReply(reply: String) {
        let m = PARMS_PAT.matcher(reply)

        if (let Some(data) <- m.find()) {
            let h = data.matchStr(1)

            let pasvHost = if (h == "0.0.0.0") {
                _socket_.getOrThrow().remoteAddress.hostAddress
            } else {
                h.replace(",", ".")
            }

            var pasvPort: UInt16 = 0
            try {
                let oct1 = UInt16.parse(data.matchStr(2))
                let oct2 = UInt16.parse(data.matchStr(3))
                pasvPort = oct1 << 8 | oct2
            } catch (e: IllegalArgumentException) {
                throw MalformedServerReplyException("Could not parse passive host information.\nServer Reply: ${reply}")
            }

            this.passiveHost = pasvHost
            this.passivePort = pasvPort
        } else {
            throw MalformedServerReplyException("Could not parse passive host information.\nServer Reply: ${reply}")
        }
    }

    protected func _openDataConnection_(command: String, arg: ?String): ?StreamingSocket {
        var socket: ?StreamingSocket = None
        match (dataConnectionMode) {
            case ACTIVE_LOCAL_DATA_CONNECTION_MODE => try (server = TcpServerSocket(bindAt: 0)) { // TODO 解构server socket的创建
                server.bind()

                if (!FTPReply.isPositiveCompletion(
                    port(SocketAddress(getReportHostAddress(), server.localAddress.port)))) {
                    return None
                }

                if (!FTPReply.isPositivePreliminary(sendCommand(command, arg))) {
                    return None
                }
                // TODO 参数验证和设置
                socket = server.accept()
            }
            case PASSIVE_LOCAL_DATA_CONNECTION_MODE =>
                if (pasv() != FTPReply.ENTERING_PASSIVE_MODE) {
                    return None
                }
                _parsePassiveModeReply(_replyLines.get(0).getOrThrow())
                socket = super._socketFactory_.createSocket(SocketAddress(passiveHost, passivePort))
                (socket.getOrThrow() as TcpSocket).getOrThrow().connect()

                if (!FTPReply.isPositivePreliminary(sendCommand(command, arg))) {
                    socket.getOrThrow().close();
                    return None
                }

            case _ => return None
        }

        return socket
    }

    public func completePendingCommand(): Bool {
        return FTPReply.isPositiveCompletion(getReply());
    }

    func createParser(parserKey: ?String): Unit {
        entryParser = DefaultFTPFileEntryParser()
    }

    /**
     * Deletes a file on the FTP server.
     *
     * @param pathname The pathname of the file to be deleted.
     * @return True if successfully completed, false if not.
     */
    public func deleteFile(pathname: String): Bool {
        return FTPReply.isPositiveCompletion(dele(pathname))
    }

    /**
     * Closes the connection to the FTP server and restores connection parameters to the default values.
     *
     */
    public override func disconnect(): Unit {
        super.disconnect()
        initDefaults()
    }

    /**
     * Issue a command and wait for the reply.
     * <p>
     * Should only be used with commands that return replies on the command channel - do not use for LIST, NLST, MLSD etc.
     *
     * @param command The command to invoke
     * @param params  The parameters string, may be {@code null}
     * @return True if successfully completed, false if not, in which case call {@link #getReplyCode()} or {@link #getReplyString()} to get the reason.
     *
     * @throws IOException If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     * @since 3.0
     */
    public func doCommand(command: String, params: String): Bool {
        return FTPReply.isPositiveCompletion(sendCommand(command, params));
    }

    /**
     * Issue a command and wait for the reply, returning it as an array of strings.
     * <p>
     * Should only be used with commands that return replies on the command channel - do not use for LIST, NLST, MLSD etc.
     *
     * @param command The command to invoke
     * @param params  The parameters string, may be {@code null}
     * @return The array of replies, or {@code null} if the command failed, in which case call {@link #getReplyCode()} or {@link #getReplyString()} to get the
     *         reason.
     *
     * @throws IOException If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     * @since 3.0
     */
    public func doCommandAsStrings(command: String, params: String): ?Array<String> {
        let success = FTPReply.isPositiveCompletion(sendCommand(command, params));
        if (success) {
            return getReplyStrings()
        }
        return None
    }

    /**
     * Sets the current data connection mode to <code>ACTIVE_LOCAL_DATA_CONNECTION_MODE</code>. No communication with the FTP server is conducted, but this
     * causes all future data transfers to require the FTP server to connect to the client's data port. Additionally, to accommodate differences between socket
     * implementations on different platforms, this method causes the client to issue a PORT command before every data transfer.
     */
    public func enterLocalActiveMode(): Unit {
        dataConnectionMode = ACTIVE_LOCAL_DATA_CONNECTION_MODE
        passiveHost = ""
        passivePort = 0
    }

    /**
     * Sets the current data connection mode to <code> PASSIVE_LOCAL_DATA_CONNECTION_MODE </code>. Use this method only for data transfers between the client
     * and server. This method causes a PASV (or EPSV) command to be issued to the server before the opening of every data connection, telling the server to
     * open a data port to which the client will connect to conduct data transfers. The FTPClient will stay in <code> PASSIVE_LOCAL_DATA_CONNECTION_MODE </code>
     * until the mode is changed by calling some other method such as {@link #enterLocalActiveMode enterLocalActiveMode() }
     * <p>
     * <b>N.B.</b> currently calling any connect method will reset the mode to ACTIVE_LOCAL_DATA_CONNECTION_MODE.
     */
    public func enterLocalPassiveMode(): Unit {
        dataConnectionMode = PASSIVE_LOCAL_DATA_CONNECTION_MODE
        // These will be set when just before a data connection is opened
        // in _openDataConnection_()
        passiveHost = ""
        passivePort = 0
    }

    /**
     * Sets the current data connection mode to <code> ACTIVE_REMOTE_DATA_CONNECTION </code>. Use this method only for server to server data transfers. This
     * method issues a PORT command to the server, indicating the other server and port to which it should connect for data transfers. You must call this method
     * before EVERY server to server transfer attempt. The FTPClient will NOT automatically continue to issue PORT commands. You also must remember to call
     * {@link #enterLocalActiveMode enterLocalActiveMode() } if you wish to return to the normal data connection mode.
     *
     * @param host The passive mode server accepting connections for data transfers.
     * @param port The passive mode server's data port.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func enterRemoteActiveMode(address: SocketAddress): Bool {
        if (FTPReply.isPositiveCompletion(port(address))) {
            dataConnectionMode = ACTIVE_REMOTE_DATA_CONNECTION_MODE
            passiveHost = ""
            passivePort = 0
            return true
        }
        return false
    }

    /**
     * Sets the current data connection mode to <code> PASSIVE_REMOTE_DATA_CONNECTION_MODE </code>. Use this method only for server to server data transfers.
     * This method issues a PASV command to the server, telling it to open a data port to which the active server will connect to conduct data transfers. You
     * must call this method before EVERY server to server transfer attempt. The FTPClient will NOT automatically continue to issue PASV commands. You also must
     * remember to call {@link #enterLocalActiveMode enterLocalActiveMode() } if you wish to return to the normal data connection mode.
     *
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func enterRemotePassiveMode(): Bool {
        if (pasv() != FTPReply.ENTERING_PASSIVE_MODE) {
            return false
        }

        dataConnectionMode = PASSIVE_REMOTE_DATA_CONNECTION_MODE
        _parsePassiveModeReply(_replyLines[0])
        return true;
    }

    /**
     * Queries the server for supported features. The server may reply with a list of server-supported extensions. For example, a typical client-server
     * interaction might be (from RFC 2389):
     *
     * <pre>
        C&gt; feat
        S&gt; 211-Extensions supported:
        S&gt;  MLST size*;create;modify*;perm;media-type
        S&gt;  SIZE
        S&gt;  COMPRESSION
        S&gt;  MDTM
        S&gt; 211 END
     * </pre>
     *
     * @see <a href="http://www.faqs.org/rfcs/rfc2389.html">http://www.faqs.org/rfcs/rfc2389.html</a>
     * @return True if successfully completed, false if not.
     * @throws IOException on error
     * @since 2.2
     */
    public func features(): Bool {
        return FTPReply.isPositiveCompletion(feat());
    }

    /**
     * Queries the server for a supported feature, and returns its value (if any). Caches the parsed response to avoid resending the command repeatedly.
     *
     * @param feature the feature to check
     *
     * @return if the feature is present, returns the feature value or the empty string if the feature exists but has no value. Returns {@code null} if the
     *         feature is not found or the command failed. Check {@link #getReplyCode()} or {@link #getReplyString()} if so.
     * @throws IOException on error
     * @since 3.0
     */
    public func featureValue(feature: String): ?String {
        let values = featureValues(feature)

        if (let Some(v) <- values) {
            return v[0]
        }
        return None
    }

    /**
     * Queries the server for a supported feature, and returns its values (if any). Caches the parsed response to avoid resending the command repeatedly.
     *
     * @param feature the feature to check
     *
     * @return if the feature is present, returns the feature values (empty array if none) Returns {@code null} if the feature is not found or the command
     *         failed. Check {@link #getReplyCode()} or {@link #getReplyString()} if so.
     * @throws IOException on error
     * @since 3.0
     */
    public func featureValues(feature: String): ?Array<String> {
        if (!initFeatureMap()) {
            return None
        }
        let entries = featuresMap.getOrThrow().get(feature.toAsciiUpper())
        if (entries.isSome()) {
            return entries.getOrThrow().toArray()
        }
        return None
    }

    /**
     * Gets the client port for active mode.
     *
     * @return The client port for active mode.
     */
    func getActivePort(): UInt16 {
        if (activeMinPort > 0 && activeMaxPort >= activeMinPort) {
            if (activeMaxPort == activeMinPort) {
                return activeMaxPort;
            }
            // Get a random port between the min and max port range
            return random.nextUInt16(activeMaxPort - activeMinPort + 1) + activeMinPort
        }
        // default port
        return 0;
    }

    private func getBufferedInputStream(inputStream: InputStream): InputStream {
        if (bufferSize > 0) {
            return BufferedInputStream(inputStream, bufferSize)
        }
        return BufferedInputStream(inputStream)
    }

    private func getBufferedOutputStream(outputStream: OutputStream): OutputStream {
        if (bufferSize > 0) {
            return BufferedOutputStream(outputStream, bufferSize)
        }
        return BufferedOutputStream(outputStream)
    }

    /**
     * Retrieve the current internal buffer size for buffered data streams.
     *
     * @return The current buffer size.
     */
    public func getBufferSize(): Int64 {
        return bufferSize
    }

    /**
     * Gets how long to wait for control keep-alive message replies.
     *
     * @return wait time.
     */
    public func getControlKeepAliveReplyTimeoutDuration(): Duration {
        // return controlKeepAliveReplyTimeout;
        return Duration.second
    }

    /**
     * Gets the time to wait between sending control connection keepalive messages when processing file upload or download.
     * <p>
     * See the class Javadoc section "Control channel keep-alive feature"
     * </p>
     *
     * @return the duration between keepalive messages.
     */
    public func getControlKeepAliveTimeoutDuration(): Duration {
        // return controlKeepAliveTimeout;
        return Duration.second
    }

    /**
     * Obtain the currently active listener.
     *
     * @return the listener, may be {@code null}
     * @since 3.0
     */
    public func getCopyStreamListener(): CopyStreamListener {
        return copyStreamListener.getOrThrow()
    }

    /**
     * Returns the current data connection mode (one of the <code> _DATA_CONNECTION_MODE </code> constants).
     *
     * @return The current data connection mode (one of the <code> _DATA_CONNECTION_MODE </code> constants).
     */
    public func getDataConnectionMode() {
        return dataConnectionMode
    }

    /**
     * Gets the timeout to use when reading from the data connection. This timeout will be set immediately after opening the data connection, provided that the
     * value is &ge; 0.
     * <p>
     * <b>Note:</b> the timeout will also be applied when calling accept() whilst establishing an active local data connection.
     * </p>
     *
     * @return The default timeout used when opening a data connection socket. The value 0 means an infinite timeout.
     * @since 3.9.0
     */
    public func getDataTimeout() {
        return dataTimeout;
    }

    /**
     * Gets the host address for active mode; allows the local address to be overridden.
     *
     * @return __activeExternalHost if non-null, else getLocalAddress()
     * @see #setActiveExternalIPAddress(String)
     */
    func getHostAddress() {
        if (activeExternalHost.isSome()) {
            return activeExternalHost.getOrThrow()
        }
        // default local address
        return super.localAddress.hostAddress
    }

    /**
     * @param pathname the initial pathname
     * @return the adjusted string with "-a" added if necessary
     */
    protected func getListArguments(pathname: ?String): ?String {
        if (getListHiddenFiles()) {
            if (let Some(p) <- pathname) {
                return "-a ${p}"
            }
            return "-a";
        }
        return pathname
    }

    /**
     * @see #setListHiddenFiles(boolean)
     * @return the current state
     * @since 2.0
     */
    public func getListHiddenFiles(): Bool {
        return this.listHiddenFiles
    }

    /**
     * Issue the FTP MDTM command (not supported by all servers) to retrieve the last modification time of a file. The modification string should be in the ISO
     * 3077 form "yyyyMMDDhhmmss(.xxx)?". The timestamp represented should also be in GMT, but not all FTP servers honor this.
     *
     * @param pathname The file path to query.
     * @return A string representing the last file modification time in <code>yyyyMMDDhhmmss</code> format.
     * @throws IOException if an I/O error occurs.
     * @since 2.0
     */
    public func getModificationTime(pathname: String): ?String {
        if (FTPReply.isPositiveCompletion(mdtm(pathname))) {
            // skip the return code (e.g. 213) and the space
            return getReplyString(0).getOrThrow()[4..]
        }
        return None
    }

    /**
     * Returns the hostname or IP address (in the form of a string) returned by the server when entering passive mode. If not in passive mode, returns null.
     * This method only returns a valid value AFTER a data connection has been opened after a call to {@link #enterLocalPassiveMode enterLocalPassiveMode()}.
     * This is because FTPClient sends a PASV command to the server only just before opening a data connection, and not when you call
     * {@link #enterLocalPassiveMode enterLocalPassiveMode()}.
     *
     * @return The passive host name if in passive mode, otherwise null.
     */
    public func getPassiveHost() {
        return passiveHost;
    }

    /**
     * Sets the local IP address in passive mode. Useful when there are multiple network cards.
     *
     * @return The local IP address in passive mode.
     */
    public func getPassiveLocalIPAddress() {
        return this.passiveLocalHost;
    }

    /**
     * If in passive mode, returns the data port of the passive host. This method only returns a valid value AFTER a data connection has been opened after a
     * call to {@link #enterLocalPassiveMode enterLocalPassiveMode()}. This is because FTPClient sends a PASV command to the server only just before opening a
     * data connection, and not when you call {@link #enterLocalPassiveMode enterLocalPassiveMode()}.
     *
     * @return The data port of the passive server. If not in passive mode, undefined.
     */
    public func getPassivePort() {
        return passivePort;
    }

    /**
     * Retrieve the value to be used for the data socket SO_RCVBUF option.
     *
     * @return The current buffer size.
     * @since 3.3
     */
    public func getReceiveDataSocketBufferSize() {
        return receiveDataSocketBufferSize;
    }

    /**
     * Gets the reported host address for active mode EPRT/PORT commands; allows override of {@link #getHostAddress()}.
     *
     * Useful for FTP Client behind Firewall NAT.
     *
     * @return __reportActiveExternalHost if non-null, else getHostAddress();
     */
    func getReportHostAddress() {
        if (reportActiveExternalHost.isSome()) {
            return reportActiveExternalHost.getOrThrow()
        }
        return getHostAddress();
    }

    /**
     * Fetches the restart offset.
     *
     * @return offset The offset into the remote file at which to start the next file transfer.
     */
    public func getRestartOffset() {
        return restartOffset;
    }

    /**
     * Retrieve the value to be used for the data socket SO_SNDBUF option.
     *
     * @return The current buffer size.
     */
    public func getSendDataSocketBufferSize() {
        return sendDataSocketBufferSize;
    }

    /**
     * Issue the FTP SIZE command to the server for a given pathname. This should produce the size of the file.
     *
     * @param pathname the file name
     *
     * @return The size information returned by the server; {@code null} if there was an error
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     * @since 3.7
     */
    public func getSize(pathname: String): ?String {
        if (FTPReply.isPositiveCompletion(size(pathname))) {
            return getReplyString(0).getOrThrow()[4..] // skip the return code (e.g. 213) and the space
        }
        return None
    }

    /**
     * Issue the FTP STAT command to the server.
     *
     * @return The status information returned by the server.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func getStatus(): ?String {
        if (FTPReply.isPositiveCompletion(stat())) {
            return getReplyString();
        }
        return None
    }

    /**
     * Issue the FTP STAT command to the server for a given pathname. This should produce a listing of the file or directory.
     *
     * @param pathname the file name
     *
     * @return The status information returned by the server.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func getStatus(pathname: String): ?String {
        if (FTPReply.isPositiveCompletion(stat(pathname))) {
            return getReplyString();
        }
        return None
    }

    /**
     * Fetches the system type from the server and returns the string. This value is cached for the duration of the connection after the first call to this
     * method. In other words, only the first time that you invoke this method will it issue a SYST command to the FTP server. FTPClient will remember the value
     * and return the cached value until a call to disconnect.
     * <p>
     * If the SYST command fails, and the system property {@link #FTP_SYSTEM_TYPE_DEFAULT} is defined, then this is used instead.
     *
     * @return The system type obtained from the server. Never null.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server (and the
     *                                      default system type property is not defined)
     */
    public func getSystemType(): String {
        // if (syst() == FTPReply.NAME_SYSTEM_TYPE)
        // Technically, we should expect a NAME_SYSTEM_TYPE response, but
        // in practice FTP servers deviate, so we soften the condition to
        // a positive completion.
        if (systemName == "") {
            if (FTPReply.isPositiveCompletion(syst())) {
                // Assume that response is not empty here (cannot be null)
                systemName = _replyLines[_replyLines.size - 1][4..]
            } else {
                throw IOException("Unable to determine system type - response: " + getReplyString())
            }
        }
        return systemName
    }

    /**
     * Queries the server for a supported feature. Caches the parsed response to avoid resending the command repeatedly.
     *
     * @param feature the name of the feature; it is converted to upper case.
     * @return {@code true} if the feature is present, {@code false} if the feature is not present or the {@link #feat()} command failed. Check
     *         {@link #getReplyCode()} or {@link #getReplyString()} if it is necessary to distinguish these cases.
     *
     * @throws IOException on error
     * @since 3.0
     */
    public func hasFeature(feature: String): Bool {
        if (!initFeatureMap()) {
            return false
        }
        return featuresMap.getOrThrow().contains(feature.toAsciiUpper())
    }

    /**
     * Queries the server for a supported feature with particular value, for example "AUTH SSL" or "AUTH TLS". Caches the parsed response to avoid resending the
     * command repeatedly.
     *
     * @param feature the name of the feature; it is converted to upper case.
     * @param value   the value to find.
     *
     * @return {@code true} if the feature is present, {@code false} if the feature is not present or the {@link #feat()} command failed. Check
     *         {@link #getReplyCode()} or {@link #getReplyString()} if it is necessary to distinguish these cases.
     *
     * @throws IOException on error
     * @since 3.0
     */
    public func hasFeature(feature: String, value: String): Bool {
        if (!initFeatureMap()) {
            return false
        }
        let entries = featuresMap.getOrThrow().get(feature.toAsciiUpper())
        if (entries.isSome()) {
            return entries.getOrThrow().contains(value)
        }
        return false
    }

    private func initDefaults(): Unit {
        dataConnectionMode = ACTIVE_LOCAL_DATA_CONNECTION_MODE
        passiveHost = ""
        passivePort = 0
        activeExternalHost = None
        reportActiveExternalHost = None
        activeMinPort = 0
        activeMaxPort = 0
        fileType = FTP.ASCII_FILE_TYPE
        fileStructure = FTP.FILE_STRUCTURE
        fileFormat = FTP.NON_PRINT_TEXT_FORMAT
        fileTransferMode = FTP.STREAM_TRANSFER_MODE
        restartOffset = 0
        systemName = ""
        entryParser = None
        entryParserKey = ""
        featuresMap = None
    }

    /*
     * Create the feature map if not already created.
     */
    private func initFeatureMap(): Bool {
        if (featuresMap.isNone()) {
            // Don't create map here, because next line may throw exception
            let replyCode = feat()
            if (replyCode == FTPReply.NOT_LOGGED_IN) { // 503
                return false; // NET-518; don't create empty map
            }
            let success = FTPReply.isPositiveCompletion(replyCode)
            // init the map here, so we don't keep trying if we know the command will fail
            featuresMap = HashMap<String, Set<String>>()
            if (!success) {
                return false;
            }
            for (line in _replyLines) {
                if (line.startsWith(" ")) { // it's a FEAT entry
                    var key: String
                    var value = ""
                    let varsep = line.indexOf(b' ', 1)
                    if (let Some(varsep) <- varsep) {
                        key = line[1..varsep]
                        value = line[varsep..]
                    } else {
                        key = line[1..]
                    }
                    key = key.toAsciiUpper()
                    var entries = featuresMap.getOrThrow().get(key)
                    if (entries.isNone()) {
                        entries = HashSet<String>()
                    }
                    entries.getOrThrow().put(value)
                }
            }
        }
        return true;
    }

    /**
     * Using the default autodetect mechanism, initialize an FTPListParseEngine object containing a raw file information for the current working directory on
     * the server This information is obtained through the LIST command. This object is then capable of being iterated to return a sequence of FTPFile objects
     * with information filled in by the <code> FTPFileEntryParser </code> used.
     * <p>
     * This method differs from using the listFiles() methods in that expensive FTPFile objects are not created until needed which may be an advantage on large
     * lists.
     *
     * @return A FTPListParseEngine object that holds the raw information and is capable of providing parsed FTPFile objects, one for each file containing
     *         information contained in the given path in the format determined by the <code> parser </code> parameter. Null will be returned if a data
     *         connection cannot be opened. If the current working directory contains no files, an empty array will be the return.
     *
     * @throws FTPConnectionClosedException                                    If the FTP server prematurely closes the connection as a result of the client
     *                                                                         being idle or some other reason causing the server to send FTP reply code 421.
     *                                                                         This exception may be caught either as an IOException or independently as itself.
     * @throws IOException                                                     If an I/O error occurs while either sending a command to the server or receiving
     *                                                                         a reply from the server.
     * @throws org.apache.commons.net.ftp.parser.ParserInitializationException Thrown if the autodetect mechanism cannot resolve the type of system we are
     *                                                                         connected with.
     * @see FTPListParseEngine
     */
    public func initiateListParsing(): FTPListParseEngine {
        return initiateListParsing(None)
    }

    /**
     * private method through which all listFiles() and initiateListParsing methods pass once a parser is determined.
     *
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     * @see FTPListParseEngine
     */
    private func initiateListParsing(parser: FTPFileEntryParser, pathname: ?String): FTPListParseEngine {
        let socket = _openDataConnection_(FTPCmd.LIST, getListArguments(pathname))

        let engine = FTPListParseEngine(parser, configuration)
        if (socket.isNone()) {
            return engine
        }

        try {
            engine.readServerList(socket.getOrThrow())
        } finally {
            closeQuietly(socket)
        }

        completePendingCommand()
        return engine;
    }

    /**
     * Using the default autodetect mechanism, initialize an FTPListParseEngine object containing a raw file information for the supplied directory. This
     * information is obtained through the LIST command. This object is then capable of being iterated to return a sequence of FTPFile objects with information
     * filled in by the <code> FTPFileEntryParser </code> used.
     * <p>
     * The server may or may not expand glob expressions. You should avoid using glob expressions because the return format for glob listings differs from
     * server to server and will likely cause this method to fail.
     * <p>
     * This method differs from using the listFiles() methods in that expensive FTPFile objects are not created until needed which may be an advantage on large
     * lists.
     *
     * <pre>
     * FTPClient f = FTPClient();
     * f.connect(server);
     * f.login(username, password);
     * FTPListParseEngine engine = f.initiateListParsing(directory);
     *
     * while (engine.hasNext()) {
     *     FTPFile[] files = engine.getNext(25); // "page size" you want
     *     // do whatever you want with these files, display them, etc.
     *     // expensive FTPFile objects not created until needed.
     * }
     * </pre>
     *
     * @param pathname the starting directory
     *
     * @return A FTPListParseEngine object that holds the raw information and is capable of providing parsed FTPFile objects, one for each file containing
     *         information contained in the given path in the format determined by the <code> parser </code> parameter. Null will be returned if a data
     *         connection cannot be opened. If the current working directory contains no files, an empty array will be the return.
     *
     * @throws FTPConnectionClosedException                                    If the FTP server prematurely closes the connection as a result of the client
     *                                                                         being idle or some other reason causing the server to send FTP reply code 421.
     *                                                                         This exception may be caught either as an IOException or independently as itself.
     * @throws IOException                                                     If an I/O error occurs while either sending a command to the server or receiving
     *                                                                         a reply from the server.
     * @throws org.apache.commons.net.ftp.parser.ParserInitializationException Thrown if the autodetect mechanism cannot resolve the type of system we are
     *                                                                         connected with.
     * @see FTPListParseEngine
     */
    public func initiateListParsing(pathname: ?String): FTPListParseEngine {
        return initiateListParsing(None, None)
    }

    /**
     * Using the supplied parser key, initialize an FTPListParseEngine object containing a raw file information for the supplied directory. This information is
     * obtained through the LIST command. This object is then capable of being iterated to return a sequence of FTPFile objects with information filled in by
     * the <code> FTPFileEntryParser </code> used.
     * <p>
     * The server may or may not expand glob expressions. You should avoid using glob expressions because the return format for glob listings differs from
     * server to server and will likely cause this method to fail.
     * <p>
     * This method differs from using the listFiles() methods in that expensive FTPFile objects are not created until needed which may be an advantage on large
     * lists.
     *
     * @param parserKey A string representing a designated code or fully-qualified class name of an <code> FTPFileEntryParser </code> that should be used to
     *                  parse each server file listing. May be {@code null}, in which case the code checks first the system property {@link #FTP_SYSTEM_TYPE},
     *                  and if that is not defined the SYST command is used to provide the value. To allow for arbitrary system types, the return from the SYST
     *                  command is used to look up an alias for the type in the {@link #SYSTEM_TYPE_PROPERTIES} properties file if it is available.
     * @param pathname  the starting directory
     *
     * @return A FTPListParseEngine object that holds the raw information and is capable of providing parsed FTPFile objects, one for each file containing
     *         information contained in the given path in the format determined by the <code> parser </code> parameter. Null will be returned if a data
     *         connection cannot be opened. If the current working directory contains no files, an empty array will be the return.
     *
     * @throws FTPConnectionClosedException                                    If the FTP server prematurely closes the connection as a result of the client
     *                                                                         being idle or some other reason causing the server to send FTP reply code 421.
     *                                                                         This exception may be caught either as an IOException or independently as itself.
     * @throws IOException                                                     If an I/O error occurs while either sending a command to the server or receiving
     *                                                                         a reply from the server.
     * @throws org.apache.commons.net.ftp.parser.ParserInitializationException Thrown if the parserKey parameter cannot be resolved by the selected parser
     *                                                                         factory. In the DefaultFTPEntryParserFactory, this will happen when parserKey is
     *                                                                         neither the fully qualified class name of a class implementing the interface
     *                                                                         org.apache.commons.net.ftp.FTPFileEntryParser nor a string containing one of the
     *                                                                         recognized keys mapping to such a parser or if class loader security issues
     *                                                                         prevent its being loaded.
     * @see FTPListParseEngine
     */
    public func initiateListParsing(parserKey: ?String, pathname: ?String): FTPListParseEngine {
        createParser(parserKey) // create and cache parser
        return initiateListParsing(entryParser.getOrThrow(), pathname)
    }

    /**
     * Initiate list parsing for MLSD listings in the current working directory.
     *
     * @return the engine
     * @throws IOException on error
     */
    public func initiateMListParsing(): FTPListParseEngine {
        return initiateMListParsing(None)
    }

    /**
     * Initiate list parsing for MLSD listings.
     *
     * @param pathname the path from where to MLSD.
     * @return the engine.
     * @throws IOException on error
     */
    public func initiateMListParsing(pathname: ?String): FTPListParseEngine {
        let socket = _openDataConnection_(FTPCmd.MLSD, pathname)
        let engine = FTPListParseEngine(MLSxEntryParser.getInstance(), configuration)
        if (socket.isNone()) {
            return engine;
        }

        try {
            engine.readServerList(socket.getOrThrow())
        } finally {
            closeQuietly(socket)
            completePendingCommand()
        }
        return engine
    }

    /**
     * Returns, whether the IP address from the server's response should be used. Until 3.9.0, this has always been the case. Beginning with 3.9.0, that IP
     * address will be silently ignored, and replaced with the remote IP address of the control connection, unless this configuration option is given, which
     * restores the old behavior. To enable this by default, use the system property {@link FTPClient#FTP_IP_ADDRESS_FROM_PASV_RESPONSE}.
     *
     * @return True, if the IP address from the server's response will be used (pre-3.9 compatible behavior), or false (ignore that IP address).
     *
     * @see FTPClient#FTP_IP_ADDRESS_FROM_PASV_RESPONSE
     * @see #setIpAddressFromPasvResponse(boolean)
     */
    public func isIpAddressFromPasvResponse(): Bool {
        return ipAddressFromPasvResponse
    }

    /**
     * Return whether or not verification of the remote host participating in data connections is enabled. The default behavior is for verification to be
     * enabled.
     *
     * @return True if verification is enabled, false if not.
     */
    public func isRemoteVerificationEnabled(): Bool {
        return remoteVerificationEnabled
    }

    /**
     * Whether to attempt using EPSV with IPv4. Default (if not set) is {@code false}
     *
     * @return true if EPSV shall be attempted with IPv4.
     */
    public func isUseEPSVwithIPv4(): Bool {
        return useEPSVwithIPv4
    }

    public func listDirectories(): Array<FTPFile> {
        return listDirectories(None)
    }

    public func listDirectories(parent: ?String): Array<FTPFile> {
        return listFiles(parent, FTPFileFilters.DIRECTORIES) |> map<?FTPFile, FTPFile> {f => f.getOrThrow()} |>
            collectArray
    }

    public func listFiles(): Array<FTPFile> {
        return listFiles(None)
    }

    public func listFiles(pathname: ?String): Array<FTPFile> {
        return initiateListParsing(None, pathname).getFiles()
    }

    public func listFiles(pathname: ?String, filter: (?FTPFile) -> Bool): Array<?FTPFile> {
        return initiateListParsing(None, pathname).getFiles(filter)
    }

    /**
     * Fetches the help information for a given command from the server and returns the full string.
     *
     * @param command The command on which to ask for help.
     * @return The command help string obtained from the server. null if the information could not be obtained.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func listHelp(command: String): ?String {
        return if (FTPReply.isPositiveCompletion(help(command))) {
            getReplyString()
        } else {
            None
        }
    }

    /**
     * Obtain a list of file names in the current working directory This information is obtained through the NLST command. If the current directory contains no
     * files, a zero length array is returned only if the FTP server returned a positive completion code, otherwise, null is returned (the FTP server returned a
     * 550 error No files found.). If the directory is not empty, an array of file names in the directory is returned.
     *
     * @return The list of file names contained in the current working directory. null if the list could not be obtained. If there are no file names in the
     *         directory, a zero-length array is returned.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func listNames(): Array<String> {
        return listNames(None)
    }

    public func listNames(pathname: ?String): Array<String> {
        return []
    }
}
