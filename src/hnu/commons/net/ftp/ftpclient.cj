package hnu.commons.net.ftp;

from std import regex.*;
from std import random.*;
from std import collection.*;
from std import convert.*;
import hnu.commons.net.io.Util;
import hnu.commons.net.io.FromNetASCIIInputStream;

public class FTP_Client <: FTP & Configurable {

    //系统属性，可用于重写系统类型（被定义后可用于创建任何自动创建的解析器）
    public static let  FTP_SYSTEM_TYPE : String = "org.apache.commons.net.ftp.systemType";

    //系统属性，可用于重写系统类型（在SYST命令失败时将使用该值）
    public static let FTP_SYSTEM_TYPE_DEFAULT : String = "org.apache.commons.net.ftp.systemType.default";


    //定义{@link#isIpAddressFromPasvResponse（）}默认值的系统属性。
    //此属性（如果存在）为以下内容配置默认值：
    //如果客户端接收到服务器对PASV请求的响应，则该响应将包含一个IP地址。如果此属性为true，则客户端将根据服务器的请求使用该IP地址。
    //如果此属性为false或不存在，则客户端将忽略该IP地址，而是使用控制连接的远程地址。
    /*
    * @see #isIpAddressFromPasvResponse()
    * @see #setIpAddressFromPasvResponse(boolean)
    * @since 3.9.0
    */
    public static let FTP_IP_ADDRESS_FROM_PASV_RESPONSE : String = "org.apache.commons.net.ftp.ipAddressFromPasvResponse";

    
    //可选systemType属性文件（{@value}）的名称，该文件是使用{@link Class#getResourceAsStream（String）}加载
    //类型是systemType（由｛@link FTPClient#getSystemType｝确定）
    //值是替换类型或parserClass，它被传递给｛@link FTPFileEntryParserFactory#createFileEntryParser（String）｝
    /**例子
     * <pre>
     * Plan 9=Unix
     * OS410=org.apache.commons.net.ftp.parser.OS400FTPEntryParser
     * </pre>
     */
    public static let SYSTEM_TYPE_PROPERTIES : String = "/systemType.properties";

    //一个常数，表示FTP会话希望所有传输都发生在客户端（本地）和服务器之间，并且服务器应连接到客户端的数据端口以启动数据传输。
    //这是创建FTPClient实例时的默认数据连接模式。
    public static let ACTIVE_LOCAL_DATA_CONNECTION_MODE : Int32= 0;

    //一个常量，指示FTP会话希望所有传输都发生在两个远程服务器之间
    //并且客户端连接的服务器应连接到另一个服务器的数据端口以启动数据传输。
    public static let ACTIVE_REMOTE_DATA_CONNECTION_MODE : Int32= 1;

    //指示FTP会话期望所有传输发生在客户端（本地）和服务器之间并且服务器处于被动模式的常数，
    //要求客户端连接到服务器的数据端口以启动传输。
    public static let PASSIVE_LOCAL_DATA_CONNECTION_MODE : Int32= 2;

    /**
     * A constant indicating the FTP session is expecting all transfers to occur between two remote servers and that the server the client is connected to is in
     * passive mode, requiring the other server to connect to the first server's data port to initiate a data transfer.
     */
    public static let PASSIVE_REMOTE_DATA_CONNECTION_MODE : Int32 = 3;

    /** Pattern for PASV mode responses. Groups: (n,n,n,n),(n),(n) */
    private static let PARMS_PAT : Regex =Regex("(\\d{1,3},\\d{1,3},\\d{1,3},\\d{1,3}),(\\d{1,3}),(\\d{1,3})");

    private static let properties_singleton : PropertiesSingleton = PropertiesSingleton();

    private static func getOverrideProperties() : Properties{
        return properties_singleton.PROPERTIES;
    }


    static func parsePathname(reply: String) : String {
        
        let param : String= reply[(REPLY_CODE_LEN + 1)..reply.size];
        if (param.startsWith("\"")) {
            let  sb : StringBuilder = StringBuilder();
            var quoteSeen : Bool= false;
            // start after initial quote
            let param_temp =param[1..param.size]; 
            for (c in param_temp) {
                let ch : Char= Char(c);
                if (ch == '"') {
                    if (quoteSeen) {
                        sb.append(ch);
                        quoteSeen = false;
                    } else {
                        // don't output yet, in case doubled
                        quoteSeen = true;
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

    private var dataConnectionMode : Int32;
    private var dataTimeout : Duration;

    private var passivePort : UInt16;
    private var passiveHost : String;
    private let random : Random;
    private var activeMinPort : Int32;
    private var activeMaxPort : Int32;
    private var activeExternalHost: ?String = None;

    /** overrides __activeExternalHost in EPRT/PORT commands. */
    private var reportActiveExternalHost: ?String = None;
    /** The address to bind to on passive connections, if necessary. */
    private var passiveLocalHost: ?String = None;
    private var fileType : Int64;
    
    private var fileFormat : Int32;// fields are written, but currently not read
    private var fileStructure : Int32;// field is written, but currently not read
    private var fileTransferMode : Int32;// field is written, but currently not read

    private var remoteVerificationEnabled : Bool;

    private var restartOffset : Int64;

    private var parserFactory : FTPFileEntryParserFactory;

    private var bufferSize : Int32; // buffersize for buffered data streams

    private var sendDataSocketBufferSize : Int32;

    private var receiveDataSocketBufferSize : Int32;

    private var listHiddenFiles : Bool;

    private var useEPSVwithIPv4 : Bool; // whether to attempt EPSV with an IPv4 connection

    // __systemName is a cached value that should not be referenced directly
    // except when assigned in getSystemName and __initDefaults.
    private var systemName : String;

    // __entryParser is a cached value that should not be referenced directly
    // except when assigned in listFiles(String, String) and __initDefaults.
    private var entryParser :? FTPFileEntryParser ;

    // Key used to create the parser; necessary to ensure that the parser type is not ignored
    private var entryParserKey : String;

    private var configuration :? FTPClientConfig;

    // Listener used by store/retrieve methods to handle keepalive
    private var copyStreamListener : CopyStreamListener;

    // How long to wait before sending another control keep-alive message
    private var controlKeepAliveTimeout : Duration= Duration.Zero;

    // How long to wait for keepalive message replies before continuing
    // Most FTP servers don't seem to support concurrent control and data connection usage
    private var controlKeepAliveReplyTimeout : Duration= Duration.second;

    // Debug counts for NOOP acks
    private var cslDebug : Array<Int32>;

    /**
     * Enable or disable replacement of internal IP in passive mode. Default enabled using {code NatServerResolverImpl}.
     */
    private var passiveNatWorkaroundStrategy : HostnameResolver= NatServerResolverImpl(this);

    /** Controls the automatic server encoding detection (only UTF-8 supported). */
    private var autodetectEncoding : Bool;

    /** Map of FEAT responses. If null, has not been initialized. */
    private var featuresMap : HashMap<String, Set<String>>;

    private var ipAddressFromPasvResponse : Bool= Boolean.getBoolean(FTPClient.FTP_IP_ADDRESS_FROM_PASV_RESPONSE);


    /**
     * Default FTPClient constructor. Creates a new FTPClient instance with the data connection mode set to <code> ACTIVE_LOCAL_DATA_CONNECTION_MODE </code>,
     * the file type set to <code> FTP.ASCII_FILE_TYPE </code>, the file format set to <code> FTP.NON_PRINT_TEXT_FORMAT </code>, the file structure set to
     * <code> FTP.FILE_STRUCTURE </code>, and the transfer mode set to <code> FTP.STREAM_TRANSFER_MODE </code>.
     * <p>
     * The list parsing auto-detect feature can be configured to use lenient future dates (short dates may be up to one day in the future) as follows:
     *
     * <pre>
     * FTPClient ftp = new FTPClient();
     * FTPClientConfig config = new FTPClientConfig();
     * config.setLenientFutureDates(true);
     * ftp.configure(config);
     * </pre>
     */
    
    public FTP_Client() {
        initDefaults();
        dataTimeout = Duration.millisecond * (-1);
        remoteVerificationEnabled = true;
        parserFactory = DefaultFTPFileEntryParserFactory();
        configuration = None;
        listHiddenFiles = false;
        useEPSVwithIPv4 = false;
        random = Random();
        passiveLocalHost = None;
    }

    protected override func _connectAction_() : Unit{
        _connectAction_(None);
    }

    /**
     * @param socketIsReader the reader to reuse (if non-null)
     * @throws IOException on error
     * @since 3.4
     */
   
    protected override func _connectAction_(socketIsReader: ?InputStream) : Unit {
        super._connectAction_(socketIsReader); // sets up _input_ and _output_
        initDefaults();
        // must be after super._connectAction_(), because otherwise we get an
        // Exception claiming we're not connected
        if (autodetectEncoding) {
            let oldReplyLines :  ArrayList<String>= ArrayList(_replyLines);
            let oldReplyCode : Int64= _replyCode;
            if (hasFeature("UTF8") || hasFeature("UTF-8")) // UTF8 appears to be the default
            {
                _controlInput_ = CRLFLineReader(_socket_.getOrThrow());
                _controlOutput_ = StringWriter<OutputStream>(_socket_.getOrThrow());
            }
            // restore the original reply (server greeting)
            _replyLines.clear();
            _replyLines.appendAll(oldReplyLines);
            _replyCode = oldReplyCode;
            _newReplyString = true;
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

    protected func _parseExtendedPassiveModeReply(reply_src : String) : Unit{
        var reply : String =reply_src[(reply_src.indexOf("(").getOrThrow()+1)..reply_src.indexOf(")").getOrThrow()].trimAscii();

        let delim1 : Char= Char(reply[0]);
        let delim2 : Char= Char(reply[1]);
        let delim3 : Char= Char(reply[2]);
        let delim4 : Char= Char(reply[(reply.size-1)]);  //reply.charAt(reply.length() - 1)  //reply.size-1=reply.length() - 1

        if (delim1 != delim2 || delim2 != delim3 || delim3 != delim4) {
            throw MalformedServerReplyException("Could not parse extended passive host information.\nServer Reply: " + reply);
        }

        let  port : UInt16;
        try {
            var poor_string : String =reply[3..(reply.size-1)];
            port = UInt16.tryParse(poor_string).getOrThrow();
        } catch ( e : NumberFormatException) {
            throw MalformedServerReplyException("Could not parse extended passive host information.\nServer Reply: " + reply);
        }

        // in EPSV mode, the passive host address is implicit
        this.passiveHost = remoteAddress.hostAddress;
        this.passivePort = port;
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
    protected func _retrieveFile(command : String, remote : String, local : OutputStream) : Bool{
        let socket :? StreamingSocket = _openDataConnection_(command, remote);

        if (socket.isNone()) {
            return false;
        }

        var input :? InputStream= None;
        var csl :? CSL = None;
        try {
            try {
                if (fileType == ASCII_FILE_TYPE) {
                    input = FromNetASCIIInputStream(getBufferedInputStream(socket.getInputStream()));
                } else {
                    input = getBufferedInputStream(socket.getInputStream());
                }

                if (DurationUtils.isPositive(controlKeepAliveTimeout)) {
                    csl = CSL(this, controlKeepAliveTimeout, controlKeepAliveReplyTimeout);
                }

                // Treat everything else as binary for now
                Util.copyStream(input, local, getBufferSize(), CopyStreamEvent.UNKNOWN_STREAM_SIZE, mergeListeners(csl), false);
            } finally {
                Util.closeQuietly(input);
            }
            // Get the transfer response
            return completePendingCommand();
        } finally {
            Util.closeQuietly(socket);
            if (!csl.isNone()) {
                cslDebug = csl.getOrThrow().cleanUp(); // fetch any outstanding keepalive replies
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
    protected func _retrieveFileStream(command :String , remote : String ) :? InputStream {
        let socket :? StreamingSocket= _openDataConnection_(command, remote);

        if (socket.isNone()) {
            return None;
        }

        let input : InputStream;
        if (fileType == ASCII_FILE_TYPE) {
            // We buffer ascii transfers because the buffering has to
            // be interposed between FromNetASCIIOutputSream and the underlying
            // socket input stream. We don't buffer binary transfers
            // because we don't want to impose a buffering policy on the
            // programmer if possible. Programmers can decide on their
            // own if they want to wrap the SocketInputStream we return
            // for file types other than ASCII.
            input =FromNetASCIIInputStream(getBufferedInputStream(socket.getInputStream()));
        } else {
            input = socket.getOrThrow().getInputStream();
        }
        return org.apache.commons.net.io.SocketInputStream(socket, input);
    }

    /**
     * @since 3.1
     * @param command the command to send
     * @param remote  the remote file name
     * @param local   The local InputStream from which to read the data to be written/appended to the remote file.
     * @return true if successful
     * @throws IOException on error
     */
    protected func _storeFile(command : String, remote : String, local : InputStream) : Bool{
        let socket :? StreamingSocket= _openDataConnection_(command, remote);

        if (socket.isNone()) {
            return false;
        }

        let output : OutputStream;

        if (fileType == ASCII_FILE_TYPE) {
            output = ToNetASCIIOutputStream(getBufferedOutputStream(socket.getOutputStream()));
        } else {
            output = getBufferedOutputStream(socket.getOutputStream());
        }

        var csl :? CSL = None;
        if (DurationUtils.isPositive(controlKeepAliveTimeout)) {
            csl = CSL(this, controlKeepAliveTimeout, controlKeepAliveReplyTimeout);
        }

        // Treat everything else as binary for now
        try {
            Util.copyStream(local, output, getBufferSize(), CopyStreamEvent.UNKNOWN_STREAM_SIZE, mergeListeners(csl), false);
            output.flush(); // ensure the file is fully written
            socket.getOrThrow().close(); // done writing the file

            // Get the transfer response
            return completePendingCommand();
        } catch (e:IOException) {
            Util.closeQuietly(output); // ignore close errors here
            Util.closeQuietly(socket); // ignore close errors here
            throw e;
        } finally {
            if (!csl.isNone()) {
                cslDebug = csl.getOrThrow().cleanUp(); // fetch any outstanding keepalive replies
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
    protected func _storeFileStream(command : String, remote : String) :? OutputStream{
        let socket :? StreamingSocket = _openDataConnection_(command, remote);

        if (socket.isNone()) {
            return None;
        }

        let output : OutputStream;
        if (fileType == ASCII_FILE_TYPE) {
            // We buffer ascii transfers because the buffering has to
            // be interposed between ToNetASCIIOutputSream and the underlying
            // socket output stream. We don't buffer binary transfers
            // because we don't want to impose a buffering policy on the
            // programmer if possible. Programmers can decide on their
            // own if they want to wrap the SocketOutputStream we return
            // for file types other than ASCII.
            output = ToNetASCIIOutputStream(getBufferedOutputStream(socket.getOutputStream()));
        } else {
            output = socket.getOutputStream();
        }
        return SocketOutputStream(socket, output);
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
    public func abort() : Bool{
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
    public func allocate(bytes : Int32) : Bool{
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
    public func allocate(bytes : Int32, recordSize : Int32) : Bool {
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
    public func allocate(bytes : Int64) : Bool{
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
    public func allocate(bytes : Int64, recordSize : Int32) : Bool{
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
    public func appendFile(remote : String,local : InputStream) : Bool{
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
    public func appendFileStream(remote : String) : OutputStream {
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
    public func  changeToParentDirectory() : Bool {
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
    public func changeWorkingDirectory(pathname : String): Bool {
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
    public func completePendingCommand() : Bool {
        return FTPReply.isPositiveCompletion(getReply());
    }

    /**
     * Implementation of the {@link Configurable Configurable} interface. In the case of this class, configuring merely makes the config object available for
     * the factory methods that construct parsers.
     *
     * @param config {@link FTPClientConfig FTPClientConfig} object used to provide non-standard configurations to the parser.
     * @since 1.4
     */
    public override func configure( config : FTPClientConfig) : Unit{
        this.configuration = config;
    }

    // package access for test purposes
    func createParser( parserKey :? String) : Unit {
        // We cache the value to avoid creation of a new object every
        // time a file listing is generated.
        // Note: we don't check against a null parserKey (NET-544)
        if (entryParser.isNone() || parserKey.isNone() && !(entryParserKey==parserKey.getOrThrow())) {
            if (!parserKey.isNone()) {
                // if a parser key was supplied in the parameters,
                // use that to create the parser
                entryParser = parserFactory.createFileEntryParser(parserKey.getOrThrow());
                entryParserKey = parserKey.getOrThrow();

            } else // if no parserKey was supplied, check for a configuration
            // in the params, and if it has a non-empty system type, use that.
            if ( !configuration.isNone() && configuration.getOrThrow().getServerSystemKey().size > 0) {
                entryParser = parserFactory.createFileEntryParser(configuration.getOrThrow());
                entryParserKey = configuration.getOrThrow().getServerSystemKey();
            } else {
                // if a parserKey hasn't been supplied, and a configuration
                // hasn't been supplied, and the override property is not set
                // then autodetect by calling
                // the SYST command and use that to choose the parser.
                var systemType :? String = System.getProperty(FTP_SYSTEM_TYPE);
                if (systemType.isNone()) {
                    systemType = getSystemType(); // cannot be null
                    let  _override_ :? Properties= getOverrideProperties();
                    if (!_override_.isNone()) {
                        let  newType :? String= _override_.getProperty(systemType);
                        if (!newType.isNone()) {
                            systemType = newType;
                        }
                    }
                }
                if (!configuration.isNone()) { // system type must have been empty above
                    entryParser = parserFactory.createFileEntryParser(FTPClientConfig(systemType.getOrThrow(), configuration.getOrThrow()));
                } else {
                    entryParser = parserFactory.createFileEntryParser(systemType.getOrThrow());
                }
                entryParserKey = systemType.getOrThrow();
            }
        }
    }
}