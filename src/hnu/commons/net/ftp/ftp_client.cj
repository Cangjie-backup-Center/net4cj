package hnu.commons.net.ftp

import hnu.commons.net.util.NetConstants
import hnu.commons.net.io.CopyStreamAdapter
import hnu.commons.net.io.closeQuietly
import hnu.commons.net.io.copyStream
import hnu.commons.net.io.FromNetAsciiInputStream
import hnu.commons.net.io.ToNetAsciiInputStream
import hnu.commons.net.io.ToNetAsciiOutputStream
import hnu.commons.net.io.CopyStreamListener
import hnu.commons.net.io.CopyStreamEvent
from std import socket.StreamingSocket
from std import socket.ServerSocket
from std import socket.TcpServerSocket
from std import socket.TcpSocket
from std import socket.UnixSocket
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
from std import time.*
from std import math.*
from std import socket.SocketTimeoutException

public open class FTPClient <: FTP & Configurable {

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

    private var dataConnectionMode: Int64 = ACTIVE_LOCAL_DATA_CONNECTION_MODE
    private var dataTimeout: ?Duration = None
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

    private var fileType: Int64 = FTP.ASCII_FILE_TYPE

    private var fileFormat: Int64 = FTP.NON_PRINT_TEXT_FORMAT
    private var fileStructure: Int64 = FTP.FILE_STRUCTURE
    private var fileTransferMode: Int64 = FTP.STREAM_TRANSFER_MODE

    private var remoteVerificationEnabled: Bool = false

    private var restartOffset: Int64 = 0

    private var parserFactory: FTPFileEntryParserFactory = DefaultFTPFileEntryParserFactory()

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
    private var entryParserKey: String = ""

    private var configuration: ?FTPClientConfig = None

    // Listener used by store/retrieve methods to handle keepalive
    private var copyStreamListener: ?CopyStreamListener = None

    // How long to wait before sending another control keep-alive message
    private var controlKeepAliveTimeout: Duration = Duration.Zero;

    // How long to wait for keepalive message replies before continuing
    // Most FTP servers don't seem to support concurrent control and data connection usage
    private var controlKeepAliveReplyTimeout: Duration = Duration.second * 1;

    // Debug counts for NOOP acks
    private var cslDebug: Array<Int32> = []

    /**
     * Enable or disable replacement of internal IP in passive mode. Default enabled using {code NatServerResolverImpl}.
     */
    private var passiveNatWorkaroundStrategy: ?HostnameResolver = None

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
        // passiveNatWorkaroundStrategy=NatServerResolverImpl(this)
    }

    protected open override func _connectAction_(): Unit {
        _connectAction_(None)
    }

    /**
     * @param socketIsReader the reader to reuse (if non-null)
     * @throws IOException on error
     * @since 3.4
     */
    protected override func _connectAction_(socketIsReader: ?InputStream): Unit {
        super._connectAction_(socketIsReader); // sets up _input_ and _output_
        initDefaults();
        // must be after super._connectAction_(), because otherwise we get an
        // Exception claiming we're not connected
        if (autodetectEncoding) {
            let oldReplyLines: ArrayList<String> = ArrayList(_replyLines);
            let oldReplyCode: Int64 = _replyCode;
            if (hasFeature("UTF8") || hasFeature("UTF-8")) // UTF8 appears to be the default
            {
                _controlInput_ = CRLFLineReader(_socket_.getOrThrow())
                _controlOutput_ = StringWriter<OutputStream>(_socket_.getOrThrow())
            }
            // restore the original reply (server greeting)
            _replyLines.clear();
            _replyLines.appendAll(oldReplyLines);
            _replyCode = oldReplyCode
            _newReplyString = true
        }
    }

    /**
     * Establishes a data connection with the FTP server, returning a Socket for the connection if successful. If a restart offset has been set with
     * {@link #setRestartOffset(long)}, a REST command is issued to the server with the offset as an argument before establishing the data connection. Active
     * mode connections also cause a local PORT command to be issued.
     *
     * @param command The text representation of the FTP command to send.
     * @param arg     The arguments to the FTP command. If this parameter is set to null, then the command is sent with no argument.
     * @return A Socket corresponding to the established data connection. Null is returned if an FTP protocol error is reported at any point during the
     *         establishment and initialization of the connection.
     * @throws IOException If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     * @since 3.1
     */
    protected open func _openDataConnection_(command: String, arg: ?String): ?StreamingSocket {
        var socket: ?StreamingSocket = None
        let isIPv6 = super.remoteAddress.kind == SocketAddressKind.IPv6

        if (dataConnectionMode == ACTIVE_LOCAL_DATA_CONNECTION_MODE) {
            try (server = super._serverSocketFactory_.createServerSocket()) {
                server.bind()

                let address = SocketAddress(getReportHostAddress(), server.localAddress.port)

                if (isIPv6) {
                    if (!FTPReply.isPositiveCompletion(eprt(address))) {
                        return None
                    }
                } else if (!FTPReply.isPositiveCompletion(port(address))) {
                    return None
                }

                if (restartOffset > 0 && !restart(restartOffset)) {
                    return None
                }

                if (!FTPReply.isPositivePreliminary(sendCommand(command, arg))) {
                    return None
                }

                socket = server.accept(timeout: dataTimeout)
                socket.getOrThrow().readTimeout = dataTimeout

                match (socket) {
                    case Some(socket: TcpSocket) =>
                        if (receiveDataSocketBufferSize > 0) {
                            socket.receiveBufferSize = receiveDataSocketBufferSize
                        }
                        if (sendDataSocketBufferSize > 0) {
                            socket.sendBufferSize = sendDataSocketBufferSize
                        }
                    case Some(socket: UnixSocket) =>
                        if (receiveDataSocketBufferSize > 0) {
                            socket.receiveBufferSize = receiveDataSocketBufferSize
                        }
                        if (sendDataSocketBufferSize > 0) {
                            socket.sendBufferSize = sendDataSocketBufferSize
                        }
                    case _ => ()
                }
            }
        } else if (dataConnectionMode == PASSIVE_LOCAL_DATA_CONNECTION_MODE) {
            let attemptEPSV = isUseEPSVwithIPv4() || isIPv6
            if (attemptEPSV && epsv() == FTPReply.ENTERING_EPSV_MODE) {
                _parseExtendedPassiveModeReply(_replyLines[0])
            } else {
                if (isIPv6) {
                    return None // Must use EPSV for IPV6
                }

                // If EPSV failed on IPV4, revert to PASV
                if (pasv() != FTPReply.ENTERING_PASSIVE_MODE) {
                    return None
                }
                _parsePassiveModeReply(_replyLines[0])
            }

            socket = super._socketFactory_.createSocket(
                SocketAddress(passiveHost, passivePort),
                localAddress: if (let Some(local) <- passiveLocalHost) {
                    SocketAddress(local, 0)
                } else {
                    None
                }
            )
            match (socket) {
                case Some(socket: TcpSocket) =>
                    if (receiveDataSocketBufferSize > 0) {
                        socket.receiveBufferSize = receiveDataSocketBufferSize
                    }
                    if (sendDataSocketBufferSize > 0) {
                        socket.sendBufferSize = sendDataSocketBufferSize
                    }
                    socket.connect(timeout: connectTimeout)
                case Some(socket: UnixSocket) =>
                    if (receiveDataSocketBufferSize > 0) {
                        socket.receiveBufferSize = receiveDataSocketBufferSize
                    }
                    if (sendDataSocketBufferSize > 0) {
                        socket.sendBufferSize = sendDataSocketBufferSize
                    }
                    socket.connect(timeout: connectTimeout)
                case _ => ()
            }

            if (restartOffset > 0 && !restart(restartOffset)) {
                return None
            }

            if (!FTPReply.isPositivePreliminary(sendCommand(command, arg))) {
                socket.getOrThrow().close();
                return None
            }
        } else {
            return None
        }

        match (socket) {
            case Some(socket) => if (remoteVerificationEnabled && !verifyRemote(socket)) {
                // Grab the host before we close the socket to avoid NET-663
                let socketHost = socket.remoteAddress

                socket.close()

                throw IOException(
                    "Host attempting data connection " + socketHost.hostAddress + " is not same as server " + super.
                    remoteAddress.hostAddress)
            }
            case None => return None
        }

        return socket
    }

    protected func _parseExtendedPassiveModeReply(reply_src: String): Unit {
        var reply: String = reply_src[(reply_src.indexOf("(").getOrThrow() + 1)..reply_src.indexOf(")").getOrThrow()].
            trimAscii();

        let delim1: Char = Char(reply[0]);
        let delim2: Char = Char(reply[1]);
        let delim3: Char = Char(reply[2]);
        let delim4: Char = Char(reply[(reply.size - 1)]); //reply.charAt(reply.length() - 1)  //reply.size-1=reply.length() - 1

        if (delim1 != delim2 || delim2 != delim3 || delim3 != delim4) {
            throw MalformedServerReplyException(
                "Could not parse extended passive host information.\nServer Reply: " + reply);
        }

        let port: UInt16
        try {
            var poor_string: String = reply[3..(reply.size - 1)];
            port = UInt16.tryParse(poor_string).getOrThrow()
        } catch (e: IllegalArgumentException) {
            throw MalformedServerReplyException(
                "Could not parse extended passive host information.\nServer Reply: " + reply);
        }

        // in EPSV mode, the passive host address is implicit
        this.passiveHost = remoteAddress.hostAddress
        this.passivePort = port
    }

    /**
     * @since 3.1
     * @param reply the reply to parse
     * @throws MalformedServerReplyException if the server reply does not match (n,n,n,n),(n),(n)
     */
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
            // TODO Replacing PASV mode reply address

            this.passiveHost = pasvHost
            this.passivePort = pasvPort
        } else {
            throw MalformedServerReplyException("Could not parse passive host information.\nServer Reply: ${reply}")
        }
    }

    /**
     * @param command the command to get
     * @param remote  the remote file name
     * @param local   The local OutputStream to which to write the file.
     * @return true if successful
     * @throws IOException on error
     * @since 3.1
     */
    protected func _retrieveFile(command: String, remote: String, local: OutputStream): Bool {
        let socket: ?StreamingSocket = _openDataConnection_(command, remote);

        if (socket.isNone()) {
            return false;
        }

        let input: InputStream
        if (fileType == ASCII_FILE_TYPE) {
            input = FromNetAsciiInputStream(getBufferedInputStream(socket.getOrThrow()))
        } else {
            input = getBufferedInputStream(socket.getOrThrow())
        }

        var csl: ?CSL = None;
        if (DurationUtils.isPositive(controlKeepAliveTimeout)) {
            csl = CSL(this, controlKeepAliveTimeout, controlKeepAliveReplyTimeout)
        }

        try {
            // Treat everything else as binary for now
            copyStream(
                input,
                local,
                getBufferSize(),
                CopyStreamEvent.UNKNOWN_STREAM_SIZE,
                mergeListeners(csl ?? None),
                false
            );
            // Get the transfer response
            return completePendingCommand();
        } finally {
            closeQuietly(input as Resource)
            closeQuietly(socket);
            if (!csl.isNone()) {
                cslDebug = csl.getOrThrow().cleanUp() // fetch any outstanding keepalive replies
            }
        }
    }

    /**
     * @param command the command to send
     * @param remote  the remote file name
     * @return the stream from which to read the file
     * @throws IOException on error
     * @since 3.1
     */
    protected func _retrieveFileStream(command: String, remote: String): ?InputStream {
        return if (let Some(socket: StreamingSocket) <- _openDataConnection_(command, remote)) {
            // We buffer ascii transfers because the buffering has to
            // be interposed between FromNetASCIIOutputSream and the underlying
            // socket input stream. We don't buffer binary transfers
            // because we don't want to impose a buffering policy on the
            // programmer if possible. Programmers can decide on their
            // own if they want to wrap the SocketInputStream we return
            // for file types other than ASCII.
            if (fileType == ASCII_FILE_TYPE) {
                FromNetAsciiInputStream(getBufferedInputStream(socket))
            } else {
                socket
            }
        } else {
            None
        }
    }

    /**
     * @since 3.1
     * @param command the command to send
     * @param remote  the remote file name
     * @param local   The local InputStream from which to read the data to be written/appended to the remote file.
     * @return true if successful
     * @throws IOException on error
     */
    protected func _storeFile(command: String, remote: ?String, local: InputStream): Bool {
        let socket: ?StreamingSocket = _openDataConnection_(command, remote);

        if (socket.isNone()) {
            return false;
        }

        let output: OutputStream

        if (fileType == ASCII_FILE_TYPE) {
            output = ToNetAsciiOutputStream(getBufferedOutputStream(socket.getOrThrow()))
        } else {
            output = getBufferedOutputStream(socket.getOrThrow())
        }

        var csl: ?CSL = None;
        if (DurationUtils.isPositive(controlKeepAliveTimeout)) {
            csl = CSL(this, controlKeepAliveTimeout, controlKeepAliveReplyTimeout)
        }

        // Treat everything else as binary for now
        try {
            copyStream(
                local,
                output,
                getBufferSize(),
                CopyStreamEvent.UNKNOWN_STREAM_SIZE,
                mergeListeners(csl ?? None),
                false
            );
            output.flush(); // ensure the file is fully written
            socket.getOrThrow().close(); // done writing the file

            // Get the transfer response
            return completePendingCommand();
        } catch (e: IOException) {
            closeQuietly(output as Resource); // ignore close errors here
            closeQuietly(socket); // ignore close errors here
            throw e;
        } finally {
            if (!csl.isNone()) {
                cslDebug = csl.getOrThrow().cleanUp() // fetch any outstanding keepalive replies
            }
        }
    }

    /**
     * @param command the command to send
     * @param remote  the remote file name
     * @return the output stream to write to
     * @throws IOException on error
     * @since 3.1
     */
    protected func _storeFileStream(command: String, remote: String): ?OutputStream {
        return if (let Some(socket: StreamingSocket) <- _openDataConnection_(command, remote)) {
            // We buffer ascii transfers because the buffering has to
            // be interposed between ToNetASCIIOutputSream and the underlying
            // socket output stream. We don't buffer binary transfers
            // because we don't want to impose a buffering policy on the
            // programmer if possible. Programmers can decide on their
            // own if they want to wrap the SocketOutputStream we return
            // for file types other than ASCII.
            if (fileType == ASCII_FILE_TYPE) {
                ToNetAsciiOutputStream(getBufferedOutputStream(socket))
            } else {
                socket
            }
        } else {
            None
        }
    }

    /**
     * Abort a transfer in progress.
     *
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func abort(): Bool {
        return FTPReply.isPositiveCompletion(abor());
    }

    /**
     * Reserve a number of bytes on the server for the next file transfer.
     *
     * @param bytes The number of bytes which the server should allocate.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func allocate(bytes: Int32): Bool {
        return FTPReply.isPositiveCompletion(allo(bytes));
    }

    /**
     * Reserve space on the server for the next file transfer.
     *
     * @param bytes      The number of bytes which the server should allocate.
     * @param recordSize The size of a file record.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func allocate(bytes: Int32, recordSize: Int32): Bool {
        return FTPReply.isPositiveCompletion(allo(bytes, recordSize));
    }

    /**
     * Reserve a number of bytes on the server for the next file transfer.
     *
     * @param bytes The number of bytes which the server should allocate.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func allocate(bytes: Int64): Bool {
        return FTPReply.isPositiveCompletion(allo(bytes));
    }

    /**
     * Reserve space on the server for the next file transfer.
     *
     * @param bytes      The number of bytes which the server should allocate.
     * @param recordSize The size of a file record.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func allocate(bytes: Int64, recordSize: Int32): Bool {
        return FTPReply.isPositiveCompletion(allo(bytes, recordSize));
    }

    /**
     * Appends to a file on the server with the given name, taking input from the given InputStream. This method does NOT close the given InputStream. If the
     * current file type is ASCII, line separators in the file are transparently converted to the NETASCII format (i.e., you should not attempt to create a
     * special InputStream to do this).
     *
     * @param remote The name of the remote file.
     * @param local  The local InputStream from which to read the data to be appended to the remote file.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException                  If the FTP server prematurely closes the connection as a result of the client being idle or some
     *                                                       other reason causing the server to send FTP reply code 421. This exception may be caught either as
     *                                                       an IOException or independently as itself.
     * @throws org.apache.commons.net.io.CopyStreamException If an I/O error occurs while actually transferring the file. The CopyStreamException allows you to
     *                                                       determine the number of bytes transferred and the IOException causing the error. This exception may
     *                                                       be caught either as an IOException or independently as itself.
     * @throws IOException                                   If an I/O error occurs while either sending a command to the server or receiving a reply from the
     *                                                       server.
     */
    public func appendFile(remote: String, local: InputStream): Bool {
        return storeFile(FTPCmd.APPE, remote, local);
    }

    /**
     * Returns an OutputStream through which data can be written to append to a file on the server with the given name. If the current file type is ASCII, the
     * returned OutputStream will convert line separators in the file to the NETASCII format (i.e., you should not attempt to create a special OutputStream to
     * do this). You must close the OutputStream when you finish writing to it. The OutputStream itself will take care of closing the parent data connection
     * socket upon being closed.
     * <p>
     * <b>To finalize the file transfer you must call {@link #completePendingCommand completePendingCommand } and check its return value to verify success.</b>
     * If this is not done, subsequent commands may behave unexpectedly.
     *
     * @param remote The name of the remote file.
     * @return An OutputStream through which the remote file can be appended. If the data connection cannot be opened (e.g., the file does not exist), null is
     *         returned (in which case you may check the reply code to determine the exact reason for failure).
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func appendFileStream(remote: String): ?OutputStream {
        return storeFileStream(FTPCmd.APPE, remote);
    }

    /**
     * Change to the parent directory of the current working directory.
     *
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func changeToParentDirectory(): Bool {
        return FTPReply.isPositiveCompletion(cdup());
    }

    /**
     * Change the current working directory of the FTP session.
     *
     * @param pathname The new current working directory.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func changeWorkingDirectory(pathname: String): Bool {
        return FTPReply.isPositiveCompletion(cwd(pathname));
    }

    /**
     * There are a few FTPClient methods that do not complete the entire sequence of FTP commands to complete a transaction. These commands require some action
     * by the programmer after the reception of a positive intermediate command. After the programmer's code completes its actions, it must call this method to
     * receive the completion reply from the server and verify the success of the entire transaction.
     * <p>
     * For example,
     *
     * <pre>
     * InputStream input;
     * OutputStream output;
     * input  = new FileInputStream("foobaz.txt");
     * output = ftp.storeFileStream("foobar.txt")
     * if (!FTPReply.isPositiveIntermediate(ftp.getReplyCode())) {
     *     input.close();
     *     output.close();
     *     ftp.logout();
     *     ftp.disconnect();
     *     System.err.println("File transfer failed.");
     *     System.exit(1);
     * }
     * Util.copyStream(input, output);
     * input.close();
     * output.close();
     * // Must call completePendingCommand() to finish command.
     * if (!ftp.completePendingCommand()) {
     *     ftp.logout();
     *     ftp.disconnect();
     *     System.err.println("File transfer failed.");
     *     System.exit(1);
     * }
     * </pre>
     *
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func completePendingCommand(): Bool {
        return FTPReply.isPositiveCompletion(getReply());
    }

    /**
     * Implementation of the {@link Configurable Configurable} interface. In the case of this class, configuring merely makes the config object available for
     * the factory methods that construct parsers.
     *
     * @param config {@link FTPClientConfig FTPClientConfig} object used to provide non-standard configurations to the parser.
     * @since 1.4
     */
    public override func configure(config: ?FTPClientConfig): Unit {
        this.configuration = config
    }

    // package access for test purposes
    func createParser(parserKey: ?String): Unit {
        // We cache the value to avoid creation of a new object every
        // time a file listing is generated.
        // Note: we don't check against a null parserKey (NET-544)
        if (entryParser.isNone() || parserKey.isSome() && !(entryParserKey == parserKey.getOrThrow())) {
            if (!parserKey.isNone()) {
                // if a parser key was supplied in the parameters,
                // use that to create the parser
                entryParser = parserFactory.createFileEntryParser(parserKey.getOrThrow())
                entryParserKey = parserKey.getOrThrow()
            } else // if no parserKey was supplied, check for a configuration
                // in the params, and if it has a non-empty system type, use that.
                if (!configuration.isNone() && configuration.getOrThrow().getServerSystemKey().size > 0) {
                entryParser = parserFactory.createFileEntryParser(configuration.getOrThrow())
                entryParserKey = configuration.getOrThrow().getServerSystemKey()
            } else {
                // if a parserKey hasn't been supplied, and a configuration
                // hasn't been supplied, and the override property is not set
                // then autodetect by calling
                // the SYST command and use that to choose the parser.
                var systemType = getSystemType() // cannot be null

                // let _override_: ?Properties = getOverrideProperties();
                // if (!_override_.isNone()) {
                //     let newType: ?String = _override_.getProperty(systemType);
                //     if (!newType.isNone()) {
                //         systemType = newType
                //     }
                // }

                if (!configuration.isNone()) { // system type must have been empty above
                    entryParser = parserFactory.createFileEntryParser(
                        FTPClientConfig(systemType, configuration.getOrThrow()))
                } else {
                    entryParser = parserFactory.createFileEntryParser(systemType)
                }
                entryParserKey = systemType
            }
        }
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
    public open override func disconnect(): Unit {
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

    private func getBufferedInputStream<T>(inputStream: T): BufferedInputStream<T> where T <: InputStream {
        if (bufferSize > 0) {
            return BufferedInputStream(inputStream, bufferSize)
        }
        return BufferedInputStream(inputStream)
    }

    private func getBufferedOutputStream<T>(outputStream: T): BufferedOutputStream<T> where T <: OutputStream {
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
            println("init false")
            return false
        }

        println("init true")
        let map = featuresMap.getOrThrow()
        for (key in map.keys()) {
            print(key)
            print("=")
            let vals = map.get(key)
            println(vals.getOrThrow().toArray())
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

            let map = featuresMap.getOrThrow()
            for (line in _replyLines) {
                if (line.startsWith(" ")) { // it's a FEAT entry
                    var key: String
                    var value = ""
                    let varsep = line.indexOf(b' ', 1)
                    if (let Some(varsep) <- varsep) {
                        key = line[1..varsep]
                        value = line[varsep + 1..]
                    } else {
                        key = line[1..]
                    }
                    key = key.toAsciiUpper()
                    var entries = map.get(key)
                    if (entries.isNone()) {
                        entries = HashSet<String>()
                        map.put(key, entries.getOrThrow())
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
        return initiateListParsing(None, pathname)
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
    public func listNames(): ?Array<String> {
        return listNames(None)
    }

    /**
     * Obtain a list of file names in a directory (or just the name of a given file, which is not particularly useful). This information is obtained through the
     * NLST command. If the given pathname is a directory and contains no files, a zero length array is returned only if the FTP server returned a positive
     * completion code, otherwise null is returned (the FTP server returned a 550 error No files found.). If the directory is not empty, an array of file names
     * in the directory is returned. If the pathname corresponds to a file, only that file will be listed. The server may or may not expand glob expressions.
     *
     * @param pathname The file or directory to list. Warning: the server may treat a leading '-' as an option introducer. If so, try using an absolute path, or
     *                 prefix the path with ./ (unix style servers). Some servers may support "--" as meaning end of options, in which case "-- -xyz" should
     *                 work.
     * @return The list of file names contained in the given path. null if the list could not be obtained. If there are no file names in the directory, a
     *         zero-length array is returned.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func listNames(pathname: ?String): ?Array<String> {
        let results = ArrayList<String>()
        let socket = _openDataConnection_(FTPCmd.NLST, getListArguments(pathname))

        if (socket.isNone()) {
            return None
        }

        try (_socket = socket.getOrThrow()) {
            try (reader = StringReader(_socket)) {
                while (let Some(line) <- reader.readln()) {
                    results.append(line)
                }
            }
        }

        if (completePendingCommand()) {
            return results.toArray()
        }

        return None
    }

    /**
     * Login to the FTP server using the provided user and password.
     *
     * @param user The user name to login under.
     * @param password The password to use.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func login(User: String, password: String): Bool {
        user(User)

        if (FTPReply.isPositiveCompletion(_replyCode)) {
            return true
        }

        // If we get here, we either have an error code, or an intermediate
        // reply requesting password.
        if (!FTPReply.isPositiveIntermediate(_replyCode)) {
            return false
        }

        return FTPReply.isPositiveCompletion(pass(password))
    }

    /**
     * Login to the FTP server using the provided username, password, and account. If no account is required by the server, only the username and password, the
     * account information is not used.
     *
     * @param user The user name to login under.
     * @param password The password to use.
     * @param account  The account to use.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func login(User: String, password: String, account: String): Bool {
        user(User)

        if (FTPReply.isPositiveCompletion(_replyCode)) {
            return true
        }

        // If we get here, we either have an error code, or an intermediate
        // reply requesting password.
        if (!FTPReply.isPositiveIntermediate(_replyCode)) {
            return false
        }

        pass(password)

        if (FTPReply.isPositiveCompletion(_replyCode)) {
            return true
        }

        if (!FTPReply.isPositiveIntermediate(_replyCode)) {
            return false
        }

        return FTPReply.isPositiveCompletion(acct(account))
    }
    /**
     * Logout of the FTP server by sending the QUIT command.
     *
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func logout(): Bool {
        return FTPReply.isPositiveCompletion(quit())
    }

    /**
     * Creates a new subdirectory on the FTP server in the current directory (if a relative pathname is given) or where specified (if an absolute pathname is
     * given).
     *
     * @param pathname The pathname of the directory to create.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func makeDirectory(pathname: String): Bool {
        return FTPReply.isPositiveCompletion(mkd(pathname))
    }

    /**
     * Issue the FTP MDTM command (not supported by all servers) to retrieve the last modification time of a file. The modification string should be in the ISO
     * 3077 form "yyyyMMDDhhmmss(.xxx)?". The timestamp represented should also be in GMT, but not all FTP servers honor this.
     *
     * @param pathname The file path to query.
     * @return A Calendar representing the last file modification time, may be {@code null}. The Calendar timestamp will be null if a parse error occurs.
     * @throws IOException if an I/O error occurs.
     * @since 3.8.0
     */
    public func mdtmDateTime(pathname: String): ?DateTime {
        let modificationTime: ?String = getModificationTime(pathname)
        if (modificationTime.isSome()) {
            return MLSxEntryParser.parseGMTDateTime(modificationTime.getOrThrow())
        }
        return None
    }

    /**
     * Issue the FTP MDTM command (not supported by all servers) to retrieve the last modification time of a file. The modification string should be in the ISO
     * 3077 form "yyyyMMDDhhmmss(.xxx)?". The timestamp represented should also be in GMT, but not all FTP servers honor this.
     *
     * @param pathname The file path to query.
     * @return A FTPFile representing the last file modification time, may be {@code null}. The FTPFile timestamp will be null if a parse error occurs.
     * @throws IOException if an I/O error occurs.
     * @since 3.4
     */
    public func mdtmFile(pathname: String): ?FTPFile {
        let modificationTime: ?String = getModificationTime(pathname);
        if (modificationTime.isSome()) {
            let file = FTPFile()
            file.setName(pathname)
            file.setRawListing(modificationTime.getOrThrow())
            file.setTimestamp(MLSxEntryParser.parseGMTDateTime(modificationTime.getOrThrow()))
            return file
        }
        return None
    }

    /**
     * Issue the FTP MDTM command (not supported by all servers) to retrieve the last modification time of a file. The modification string should be in the ISO
     * 3077 form "yyyyMMDDhhmmss(.xxx)?". The timestamp represented should also be in GMT, but not all FTP servers honor this.
     *
     * @param pathname The file path to query.
     * @return An Instant representing the last file modification time, may be {@code null}. The Instant timestamp will be null if a parse error occurs.
     * @throws IOException if an I/O error occurs.
     * @since 3.9.0
     */
    // public func mdtmInstant(pathname: String): ?DateTime {
    //     let modificationTime: ?String = getModificationTime(pathname)
    //     if (modificationTime.isSome()) {
    //         return MLSxEntryParser.parseGmtInstant(modificationTime)
    //     }
    //     return None
    // }

    /**
     * Merge two copystream listeners, either or both of which may be null.
     *
     * @param local the listener used by this class, may be null
     * @return a merged listener or a single listener or null
     * @since 3.0
     */
    private func mergeListeners(local: ?CopyStreamListener): ?CopyStreamListener {
        if (local.isNone()) {
            return copyStreamListener
        }
        if (copyStreamListener.isNone()) {
            return local
        }
        // Both are non-null
        let merged = CopyStreamAdapter()
        merged.addCopyStreamListener(local.getOrThrow())
        merged.addCopyStreamListener(copyStreamListener.getOrThrow())
        return merged
    }

    /**
     * Generate a directory listing for the current directory using the MLSD command.
     *
     * @return the array of file entries
     * @throws IOException on error
     * @since 3.0
     */
    public func mlistDir(): Array<FTPFile> {
        return mlistDir(None)
    }

    /**
     * Generate a directory listing using the MLSD command.
     *
     * @param pathname the directory name, may be {@code null}
     * @return the array of file entries
     * @throws IOException on error
     * @since 3.0
     */
    public func mlistDir(pathname: ?String): Array<FTPFile> {
        return initiateMListParsing(pathname).getFiles()
    }

    /**
     * Generate a directory listing using the MLSD command.
     *
     * @param pathname the directory name, may be {@code null}
     * @param filter   the filter to apply to the responses
     * @return the array of file entries
     * @throws IOException on error
     * @since 3.0
     */
    public func mlistDir(pathname: ?String, filter: (?FTPFile) -> Bool): Array<FTPFile> {
        return initiateMListParsing(pathname).getFiles(filter) |> map {f: ?FTPFile => f.getOrThrow()} |> collectArray
    }

    /**
     * Gets file details using the MLST command
     *
     * @param pathname the file or directory to list, may be {@code null}
     * @return the file details, may be {@code null}
     * @throws IOException on error
     * @since 3.0
     */
    public func mlistFile(pathname: String): ?FTPFile {
        let success: Bool = FTPReply.isPositiveCompletion(sendCommand(FTPCmd.MLST, pathname))
        if (success) {
            var reply: String = getReplyString(1).getOrThrow()
            // some FTP server reply not contains space before fact(s)
            if (reply[0] != b' ') {
                reply = " " + reply
            }
            /*
             * check the response makes sense. Must have space before fact(s) and between fact(s) and file name Fact(s) can be absent, so at least 3 chars are
             * needed.
             */
            if (reply.size < 3) {
                throw MalformedServerReplyException("Invalid server reply (MLST): '" + reply + "'")
            }
            // some FTP server reply contains more than one space before fact(s)
            let entry: String = reply.trimAsciiLeft() // skip leading space for parser
            return MLSxEntryParser.parseEntry(entry)
        }
        return None
    }

    /**
     * Returns the pathname of the current working directory.
     *
     * @return The pathname of the current working directory. If it cannot be obtained, returns null.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func printWorkingDirectory(): ?String {
        if (pwd() != FTPReply.PATHNAME_CREATED) {
            return None
        }

        return parsePathname(_replyLines[_replyLines.size - 1])
    }

    /**
     * Reinitialize the FTP session. Not all FTP servers support this command, which issues the FTP REIN command.
     *
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     * @since 3.4 (made public)
     */
    public func reinitialize(): Bool {
        rein()

        if (FTPReply.isPositiveCompletion(_replyCode) || FTPReply.isPositivePreliminary(_replyCode) &&
            FTPReply.isPositiveCompletion(getReply())) {
            initDefaults()

            return true
        }

        return false
    }

    // For server to server transfers
    /**
     * Initiate a server to server file transfer. This method tells the server to which the client is connected to append to a given file on the other server.
     * The other server must have had a <code> remoteRetrieve </code> issued to it by another FTPClient.
     *
     * @param fileName The name of the file to be appended to, or if the file does not exist, the name to call the file being stored.
     *
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func remoteAppend(fileName: String): Bool {
        if (dataConnectionMode == ACTIVE_REMOTE_DATA_CONNECTION_MODE || dataConnectionMode ==
            PASSIVE_REMOTE_DATA_CONNECTION_MODE) {
            return FTPReply.isPositivePreliminary(appe(fileName))
        }
        return false
    }

    /**
     * Initiate a server to server file transfer. This method tells the server to which the client is connected to retrieve a given file from the other server.
     *
     * @param fileName The name of the file to retrieve.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func remoteRetrieve(fileName: String): Bool {
        if (dataConnectionMode == ACTIVE_REMOTE_DATA_CONNECTION_MODE || dataConnectionMode ==
            PASSIVE_REMOTE_DATA_CONNECTION_MODE) {
            return FTPReply.isPositivePreliminary(retr(fileName))
        }
        return false
    }

    /**
     * Initiate a server to server file transfer. This method tells the server to which the client is connected to store a file on the other server using the
     * given file name. The other server must have had a <code> remoteRetrieve </code> issued to it by another FTPClient.
     *
     * @param fileName The name to call the file that is to be stored.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func remoteStore(fileName: String): Bool {
        if (dataConnectionMode == ACTIVE_REMOTE_DATA_CONNECTION_MODE || dataConnectionMode ==
            PASSIVE_REMOTE_DATA_CONNECTION_MODE) {
            return FTPReply.isPositivePreliminary(stor(fileName))
        }
        return false
    }

    /**
     * Initiate a server to server file transfer. This method tells the server to which the client is connected to store a file on the other server using a
     * unique file name. The other server must have had a <code> remoteRetrieve </code> issued to it by another FTPClient. Many FTP servers require that a base
     * file name be given from which the unique file name can be derived. For those servers use the other version of <code> remoteStoreUnique</code>
     *
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func remoteStoreUnique(): Bool {
        if (dataConnectionMode == ACTIVE_REMOTE_DATA_CONNECTION_MODE || dataConnectionMode ==
            PASSIVE_REMOTE_DATA_CONNECTION_MODE) {
            return FTPReply.isPositivePreliminary(stou())
        }
        return false
    }

    /**
     * Initiate a server to server file transfer. This method tells the server to which the client is connected to store a file on the other server using a
     * unique file name based on the given file name. The other server must have had a <code> remoteRetrieve </code> issued to it by another FTPClient.
     *
     * @param fileName The name on which to base the file name of the file that is to be stored.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func remoteStoreUnique(fileName: String): Bool {
        if (dataConnectionMode == ACTIVE_REMOTE_DATA_CONNECTION_MODE || dataConnectionMode ==
            PASSIVE_REMOTE_DATA_CONNECTION_MODE) {
            return FTPReply.isPositivePreliminary(stou(fileName))
        }
        return false
    }

    /**
     * Removes a directory on the FTP server (if empty).
     *
     * @param pathname The pathname of the directory to remove.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func removeDirectory(pathname: String): Bool {
        return FTPReply.isPositiveCompletion(rmd(pathname))
    }

    /**
     * Renames a remote file.
     *
     * @param from The name of the remote file to rename.
     * @param to   The new name of the remote file.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func rename(From: String, To: String): Bool {
        if (!FTPReply.isPositiveIntermediate(rnfr(From))) {
            return false
        }

        return FTPReply.isPositiveCompletion(rnto(To))
    }

    /**
     * Restart a <code>STREAM_TRANSFER_MODE</code> file transfer starting from the given offset. This will only work on FTP servers supporting the REST comand
     * for the stream transfer mode. However, most FTP servers support this. Any subsequent file transfer will start reading or writing the remote file from the
     * indicated offset.
     *
     * @param offset The offset into the remote file at which to start the next file transfer.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     * @since 3.1 (changed from private to protected)
     */
    protected func restart(offset: Int64): Bool {
        restartOffset = 0
        return FTPReply.isPositiveIntermediate(rest(offset.toString()))
    }

    /**
     * Retrieves a named file from the server and writes it to the given OutputStream. This method does NOT close the given OutputStream. If the current file
     * type is ASCII, line separators in the file are converted to the local representation.
     * <p>
     * Note: if you have used {@link #setRestartOffset(long)}, the file data will start from the selected offset.
     *
     * @param remote The name of the remote file.
     * @param local  The local OutputStream to which to write the file.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException                  If the FTP server prematurely closes the connection as a result of the client being idle or some
     *                                                       other reason causing the server to send FTP reply code 421. This exception may be caught either as
     *                                                       an IOException or independently as itself.
     * @throws org.apache.commons.net.io.CopyStreamException If an I/O error occurs while actually transferring the file. The CopyStreamException allows you to
     *                                                       determine the number of bytes transferred and the IOException causing the error. This exception may
     *                                                       be caught either as an IOException or independently as itself.
     * @throws IOException                                   If an I/O error occurs while either sending a command to the server or receiving a reply from the
     *                                                       server.
     */
    public func retrieveFile(remote: String, local: OutputStream): Bool {
        return _retrieveFile(FTPCmd.RETR, remote, local)
    }

    /**
     * Returns an InputStream from which a named file from the server can be read. If the current file type is ASCII, the returned InputStream will convert line
     * separators in the file to the local representation. You must close the InputStream when you finish reading from it. The InputStream itself will take care
     * of closing the parent data connection socket upon being closed.
     * <p>
     * <b>To finalize the file transfer you must call {@link #completePendingCommand completePendingCommand } and check its return value to verify success.</b>
     * If this is not done, subsequent commands may behave unexpectedly.
     * <p>
     * Note: if you have used {@link #setRestartOffset(long)}, the file data will start from the selected offset.
     *
     * @param remote The name of the remote file.
     * @return An InputStream from which the remote file can be read. If the data connection cannot be opened (e.g., the file does not exist), null is returned
     *         (in which case you may check the reply code to determine the exact reason for failure).
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func retrieveFileStream(remote: String): ?InputStream {
        return _retrieveFileStream(FTPCmd.RETR, remote)
    }

    /**
     * Sends a NOOP command to the FTP server. This is useful for preventing server timeouts.
     *
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func sendNoOp(): Bool {
        return FTPReply.isPositiveCompletion(noop())
    }

    /**
     * Send a site specific command.
     *
     * @param arguments The site specific command and arguments.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func sendSiteCommand(arguments: String): Bool {
        return FTPReply.isPositiveCompletion(site(arguments))
    }

    /**
     * Sets the external IP address in active mode. Useful when there are multiple network cards.
     *
     * @param ipAddress The external IP address of this machine.
     * @throws UnknownHostException if the ipAddress cannot be resolved
     * @since 2.2
     */
    public func setActiveExternalIPAddress(ipAddress: String): Unit {
        this.activeExternalHost = ipAddress
    }

    /**
     * Sets the client side port range in active mode.
     *
     * @param minPort The lowest available port (inclusive).
     * @param maxPort The highest available port (inclusive).
     * @since 2.2
     */
    public func setActivePortRange(minPort: UInt16, maxPort: UInt16): Unit {
        this.activeMinPort = minPort
        this.activeMaxPort = maxPort
    }

    /**
     * Enables or disables automatic server encoding detection (only UTF-8 supported).
     * <p>
     * Does not affect existing connections; must be invoked before a connection is established.
     *
     * @param autodetect If true, automatic server encoding detection will be enabled.
     */
    public func setAutodetectUTF8(autodetect: Bool): Unit {
        autodetectEncoding = autodetect
    }

    /**
     * Sets the internal buffer size for buffered data streams.
     *
     * @param bufSize The size of the buffer. Use a non-positive value to use the default.
     */
    public func setBufferSize(bufSize: Int64): Unit {
        bufferSize = bufSize
    }

    /**
     * Sets the duration to wait for control keep-alive message replies.
     *
     * @param timeout duration to wait (defaults to 1,000). Zero (or less) disables.
     * @since 3.0
     * @see #setControlKeepAliveTimeout(Duration)
     */
    public func setControlKeepAliveReplyTimeout(timeout: Duration): Unit {
        controlKeepAliveReplyTimeout = DurationUtils.zeroIfNull(timeout)
    }

    /**
     * Sets the duration to wait for control keep-alive message replies.
     *
     * @deprecated Use {@link #setControlKeepAliveReplyTimeout(Duration)}.
     * @param timeoutMillis number of milliseconds to wait (defaults to 1,000).
     * @since 3.0
     * @see #setControlKeepAliveTimeout(long)
       @Deprecated
       public func setControlKeepAliveReplyTimeout(timeoutMillis: Int64): Unit {
        controlKeepAliveReplyTimeout = Duration.ofMillis(timeoutMillis)
       }
     */

    /**
     * Sets the duration to wait between sending control connection keepalive messages when processing file upload or download.
     * <p>
     * See the class Javadoc section "Control channel keep-alive feature"
     * </p>
     *
     * @param controlIdle the duration to wait between keepalive messages. Zero (or less) disables.
     * @since 3.9.0
     * @see #setControlKeepAliveReplyTimeout(Duration)
     */
    public func setControlKeepAliveTimeout(controlIdle: Duration): Unit {
        controlKeepAliveTimeout = DurationUtils.zeroIfNull(controlIdle)
    }

    /**
     * Sets the duration to wait between sending control connection keepalive messages when processing file upload or download.
     * <p>
     * See the class Javadoc section "Control channel keep-alive feature"
     * </p>
     *
     * @deprecated Use {@link #setControlKeepAliveTimeout(Duration)}.
     * @param controlIdleSeconds the wait in seconds between keepalive messages. Zero (or less) disables.
     * @since 3.0
     * @see #setControlKeepAliveReplyTimeout(int)
       @Deprecated
       public func setControlKeepAliveTimeout(controlIdleSeconds: Long): Unit {
        controlKeepAliveTimeout = Duration.ofSeconds(controlIdleSeconds)
       }
     */

    /**
     * Sets the listener to be used when performing store/retrieve operations. The default value (if not set) is {@code null}.
     *
     * @param listener to be used, may be {@code null} to disable
     * @since 3.0
     */
    public func setCopyStreamListener(listener: CopyStreamListener): Unit {
        copyStreamListener = listener
    }

    /**
     * Sets the timeout to use when reading from the data connection. This timeout will be set immediately after opening the data connection, provided that the
     * value is &ge; 0.
     * <p>
     * <b>Note:</b> the timeout will also be applied when calling accept() whilst establishing an active local data connection.
     *
     * @param timeout The default timeout that is used when opening a data connection socket. The value 0 (or null) means an infinite timeout.
     * @since 3.9.0
     */
    public func setDataTimeout(timeout: ?Duration): Unit {
        dataTimeout = timeout
    }

    /**
     * Sets the timeout in milliseconds to use when reading from the data connection. This timeout will be set immediately after opening the data connection,
     * provided that the value is &ge; 0.
     * <p>
     * <b>Note:</b> the timeout will also be applied when calling accept() whilst establishing an active local data connection.
     * </p>
     *
     * @deprecated Use {@link #setDataTimeout(Duration)}.
     * @param timeoutMillis The default timeout in milliseconds that is used when opening a data connection socket. The value 0 means an infinite timeout.
       @Deprecated
       public func setDataTimeout(timeoutMillis: Int64): Unit {
        dataTimeout = Duration.ofMillis(timeoutMillis)
       }
     */

    /**
     * Sets the file structure. The default structure is <code> FTP.FILE_STRUCTURE </code> if this method is never called or if a connect method is called.
     *
     * @param structure The structure of the file (one of the FTP class <code>_STRUCTURE</code> constants).
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func setFileStructure(structure: Int64): Bool {
        if (FTPReply.isPositiveCompletion(stru(structure))) {
            fileStructure = structure
            return true
        }
        return false
    }

    /**
     * Sets the transfer mode. The default transfer mode <code> FTP.STREAM_TRANSFER_MODE </code> if this method is never called or if a connect method is
     * called.
     *
     * @param mode The new transfer mode to use (one of the FTP class <code>_TRANSFER_MODE</code> constants).
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func setFileTransferMode(_mode: Int64): Bool {
        if (FTPReply.isPositiveCompletion(mode(_mode))) {
            fileTransferMode = _mode
            return true
        }
        return false
    }

    /**
     * Sets the file type to be transferred. This should be one of <code> FTP.ASCII_FILE_TYPE </code>, <code> FTP.BINARY_FILE_TYPE</code>, etc. The file type
     * only needs to be set when you want to change the type. After changing it, the new type stays in effect until you change it again. The default file type
     * is <code> FTP.ASCII_FILE_TYPE </code> if this method is never called. <br>
     * The server default is supposed to be ASCII (see RFC 959), however many ftp servers default to BINARY. <b>To ensure correct operation with all servers,
     * always specify the appropriate file type after connecting to the server.</b> <br>
     * <p>
     * <b>N.B.</b> currently calling any connect method will reset the type to FTP.ASCII_FILE_TYPE.
     *
     * @param fileType The <code> _FILE_TYPE </code> constant indicating the type of file.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func setFileType(fileType: Int64): Bool {
        if (FTPReply.isPositiveCompletion(`type`(fileType))) {
            this.fileType = fileType
            this.fileFormat = FTP.NON_PRINT_TEXT_FORMAT
            return true
        }
        return false
    }

    /**
     * Sets the file type to be transferred and the format. The type should be one of <code> FTP.ASCII_FILE_TYPE </code>, <code> FTP.BINARY_FILE_TYPE </code>,
     * etc. The file type only needs to be set when you want to change the type. After changing it, the new type stays in effect until you change it again. The
     * default file type is <code> FTP.ASCII_FILE_TYPE </code> if this method is never called. <br>
     * The server default is supposed to be ASCII (see RFC 959), however many ftp servers default to BINARY. <b>To ensure correct operation with all servers,
     * always specify the appropriate file type after connecting to the server.</b> <br>
     * The format should be one of the FTP class <code> TEXT_FORMAT </code> constants, or if the type is <code> FTP.LOCAL_FILE_TYPE </code>, the format should
     * be the byte size for that type. The default format is <code> FTP.NON_PRINT_TEXT_FORMAT </code> if this method is never called.
     * <p>
     * <b>N.B.</b> currently calling any connect method will reset the type to FTP.ASCII_FILE_TYPE and the formatOrByteSize to FTP.NON_PRINT_TEXT_FORMAT.
     *
     * @param fileType         The <code> _FILE_TYPE </code> constant indicating the type of file.
     * @param formatOrByteSize The format of the file (one of the <code>_FORMAT</code> constants). In the case of <code>LOCAL_FILE_TYPE</code>, the byte size.
     *
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func setFileType(fileType: Int64, formatOrByteSize: Int64): Bool {
        if (FTPReply.isPositiveCompletion(`type`(fileType, formatOrByteSize))) {
            this.fileType = fileType
            this.fileFormat = formatOrByteSize
            return true
        }
        return false
    }

    /**
     * Sets whether the IP address from the server's response should be used. Until 3.9.0, this has always been the case. Beginning with 3.9.0, that IP address
     * will be silently ignored, and replaced with the remote IP address of the control connection, unless this configuration option is given, which restores
     * the old behavior. To enable this by default, use the system property {@link FTPClient#FTP_IP_ADDRESS_FROM_PASV_RESPONSE}.
     *
     * @param usingIpAddressFromPasvResponse True, if the IP address from the server's response should be used (pre-3.9.0 compatible behavior), or false (ignore
     *                                       that IP address).
     * @see FTPClient#FTP_IP_ADDRESS_FROM_PASV_RESPONSE
     * @see #isIpAddressFromPasvResponse
     * @since 3.9.0
     */
    public func setIpAddressFromPasvResponse(usingIpAddressFromPasvResponse: Bool): Unit {
        this.ipAddressFromPasvResponse = usingIpAddressFromPasvResponse
    }

    /**
     * You can set this to true if you would like to get hidden files when {@link #listFiles} too. A <code>LIST -a</code> will be issued to the ftp server. It
     * depends on your ftp server if you need to call this method, also don't expect to get rid of hidden files if you call this method with "false".
     *
     * @param listHiddenFiles true if hidden files should be listed
     * @since 2.0
     */
    public func setListHiddenFiles(listHiddenFiles: Bool): Unit {
        this.listHiddenFiles = listHiddenFiles
    }

    /**
     * Issue the FTP MFMT command (not supported by all servers) which sets the last modified time of a file.
     *
     * The timestamp should be in the form <code>yyyyMMDDhhmmss</code>. It should also be in GMT, but not all servers honor this.
     *
     * An FTP server would indicate its support of this feature by including "MFMT" in its response to the FEAT command, which may be retrieved by
     * FTPClient.features()
     *
     * @param pathname The file path for which last modified time is to be changed.
     * @param timeval  The timestamp to set to, in <code>yyyyMMDDhhmmss</code> format.
     * @return true if successfully set, false if not
     * @throws IOException if an I/O error occurs.
     * @since 2.2
     * @see <a href="http://tools.ietf.org/html/draft-somers-ftp-mfxx-04">http://tools.ietf.org/html/draft-somers-ftp-mfxx-04</a>
     */
    public func setModificationTime(pathname: String, timeval: String): Bool {
        return FTPReply.isPositiveCompletion(mfmt(pathname, timeval))
    }

    /**
     * set the factory used for parser creation to the supplied factory object.
     *
     * @param parserFactory factory object used to create FTPFileEntryParsers
     *
     * @see org.apache.commons.net.ftp.parser.FTPFileEntryParserFactory
     * @see org.apache.commons.net.ftp.parser.DefaultFTPFileEntryParserFactory
     */
    public func setParserFactory(parserFactory: FTPFileEntryParserFactory): Unit {
        this.parserFactory = parserFactory
    }

    /**
     * Sets the local IP address to use in passive mode. Useful when there are multiple network cards.
     *
     * @param inetAddress The local IP address of this machine.
     */
    public func setPassiveLocalIPAddress(inetAddress: SocketAddress): Unit {
        this.passiveLocalHost = inetAddress.hostAddress
    }

    /**
     * Sets the local IP address to use in passive mode. Useful when there are multiple network cards.
     *
     * @param ipAddress The local IP address of this machine.
     * @throws UnknownHostException if the ipAddress cannot be resolved
     */
    public func setPassiveLocalIPAddress(ipAddress: String): Unit {
        this.passiveLocalHost = ipAddress
    }

    /**
     * Enables or disables passive mode NAT workaround. If enabled, a site-local PASV mode reply address will be replaced with the remote host address to which
     * the PASV mode request was sent (unless that is also a site local address). This gets around the problem that some NAT boxes may change the reply.
     * <p>
     * The default is true, i.e. site-local replies are replaced.
     * </p>
     *
     * @deprecated (3.6) use {@link #setPassiveNatWorkaroundStrategy(HostnameResolver)} instead
     * @param enabled true to enable replacing internal IP's in passive mode.
       @Deprecated
       public func setPassiveNatWorkaround(enabled: Bool): Unit {
        this.passiveNatWorkaroundStrategy = enabled ? new NatServerResolverImpl(this) : null
       }
     */

    /**
     * Sets the workaround strategy to replace the PASV mode reply addresses. This gets around the problem that some NAT boxes may change the reply.
     *
     * The default implementation is {@code NatServerResolverImpl}, i.e. site-local replies are replaced.
     *
     * @param resolver strategy to replace internal IP's in passive mode or null to disable the workaround (i.e. use PASV mode reply address.)
     * @since 3.6
     */
    public func setPassiveNatWorkaroundStrategy(resolver: HostnameResolver): Unit {
        this.passiveNatWorkaroundStrategy = resolver
    }

    /**
     * Sets the value to be used for the data socket SO_RCVBUF option. If the value is positive, the option will be set when the data socket has been created.
     *
     * @param bufSize The size of the buffer, zero or negative means the value is ignored.
     * @since 3.3
     */
    public func setReceieveDataSocketBufferSize(bufSize: Int64): Unit {
        receiveDataSocketBufferSize = bufSize
    }

    /**
     * Enable or disable verification that the remote host taking part of a data connection is the same as the host to which the control connection is attached.
     * The default is for verification to be enabled. You may set this value at any time, whether the FTPClient is currently connected or not.
     *
     * @param enable True to enable verification, false to disable verification.
     */
    public func setRemoteVerificationEnabled(enable: Bool): Unit {
        remoteVerificationEnabled = enable
    }

    /**
     * Sets the external IP address to report in EPRT/PORT commands in active mode. Useful when there are multiple network cards.
     *
     * @param ipAddress The external IP address of this machine.
     * @throws UnknownHostException if the ipAddress cannot be resolved
     * @since 3.1
     * @see #getReportHostAddress()
     */
    public func setReportActiveExternalIPAddress(ipAddress: String): Unit {
        this.reportActiveExternalHost = ipAddress
    }

    /**
     * Sets the restart offset for file transfers.
     * <p>
     * The restart command is not sent to the server immediately. It is sent when a data connection is created as part of a subsequent command. The restart
     * marker is reset to zero after use.
     * </p>
     * <p>
     * <b>Note: This method should only be invoked immediately prior to the transfer to which it applies.</b>
     *
     * @param offset The offset into the remote file at which to start the next file transfer. This must be a value greater than or equal to zero.
     */
    public func setRestartOffset(offset: Int64): Unit {
        if (offset >= 0) {
            restartOffset = offset
        }
    }

    /**
     * Sets the value to be used for the data socket SO_SNDBUF option. If the value is positive, the option will be set when the data socket has been created.
     *
     * @param bufSize The size of the buffer, zero or negative means the value is ignored.
     * @since 3.3
     */
    public func setSendDataSocketBufferSize(bufSize: Int64): Unit {
        sendDataSocketBufferSize = bufSize
    }

    /**
     * Sets whether to use EPSV with IPv4. Might be worth enabling in some circumstances.
     *
     * For example, when using IPv4 with NAT it may work with some rare configurations. E.g. if FTP server has a static PASV address (external network) and the
     * client is coming from another internal network. In that case the data connection after PASV command would fail, while EPSV would make the client succeed
     * by taking just the port.
     *
     * @param selected value to set.
     * @since 2.2
     */
    public func setUseEPSVwithIPv4(selected: Bool): Unit {
        this.useEPSVwithIPv4 = selected
    }

    private func storeFile(command: String, remote: ?String, local: InputStream): Bool {
        return _storeFile(command, remote, local)
    }

    /**
     * Stores a file on the server using the given name and taking input from the given InputStream. This method does NOT close the given InputStream. If the
     * current file type is ASCII, line separators in the file are transparently converted to the NETASCII format (i.e., you should not attempt to create a
     * special InputStream to do this).
     *
     * @param remote The name to give the remote file.
     * @param local  The local InputStream from which to read the file.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException                  If the FTP server prematurely closes the connection as a result of the client being idle or some
     *                                                       other reason causing the server to send FTP reply code 421. This exception may be caught either as
     *                                                       an IOException or independently as itself.
     * @throws org.apache.commons.net.io.CopyStreamException If an I/O error occurs while actually transferring the file. The CopyStreamException allows you to
     *                                                       determine the number of bytes transferred and the IOException causing the error. This exception may
     *                                                       be caught either as an IOException or independently as itself.
     * @throws IOException                                   If an I/O error occurs while either sending a command to the server or receiving a reply from the
     *                                                       server.
     */
    public func storeFile(remote: String, local: InputStream): Bool {
        return storeFile(FTPCmd.STOR, remote, local)
    }

    private func storeFileStream(command: String, remote: ?String): ?OutputStream {
        return _storeFileStream(command, remote.getOrThrow())
    }

    /**
     * Returns an OutputStream through which data can be written to store a file on the server using the given name. If the current file type is ASCII, the
     * returned OutputStream will convert line separators in the file to the NETASCII format (i.e., you should not attempt to create a special OutputStream to
     * do this). You must close the OutputStream when you finish writing to it. The OutputStream itself will take care of closing the parent data connection
     * socket upon being closed.
     * <p>
     * <b>To finalize the file transfer you must call {@link #completePendingCommand completePendingCommand } and check its return value to verify success.</b>
     * If this is not done, subsequent commands may behave unexpectedly.
     *
     * @param remote The name to give the remote file.
     * @return An OutputStream through which the remote file can be written. If the data connection cannot be opened (e.g., the file does not exist), null is
     *         returned (in which case you may check the reply code to determine the exact reason for failure).
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func storeFileStream(remote: String): ?OutputStream {
        return storeFileStream(FTPCmd.STOR, remote)
    }

    /**
     * Stores a file on the server using a unique name assigned by the server and taking input from the given InputStream. This method does NOT close the given
     * InputStream. If the current file type is ASCII, line separators in the file are transparently converted to the NETASCII format (i.e., you should not
     * attempt to create a special InputStream to do this).
     *
     * @param local The local InputStream from which to read the file.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException                  If the FTP server prematurely closes the connection as a result of the client being idle or some
     *                                                       other reason causing the server to send FTP reply code 421. This exception may be caught either as
     *                                                       an IOException or independently as itself.
     * @throws org.apache.commons.net.io.CopyStreamException If an I/O error occurs while actually transferring the file. The CopyStreamException allows you to
     *                                                       determine the number of bytes transferred and the IOException causing the error. This exception may
     *                                                       be caught either as an IOException or independently as itself.
     * @throws IOException                                   If an I/O error occurs while either sending a command to the server or receiving a reply from the
     *                                                       server.
     */
    public func storeUniqueFile(local: InputStream): Bool {
        return storeFile(FTPCmd.STOU, None, local)
    }

    /**
     * Stores a file on the server using a unique name derived from the given name and taking input from the given InputStream. This method does NOT close the
     * given InputStream. If the current file type is ASCII, line separators in the file are transparently converted to the NETASCII format (i.e., you should
     * not attempt to create a special InputStream to do this).
     *
     * @param remote The name on which to base the unique name given to the remote file.
     * @param local  The local InputStream from which to read the file.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException                  If the FTP server prematurely closes the connection as a result of the client being idle or some
     *                                                       other reason causing the server to send FTP reply code 421. This exception may be caught either as
     *                                                       an IOException or independently as itself.
     * @throws org.apache.commons.net.io.CopyStreamException If an I/O error occurs while actually transferring the file. The CopyStreamException allows you to
     *                                                       determine the number of bytes transferred and the IOException causing the error. This exception may
     *                                                       be caught either as an IOException or independently as itself.
     * @throws IOException                                   If an I/O error occurs while either sending a command to the server or receiving a reply from the
     *                                                       server.
     */
    public func storeUniqueFile(remote: ?String, local: InputStream): Bool {
        return storeFile(FTPCmd.STOU, remote, local)
    }

    /**
     * Returns an OutputStream through which data can be written to store a file on the server using a unique name assigned by the server. If the current file
     * type is ASCII, the returned OutputStream will convert line separators in the file to the NETASCII format (i.e., you should not attempt to create a
     * special OutputStream to do this). You must close the OutputStream when you finish writing to it. The OutputStream itself will take care of closing the
     * parent data connection socket upon being closed.
     * <p>
     * <b>To finalize the file transfer you must call {@link #completePendingCommand completePendingCommand } and check its return value to verify success.</b>
     * If this is not done, subsequent commands may behave unexpectedly.
     *
     * @return An OutputStream through which the remote file can be written. If the data connection cannot be opened (e.g., the file does not exist), null is
     *         returned (in which case you may check the reply code to determine the exact reason for failure).
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func storeUniqueFileStream(): ?OutputStream {
        return storeFileStream(FTPCmd.STOU, None)
    }

    /**
     * Returns an OutputStream through which data can be written to store a file on the server using a unique name derived from the given name. If the current
     * file type is ASCII, the returned OutputStream will convert line separators in the file to the NETASCII format (i.e., you should not attempt to create a
     * special OutputStream to do this). You must close the OutputStream when you finish writing to it. The OutputStream itself will take care of closing the
     * parent data connection socket upon being closed.
     * <p>
     * <b>To finalize the file transfer you must call {@link #completePendingCommand completePendingCommand } and check its return value to verify success.</b>
     * If this is not done, subsequent commands may behave unexpectedly.
     *
     * @param remote The name on which to base the unique name given to the remote file.
     * @return An OutputStream through which the remote file can be written. If the data connection cannot be opened (e.g., the file does not exist), null is
     *         returned (in which case you may check the reply code to determine the exact reason for failure).
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func storeUniqueFileStream(remote: ?String): ?OutputStream {
        return storeFileStream(FTPCmd.STOU, remote)
    }

    /**
     * Issue the FTP SMNT command.
     *
     * @param pathname The pathname to mount.
     * @return True if successfully completed, false if not.
     * @throws FTPConnectionClosedException If the FTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                      causing the server to send FTP reply code 421. This exception may be caught either as an IOException or
     *                                      independently as itself.
     * @throws IOException                  If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
     */
    public func structureMount(pathname: String): Bool {
        return FTPReply.isPositiveCompletion(smnt(pathname))
    }
}

public interface Configurable {

    /**
     * @param config the object containing the configuration data
     * @throws IllegalArgumentException if the elements of the <code>config</code> are somehow inadequate to configure the Configurable object.
     */
    func configure(config: ?FTPClientConfig): Unit
}

public class CSL <: CopyStreamListener {
    private let parent: FTPClient
    private let idleMillis: Int64
    private let current_read_TimeoutMillis: Int64
    private let current_write_TimeoutMillis: Int64

    //当前时间与 1970 年 1 月 1 日午夜 UTC（协调世界时）之间的差异，以毫秒为单位
    private var lastIdleTimeMillis: Int64 = Duration.since(DateTime.UnixEpoch).toMilliseconds();
    private var notAcked: Int32
    private var acksAcked: Int32
    private var ioErrors: Int32

    //主构造函数
    CSL(parent: FTPClient, idleDuration: Duration, maxWaitDuration: Duration) {
        this.idleMillis = idleDuration.toMilliseconds()
        this.parent = parent
        this.current_write_TimeoutMillis = parent.writeTimeout.getOrThrow().toMilliseconds()
        this.current_read_TimeoutMillis = parent.readTimeout.getOrThrow().toMilliseconds()
        parent.writeTimeout = maxWaitDuration
        parent.readTimeout = maxWaitDuration

        notAcked = 0
        acksAcked = 0
        ioErrors = 0
    }

    public override func bytesTransferred(event: CopyStreamEvent): Unit {
        bytesTransferred(event.getTotalBytesTransferred(), event.getBytesTransferred(), event.getStreamSize());
    }

    public override func bytesTransferred(totalBytesTransferred: Int64, bytesTransferred: Int64, streamSize: Int64): Unit {
        let nowMillis: Int64 = Duration.since(DateTime.UnixEpoch).toMilliseconds();

        if (nowMillis - lastIdleTimeMillis > idleMillis) {
            try {
                parent.__noop();
                acksAcked++;
            } catch (e: SocketTimeoutException) {
                notAcked++;
            } catch (e: IOException) {
                ioErrors++;
                // Ignored
            }
            lastIdleTimeMillis = nowMillis
        }
    }

    func cleanUp(): Array<Int32> {
        let remain: Int32 = notAcked;
        try {
            while (notAcked > 0) {
                parent.getReply(); // we do want to see these
                notAcked--; // only decrement if actually received
            }
        } catch (e: SocketTimeoutException) { // NET-584
        // ignored
        } finally {
            parent.writeTimeout = Duration.millisecond * current_write_TimeoutMillis
            parent.readTimeout = Duration.millisecond * current_read_TimeoutMillis
        }

        var debug_counts: Array<Int32> = [acksAcked, remain, notAcked, ioErrors];
        return debug_counts; // debug counts
    }
}

class DurationUtils {

    /**
     * Tests whether the given Duration is positive (&gt;0).
     *
     * @param duration the value to test
     * @return whether the given Duration is positive (&gt;0).
     */
    static func isPositive(duration: ?Duration): Bool {
        if (duration == None) {
            return false;
        } else {
            return (duration.getOrThrow() > Duration.Zero);
        }
    }

    static func toMillisInt(duration: Duration): Int32 {
        let millis: Int64 = duration.toMilliseconds();

        if (millis > 0) {
            return min(Int32(millis), Int32.Max);
        } else {
            return max(Int32(millis), Int32.Min);
        }
    }

    static func zeroIfNull(controlIdle: ?Duration): Duration {
        if (controlIdle == None) {
            return Duration.Zero;
        } else {
            return controlIdle.getOrThrow();
        }
    }
}
