package commonsNet.ftp

import commonsNet.io.CopyStreamAdapter
import commonsNet.io.closeQuietly
import commonsNet.io.copyStream
import commonsNet.io.FromNetAsciiInputStream
import commonsNet.io.ToNetAsciiInputStream
import commonsNet.io.ToNetAsciiOutputStream
import commonsNet.io.CopyStreamListener
import commonsNet.io.CopyStreamEvent
import commonsNet.MalformedServerReplyException
import std.socket.StreamingSocket
import std.socket.ServerSocket
import std.socket.TcpServerSocket
import std.socket.TcpSocket
import std.socket.UnixSocket
import std.socket.SocketAddress
import std.socket.SocketAddressKind
import std.socket.SocketException
import std.socket.SocketTimeoutException
import std.regex.Regex
import std.io.StringReader
import std.io.StringWriter
import std.io.InputStream
import std.io.OutputStream
import std.io.BufferedInputStream
import std.io.BufferedOutputStream
import std.io.IOException
import std.collection.ArrayList
import std.collection.HashMap
import std.collection.Set
import std.collection.HashSet
import std.collection.map
import std.collection.collectArray
import std.convert.Parsable
import std.time.Duration
import std.time.DateTime
import std.random.Random

/**
 * FTPClient 封装了从 FTP 服务器存储和获取文件所需的所有功能。这个类处理了与 FTP 服务器交互的所有低级细节，并提供方便的更高级别接口。\n
 * 在执行任何操作之前，您必须首先使用｛@link hnu.coommons.net.SocketClient#connect() connect｝方法连接到服务器，最后在完全完成与服务器的交互后使用｛@link hnu.commmons.net.SocketClient#disconnect() disconnect} 方法。
 * 然后，您需要检查 FTP 回复代码，看看连接是否成功。\n
 * \n
 * FTPClient 中所有 FTP 命令方法，要么返回布尔值，要么返回其他值。\n
 * 布尔方法在 FTP 服务器给出成功完成回复时返回 true ，在给出发生错误或失败的回复时返回 false 。\n
 * 其他方法会返回包含 FTP 命令的更高级别的数据，如果服务器给出发生错误或失败的回复，则返回None。如果您想访问成功或失败的确切 FTP 回复代码，则必须在成功或失败后调用{@link FTP#getReplyCode getReplyCode()}方法。\n
 * \n
 * 默认设置为： FTP.ASCII_FILE_TYPE , FTP.NON_PRINT_TEXT_FORMAT , FTP.STREAM_TRANSFER_MODE , FTP.FILE_STRUCTURE 。\n
 * 唯一直接支持的文件类型是 FTP.ASCII_FILE_TYPE 和 FTP.BINARY_FILE_TYPE 。
 * 要传输EBCDIC和其他不受支持的文件类型，您可以创建自己的过滤器 InputStreams 和 OutputStreams ，将它们封装在 FTPClient 方法返回的流或需要的流周围，以实现特定的数据转换或处理逻辑。
 * FTPClient 使用｛@link hnu.coommons.net.io#ToNetASCIIOutputStream() NetASCII｝过滤流来提供对ASCII文件的透明处理。\n
 * \n
 * 唯一支持的格式、传输模式和文件结构分别为 FTP.NON_PRINT_TEXT_FORMAT , FTP.STREAM_TRANSFER_MODE , FTP.FILE_STRUCTURE 。\n
 * \n
 * FTPClient 在每次需要服务器连接到客户端数据端口的传输前，会自动发出新的 PORT（或 EPRT）命令。这样做确保了在 Windows 、Unix 和 Macintosh 平台上的行为一致和无问题。
 * 此举也减轻了程序员需要手动发出 PORT（或 EPRT）命令以及处理不同平台相关问题的负担。\n
 * \n
 * 为了安全起见，所有连接到客户端的数据连接都会进行验证，以确保其来源于预期的主机和端口。
 * 如果数据连接由意外的一方发起，FTPClient会关闭套接字并抛出 IOException 异常。
 * 您可以通过调用 {@link#setRemoteVerificationEnabled() setRemoteVerificationEnabled()} 方法来禁用这种行为。\n
 * \n
 * FTP服务器可能会选择在客户端空闲一定时间后（通常是900秒）提前关闭连接。
 * 当FTPClient收到 {@link FTPReply#SERVICE_NOT_AVAILABLE} 响应时，表示服务器提前关闭了连接。
 * 这时，FTPClient 方法将抛出 FTPConnectionClosedException 异常，当捕获到 FTPConnectionClosedException 时，应该使用 disconnect() 方法来正确清理 FTPClient 使用的系统资源。\n
 * \n
 * 所有与服务器通信且可能抛出 IOException 的方法，在遇到特定条件时还可以抛出 MalformedServerReplyException 。
 * 当服务器响应的格式或内容出现错误、无法解析，或者与协议规范存在显著偏差时，FTPClient 尝试通过宽松的解析方式处理，但仍无法得到有用的内容时，会抛出 MalformedServerReplyException 异常。
 */
public open class FTPClient <: FTP & Configurable {

    /**
     * 常量，表示 FTP 会话希望所有传输都发生在客户端（本地）和服务器之间，并且服务器应连接到客户端指定的数据端口以启动数据传输。\n
     * 为主动模式。
     */
    public static let ACTIVE_LOCAL_DATA_CONNECTION_MODE: Int64 = 0

    /**
     * 常量，表示 FTP 会话希望所有传输都发生在两个远程服务器之间，并且客户端连接的服务器应连接到另一个服务器指定的数据端口以启动数据传输。\n
     * 为主动模式。
     */
    public static let ACTIVE_REMOTE_DATA_CONNECTION_MODE: Int64 = 1

    /**
     * 常量，表示 FTP 会话期望所有传输发生在客户端（本地）和服务器之间，要求客户端连接到服务器指定的数据端口以启动传输。\n
     * 为被动模式。
     */
    public static let PASSIVE_LOCAL_DATA_CONNECTION_MODE: Int64 = 2

    /**
     * 常量，表示FTP会话希望所有传输都发生在两个远程服务器之间，要求另一个服务器与客户端所连的服务器上指定数据端口连接以启动数据传输。\n
     * 为被动模式。
     */
    public static let PASSIVE_REMOTE_DATA_CONNECTION_MODE: Int64 = 3

    /**正则表达式，用于匹配被动模式下服务器响应*/
    private static let PARMS_PAT = Regex("(\\d{1,3},\\d{1,3},\\d{1,3},\\d{1,3}),(\\d{1,3}),(\\d{1,3})")

    /**客户端使用的数据连接模式。默认为 {@link #ACTIVE_LOCAL_DATA_CONNECTION_MODE} 。*/
    private var dataConnectionMode: Int64 = ACTIVE_LOCAL_DATA_CONNECTION_MODE

    /**数据连接超时时间*/
    private var dataTimeout: ?Duration = None

    /**被动模式主机名*/
    private var passiveHost = ""

    /**被动模式端口号*/
    private var passivePort: UInt16 = 0

    /**主动模式最小端口号*/
    private var activeMinPort: UInt16 = 0

    /**主动模式最大端口号*/
    private var activeMaxPort: UInt16 = 0

    /**随机数生成器*/
    private let random: Random = Random()

    /**缓冲区大小，用于缓冲数据流*/
    private var bufferSize = 0 // buffersize for buffered data streams

    /**
     * 主动模式外部主机号
     * @see #setActiveExternalIPAddress()
     */
    private var activeExternalHost: ?String = None

    /**
     * 在EPRT/PORT命令中报告的外部主机地址
     * @see #getReportHostAddress()
     */
    private var reportActiveExternalHost: ?String = None

    /**
     * 被动模式下绑定的本地地址（如果需要）。
     * @see #setPassiveLocalIPAddress()
     */
    private var passiveLocalHost: ?String = None

    /**文件类型，默认为ASCII文件。*/
    private var fileType: Int64 = FTP.ASCII_FILE_TYPE

    /**文本格式，默认为非打印文本格式。*/
    private var fileFormat: Int64 = FTP.NON_PRINT_TEXT_FORMAT

    /**文件结构，默认为字节序列文件。*/
    private var fileStructure: Int64 = FTP.FILE_STRUCTURE

    /**文件传输模式，默认为字节流传输模式。*/
    private var fileTransferMode: Int64 = FTP.STREAM_TRANSFER_MODE

    /**如果为 true ，将启用远程验证。默认为 false 。*/
    private var remoteVerificationEnabled: Bool = false

    /**重启偏移量，默认为0。*/
    private var restartOffset: Int64 = 0

    /**FTP文件条目解析器工厂方法。*/
    private var parserFactory: FTPFileEntryParserFactory = DefaultFTPFileEntryParserFactory()

    /**发送数据套接字缓冲区大小。*/
    private var sendDataSocketBufferSize: Int64 = 0

    /**接收数据套接字缓冲区大小。*/
    private var receiveDataSocketBufferSize: Int64 = 0

    /**如果为 true ，将列出隐藏文件。默认为 false 。*/
    private var listHiddenFiles: Bool = false

    /**如果为 true ，将在 IPv4 连接中尝试使用 EPSV 命令。默认为 false 。*/
    private var useEPSVwithIPv4: Bool = false // whether to attempt EPSV with an IPv4 connection

    /**服务器所使用的系统类型。为一个缓存值，不应该直接引用，除非在 {@link #getSystemType()} 中分配。*/
    private var systemName: String = ""

    /**使用的条目解析器。为一个缓存值，不应该直接引用，除非在 {@link #listFiles()}中分配。*/
    private var entryParser: ?FTPFileEntryParser = None

    /**创建条目解析器使用的关键字或标识符。*/
    private var entryParserKey: String = ""

    /**客户端使用的 FTP 客户端配置。*/
    private var configuration: ?FTPClientConfig = None

    /** store/retrieve 方法使用的监听器，用于处理保持连接活动（keepalive）。*/
    private var copyStreamListener: ?CopyStreamListener = None

    /**在发送下一个控制保持活动消息之前需要等待的时间。*/
    private var controlKeepAliveTimeout: Duration = Duration.Zero;

    /**可以用于等待保持活动消息回复的时间。*/
    private var controlKeepAliveReplyTimeout: Duration = Duration.second * 1;

    /**用于调试 NOOP 命令确认情况的数组。*/
    private var cslDebug: Array<Int64> = []

    /**启用或禁用被动模式下替换内部IP地址的策略。*/
    private var passiveNatWorkaroundStrategy: ?HostnameResolver = None

    /**如果为 true ，将启动自动服务器编码检测功能（仅支持 UTF-8 ）。*/
    private var autodetectEncoding: Bool = false

    /**如果为true ，将从 PASV 响应中解析服务器的 IP 地址。*/
    private var ipAddressFromPasvResponse: Bool = false

    /**FEAT 响应的映射。如果为 None ，则尚未初始化。*/
    private var featuresMap: ?HashMap<String, Set<String>> = None

    /**
     * 解析 CWD 回复中的路径名。
     *
     * @param reply 服务器回复字符串
     *
     * @return 不带包围引号的路径名，或者在语法无效时（即缺少包围引号或嵌入引号未加倍）返回回复代码和空格后的所有字符串
     */
    static func parsePathname(reply: String): String {
        let param: String = reply[(REPLY_CODE_LEN + 1)..reply.size];
        if (param.startsWith("\"")) {
            let sb: StringBuilder = StringBuilder();
            var quoteSeen: Bool = false;
            // start after initial quote
            let param_temp = param[1..param.size];
            for (c in param_temp) {
                let ch = Rune(c);
                if (ch == r'"') {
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

    /**构造一个默认的 FTPClient 对象。*/
    public init() {
        // passiveNatWorkaroundStrategy=NatServerResolverImpl(this)
    }

    /**
     * 获取使用的条目解析器。仅供测试使用。
     *
     * @return 客户端使用的条目解析器
     */
    func getEntryParser(): ?FTPFileEntryParser {
        return entryParser
    }

    /**
     * 与 FTP 服务器创建控制连接。
     */
    protected open override func _connectAction_(): Unit {
        _connectAction_(None)
    }

    /**
     * 与 FTP 服务器创建控制连接。
     *
     * @param socketIsReader 重用的读取器（如果非空）
     */
    protected override func _connectAction_(socketIsReader: ?StringReader<StreamingSocket>): Unit {
        super._connectAction_(socketIsReader); // sets up _input_ and _output_
        initDefaults();
        // must be after super._connectAction_(), because otherwise we get an
        // Exception claiming we're not connected
        if (autodetectEncoding) {
            let oldReplyLines: ArrayList<String> = ArrayList(_replyLines);
            let oldReplyCode: Int64 = _replyCode;
            if (hasFeature("UTF8") || hasFeature("UTF-8")) // UTF8 appears to be the default
            {
                _controlInput_ = StringReader(_socket_.getOrThrow())
                _controlOutput_ = StringWriter(_socket_.getOrThrow())
            }
            // restore the original reply (server greeting)
            _replyLines.clear();
            _replyLines.appendAll(oldReplyLines);
            _replyCode = oldReplyCode
            _newReplyString = true
        }
    }

    /**
     * 与FTP服务器建立数据连接，如果成功则返回一个用于连接的 Socket 。\n
     * 如果在{@link #setRestartOffset()}中设置了重启偏移量，则在建立数据连接之前向服务器发送带有偏移量参数的 REST 命令。\n
     * 主动模式还会发出本地 PORT 命令。
     *
     * @param command 要发送的 FTP 命令的文本表示形式
     * @param arg FTP 命令的参数。如果此参数设置为 None ，则命令不带参数发送
     * @return 对应于建立的数据连接的Socket。如果在建立和初始化连接的过程中报告了FTP协议错误，则返回 None
     *
     * @throws FTPConnectionClosedException 如果FTP服务器由于客户端空闲或其他原因导致发送FTP回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生I/O错误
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
                    // case Some(socket: UnixSocket) =>
                    //     if (receiveDataSocketBufferSize > 0) {
                    //         socket.receiveBufferSize = receiveDataSocketBufferSize
                    //     }
                    //     if (sendDataSocketBufferSize > 0) {
                    //         socket.sendBufferSize = sendDataSocketBufferSize
                    //     }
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
                // case Some(socket: UnixSocket) =>
                //     if (receiveDataSocketBufferSize > 0) {
                //         socket.receiveBufferSize = receiveDataSocketBufferSize
                //     }
                //     if (sendDataSocketBufferSize > 0) {
                //         socket.sendBufferSize = sendDataSocketBufferSize
                //     }
                //     socket.connect(timeout: connectTimeout)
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

    /**
     * 解析 EPSV 回复信息。
     *
     * @param reply_src 需要解析的回复信息
     *
     * @throws  MalformedServerReplyException 解析回复信息时发生错误
     */
    protected func _parseExtendedPassiveModeReply(reply_src: String): Unit {
        var reply: String = reply_src[(reply_src.indexOf("(").getOrThrow() + 1)..reply_src.indexOf(")").getOrThrow()].
            trimAscii();

        let delim1 = Rune(reply[0])
        let delim2 = Rune(reply[1])
        let delim3 = Rune(reply[2])
        let delim4 = Rune(reply[(reply.size - 1)]) //reply.charAt(reply.length() - 1)  //reply.size-1=reply.length() - 1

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
     * 解析 PORT 回复信息。
     *
     * @param reply 需要解析的回复信息
     *
     * @throws MalformedServerReplyException 解析回复信息时发生错误
     */
    protected func _parsePassiveModeReply(reply: String) {
        let m = PARMS_PAT.matcher(reply)

        if (let Some(data) <- m.find()) {
            let h = data.matchStr(1)

            var pasvHost = if (h == "0.0.0.0") {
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

            if (isIpAddressFromPasvResponse()) {
                if (passiveNatWorkaroundStrategy.isSome()) {
                    let newPassiveHost = passiveNatWorkaroundStrategy.getOrThrow().resolve(pasvHost)
                    if (pasvHost != newPassiveHost) {
                        fireReplyReceived(
                            0,
                            "[Replacing PASV mode reply address " + this.passiveHost + " with " + newPassiveHost + "]\n"
                        )
                        pasvHost = newPassiveHost
                    }
                }
            } else {
                pasvHost = _socket_.getOrThrow().remoteAddress.hostAddress
            }

            this.passiveHost = pasvHost
            this.passivePort = pasvPort
        } else {
            throw MalformedServerReplyException("Could not parse passive host information.\nServer Reply: ${reply}")
        }
    }

    /**
     * 从远程服务器获取文件并将其写入本地输出流。
     *
     * @param command 要执行的获取文件的命令
     * @param remote  远程文件名
     * @param local   要将文件写入的本地输出流
     *
     * @return 如果操作成功，则返回 true
     *
     * @throws IOException 发生错误时抛出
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

        var csl: ?CSL = None
        if (controlKeepAliveTimeout > Duration.Zero) {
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
     * 从远程服务器获取文件流。
     *
     * @param command 要发送的命令
     * @param remote 远程文件名
     *
     * @return 返回一个元组，第一个元素为用于读取数据的输入流，第二个元素为一个函数，读取完成时调用该函数关闭流
     *
     * @throws IOException 发生错误时抛出
     */
    protected func _retrieveFileStream(command: String, remote: String): (?InputStream, () -> Unit) {
        if (let Some(socket: StreamingSocket) <- _openDataConnection_(command, remote)) {
            // We buffer ascii transfers because the buffering has to
            // be interposed between FromNetASCIIOutputSream and the underlying
            // socket input stream. We don't buffer binary transfers
            // because we don't want to impose a buffering policy on the
            // programmer if possible. Programmers can decide on their
            // own if they want to wrap the SocketInputStream we return
            // for file types other than ASCII.
            let stream: InputStream = if (fileType == ASCII_FILE_TYPE) {
                FromNetAsciiInputStream(getBufferedInputStream(socket))
            } else {
                socket
            }
            return (stream, socket.close)
        } else {
            return (None, {=>})
        }
    }

    /**
     * 将本地输入流的数据写入远程文件。
     *
     * @param command 要发送的命令
     * @param remote 远程文件名
     * @param local 要从中读取数据以写入/追加到远程文件的本地输入流
     *
     * @return 如果操作成功，返回true
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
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
        if (controlKeepAliveTimeout > Duration.Zero) {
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
     * 存储文件流。
     *
     * @param command 要发送的命令
     * @param remote 远程文件名
     *
     * @return 返回一个元组，第一个元素为用于写入数据的输出流，第二个元素为一个函数，写入完成时调用该函数关闭流
     *
     * @throws IOException 发生错误时抛出
     */
    protected func _storeFileStream(command: String, remote: ?String): (?OutputStream, () -> Unit) {
        if (let Some(socket: StreamingSocket) <- _openDataConnection_(command, remote)) {
            // We buffer ascii transfers because the buffering has to
            // be interposed between ToNetASCIIOutputSream and the underlying
            // socket output stream. We don't buffer binary transfers
            // because we don't want to impose a buffering policy on the
            // programmer if possible. Programmers can decide on their
            // own if they want to wrap the SocketOutputStream we return
            // for file types other than ASCII.
            let stream: OutputStream = if (fileType == ASCII_FILE_TYPE) {
                ToNetAsciiOutputStream(getBufferedOutputStream(socket))
            } else {
                socket
            }
            let done = {
                =>
                stream.flush()
                socket.close()
            }
            return (stream, done)
        } else {
            return (None, {=>})
        }
    }

    /**
     * 中止正在进行的传输。
     *
     * @return 如果操作成功则返回 true ，否则返回 false
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func abort(): Bool {
        return FTPReply.isPositiveCompletion(abor());
    }

    /**
     * 在服务器上为下一个文件传输预留一定数量的字节数。
     *
     * @param bytes 服务器应该分配的字节数(Int64)。
     *
     * @return 如果操作成功则返回 true ，否则返回 false
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func allocate(bytes: Int64): Bool {
        return FTPReply.isPositiveCompletion(allo(bytes));
    }

    /**
     * 在服务器上为下一个文件传输预留空间。
     *
     * @param bytes 服务器应该分配的字节数(Int64)。
     * @param recordSize 文件记录的大小。
     *
     * @return 如果成功完成命令则返回true，否则返回false
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func allocate(bytes: Int64, recordSize: Int64): Bool {
        return FTPReply.isPositiveCompletion(allo(bytes, recordSize));
    }

    /**
     * 从给定的 InputStream 中获取输入，追加到给定名称的服务器文件上。\n
     * 此方法不关闭给定的 InputStream 。如果当前文件类型是 ASCII ，文件中的行分隔符将透明地转换为 NETASCII 格式。
     *
     * @param remote 远程文件的名称
     * @param local  从中读取要附加到远程文件的数据的本地 InputStream
     *
     * @return 如果操作成功，则返回 true ，否则返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func appendFile(remote: String, local: InputStream): Bool {
        return storeFile(FTPCmd.APPE, remote, local);
    }

    /**
     * 返回一个 OutputStream，用于向服务器上指定的文件写入数据。
     * 如果文件类型为ASCII，则返回的 OutputStream 会将文件中的行分隔符转换为 NETASCII 格式。
     * 在执行任何后续命令之前，请调用 {@link #completePendingCommand() completePendingCommand} 方法，并检查其返回值以确认文件传输是否已完成。\n
     * 写入完成后，请务必关闭 OutputStream。关闭时，OutputStream 将负责关闭父数据连接套接字。
     *
     *
     * @param remote 远程文件的名称
     *
     * @return 返回一个元组。第一个元素为用于写入数据的输出流，通过它可以将数据写入服务器上使用给定名称的文件；
     *         如果无法打开数据连接（例如文件不存在），则返回 None（在这种情况下，您可以检查回复代码以确定失败的确切原因）。
     *         第二个元素为一个函数，写入完成时调用该函数关闭流。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func appendFileStream(remote: String) {
        return storeFileStream(FTPCmd.APPE, remote);
    }

    /**
     * 切换到当前工作目录的父目录。
     *
     * @return 如果操作成功，返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func changeToParentDirectory(): Bool {
        return FTPReply.isPositiveCompletion(cdup());
    }

    /**
     * 更改 FTP 会话的当前工作目录。
     *
     * @param pathname 新的工作目录
     *
     * @return 如果操作成功，返回 true ；否则，返回false。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接。
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func changeWorkingDirectory(pathname: String): Bool {
        return FTPReply.isPositiveCompletion(cwd(pathname));
    }

    /**
     * 在 FTPClient 中，一个事务可能包含多个 FTP 命令。
     * 调用对应方法实现时可能只完成了一部分命令，之后需要接收某些中间响应后，由程序员继续执行额外的操作步骤。\n
     * 完成这些额外的操作后，您需要调用此方法来接收服务器的最终响应，并验证整个事务是否成功完成。
     *
     * @return 如果操作成功，返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func completePendingCommand(): Bool {
        return FTPReply.isPositiveCompletion(getReply());
    }

    /**
     * 对客户端配置进行设置。提供的配置将传递给用于构造解析器的工厂方法。
     *
     * @param config {@link FTPClientConfig FTPClientConfig} 对象，用于向解析器提供非标准配置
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
     * 删除 FTP 服务器上的文件。
     *
     * @param pathname 要删除的文件的路径名
     *
     * @return 如果操作成功，返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func deleteFile(pathname: String): Bool {
        return FTPReply.isPositiveCompletion(dele(pathname))
    }

    /**
     * 关闭与 FTP 服务器的连接并将连接参数恢复为默认值。
     *
     * @throws IOException 如果在断开连接时发生错误
     */
    public open override func disconnect(): Unit {
        super.disconnect()
        initDefaults()
    }

    /**
     * 向服务器发送命令并等待回复。
     * 应只与在命令通道上会立即返回响应消息的命令一起使用，不要用于 LIST 、 NLST 、 MLSD 等命令。
     *
     * @param command 要发送的命令
     * @param params  参数字符串，可以为 None
     *
     * @return 如果操作成功，返回 true ；如果未完成，则返回false，此时可以调用{@link #getReplyCode()}或{@link #getReplyString()}获取原因。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func doCommand(command: String, params: String): Bool {
        return FTPReply.isPositiveCompletion(sendCommand(command, params));
    }

    /**
     * 向服务器发送命令并等待回复，将回复作为字符串数组返回。
     * 应只与在命令通道上会立即返回响应消息的命令一起使用，不要用于 LIST 、 NLST 、 MLSD 等命令。
     *
     * @param command 要调用的命令
     * @param params  参数字符串，可以为 None
     *
     * @return 回复的字符串数组。如果命令失败，则返回 None ，在这种情况下，调用{@link #getReplyCode()}或{@link #getReplyString()}以获取原因。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func doCommandAsStrings(command: String, params: String): ?Array<String> {
        let success = FTPReply.isPositiveCompletion(sendCommand(command, params));
        if (success) {
            return getReplyStrings()
        }
        return None
    }

    /**
     * 将当前数据连接模式设置为 {@link #ACTIVE_LOCAL_DATA_CONNECTION_MODE ACTIVE_LOCAL_DATA_CONNECTION_MODE} 模式。\n
     * 此方法不与 FTP 服务器进行通信，但会导致所有未来的数据传输都需要 FTP 服务器连接到客户端的数据端口，并在每次数据传输前客户端会发出 PORT 命令。
     */
    public func enterLocalActiveMode(): Unit {
        dataConnectionMode = ACTIVE_LOCAL_DATA_CONNECTION_MODE
        passiveHost = ""
        passivePort = 0
    }

    /**
     * 将当前数据连接模式设置为 {@link #PASSIVE_LOCAL_DATA_CONNECTION_MODE PASSIVE_LOCAL_DATA_CONNECTION_MODE} 模式。\n
     *
     * 此方法仅适用于在客户端和服务器之间进行数据传输的情况，会在打开每个数据连接之前向服务器发出 PASV （或 EPSV ）命令，告诉服务器打开一个数据端口用于和客户端连接以进行数据传输。\n
     * FTPClient 之后将保持在 PASSIVE_LOCAL_DATA_CONNECTION_MODE 的状态，直到通过调用其他方法（如{@link #enterLocalActiveMode enterLocalActiveMode()}）更改模式。
     *
     * @notic 当前调用任何连接方法都会将模式重置为 ACTIVE_LOCAL_DATA_CONNECTION_MODE
     */
    public func enterLocalPassiveMode(): Unit {
        dataConnectionMode = PASSIVE_LOCAL_DATA_CONNECTION_MODE
        // These will be set when just before a data connection is opened
        // in _openDataConnection_()
        passiveHost = ""
        passivePort = 0
    }

    /**
     * 将当前数据连接模式设置为 {@link #ACTIVE_REMOTE_DATA_CONNECTION ACTIVE_REMOTE_DATA_CONNECTION} 模式。\n
     * 此方法适用于服务器之间的数据传输，它向服务器发出 PORT 命令，指示它应该连接到哪个服务器和端口以进行数据传输。在每次服务器到服务器的传输尝试之前，都必须调用此方法。 FTPClient 不会自动继续发出 PORT 命令。\n
     * 如果您希望返回到正常的数据连接模式，必须调用 {@link #enterLocalActiveMode() enterLocalActiveMode()} 方法。
     *
     * @param address 接受数据传输的被动模式服务器套接字地址
     *
     * @return 如果操作成功，返回 true ；否则，返回 false
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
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
     * 将当前数据连接模式设置为 {@link #PASSIVE_REMOTE_DATA_CONNECTION_MODE PASSIVE_REMOTE_DATA_CONNECTION_MODE} 模式。
     * 此方法适用于服务器之间的数据传输，它会向服务器发出 PASV 命令，告诉它打开一个数据端口，主动服务器将连接到该端口以进行数据传输。在每次服务器到服务器的传输尝试之前，都必须调用此方法。 FTPClient 不会自动继续发出 PASV 命令。
     * 如果您希望返回到正常的数据连接模式，必须调用 {@link #enterLocalActiveMode() enterLocalActiveMode()}方法。
     *
     * @return 如果操作成功，返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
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
     * 查询服务器支持的功能。
     * 服务器可能会回复一个服务器支持的扩展列表。
     * 例如，典型的客户端-服务器交互可能如下（来自RFC 2389）：\n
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
     * 了解更多信息可以参阅(http://www.faqs.org/rfcs/rfc2389.html)
     *
     * @return 如果操作成功，返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func features(): Bool {
        return FTPReply.isPositiveCompletion(feat());
    }

    /**
     * 查询服务器支持的功能，并返回其值（如果有）。缓存解析后的响应结果以避免重复发送命令。
     *
     * @param feature 要检查的功能
     *
     * @return 如果功能存在，则返回功能对应一条字符串；如果功能存在但没有值，则返回空字符串。如果找不到功能或命令失败，则返回 None ，此时可以检查 {@link #getReplyCode()} 或 {@link #getReplyString()} 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接。
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func featureValue(feature: String): ?String {
        let values = featureValues(feature)

        if (let Some(v) <- values) {
            return v[0]
        }
        return None
    }
    /**
     * 查询服务器支持的功能，并返回其值（如果有）。缓存解析后的响应结果以避免重复发送命令。
     *
     * @param feature 要检查的功能
     *
     * @return 如果功能存在，则返回功能对应的字符串数组；如果没有，则为空数组。如果找不到功能或命令失败，则返回 None 。此时可以检查 {@link #getReplyCode()} 或 {@link #getReplyString()} 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接。
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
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
     * 获取主动模式下的客户端端口。
     *
     * @return 主动模式下的客户端端口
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

    /**
     * 获取给定输入流对应的 BufferedInputStream 实例。
     *
     * @param inputStream 原始输入流
     *
     * @return 对应 BufferedInputStream 实例
     */
    private func getBufferedInputStream<T>(inputStream: T): BufferedInputStream<T> where T <: InputStream {
        if (bufferSize > 0) {
            return BufferedInputStream(inputStream, bufferSize)
        }
        return BufferedInputStream(inputStream)
    }

    /**
     * 获取给定输出流对应的 BufferedOutputStream 实例。
     *
     * @param outputStream 原始输出流
     *
     * @return 对应 BufferedOutputStream 实例
     */
    private func getBufferedOutputStream<T>(outputStream: T): BufferedOutputStream<T> where T <: OutputStream {
        if (bufferSize > 0) {
            return BufferedOutputStream(outputStream, bufferSize)
        }
        return BufferedOutputStream(outputStream)
    }

    /**
     * 获取用于缓冲数据流的内部缓冲区大小。
     *
     * @return 缓冲区大小
     */
    public func getBufferSize(): Int64 {
        return bufferSize
    }

    /**
     * 获取等待时间，用于等待保持活动消息的回复。
     *
     * @return 等待时间
     */
    public func getControlKeepAliveReplyTimeoutDuration(): Duration {
        return controlKeepAliveReplyTimeout
    }

    /**
     * 获取等待时间，为发送下一个控制保持活动消息之前的等待的时间。
     *
     * @return 等待时间
     */
    public func getControlKeepAliveTimeoutDuration(): Duration {
        return controlKeepAliveTimeout
    }

    /**
     * 获取当前活跃的监听器。
     *
     * @return 监听器
     *
     * @throws NoneValueException 不存在活跃状态下的监听器
     */
    public func getCopyStreamListener(): CopyStreamListener {
        return copyStreamListener.getOrThrow()
    }

    /**
     * 返回当前的数据传输模式（_DATA_CONNECTION_MODE常量之一）。
     *
     * @return 当前的数据传输模式（_DATA_CONNECTION_MODE常量之一）
     */
    public func getDataConnectionMode() {
        return dataConnectionMode
    }

    /**
     * 获取数据连接上的超时时间。
     *
     * @notice 在建立活跃的本地数据连接时调用{@link #accept()} 时，也可以设置超时时间。
     *
     * @return 打开数据连接套接字时使用的默认超时时间
     */
    public func getDataTimeout() {
        return dataTimeout;
    }

    /**
     * 获取主动模式下的使用主机地址。
     * @return 外部主机号。如果没有设置，则使用本地地址。
     * @see #setActiveExternalIPAddress()
     */
    func getHostAddress() {
        if (activeExternalHost.isSome()) {
            return activeExternalHost.getOrThrow()
        }
        // default local address
        return super.localAddress.hostAddress
    }

    /**
     * 根据条件生成一个用于列表操作的参数字符串。
     *
     * @param pathname 初始路径名
     *
     * @return 如果需要列出隐藏文件，返回在给定路径字符串中添加 "-a" 调整后的字符串；否则，直接返回原路经。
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
     * 当前客户端是否列出隐藏文件。
     *
     * @return 如果需要列出隐藏文件，返回 true ;否则，返回 false 。
     *
     * @see #setListHiddenFiles(boolean)
     */
    public func getListHiddenFiles(): Bool {
        return this.listHiddenFiles
    }

    /**
     * 发出 FTP MDTM 命令（并非所有服务器都支持）以检索文件的最后修改时间。\n
     * 修改字符串应为 ISO 3077 形式 "yyyyMMDDhhmmss(.xxx)?"。表示的时间戳也应为 GMT，但并非所有 FTP 服务器都会遵循此规则。
     *
     * @param pathname 要查询的文件路径
     *
     * @return 表示文件最后修改时间的字符串，格式为 yyyyMMDDhhmmss
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func getModificationTime(pathname: String): ?String {
        if (FTPReply.isPositiveCompletion(mdtm(pathname))) {
            // skip the return code (e.g. 213) and the space
            return getReplyString(0).getOrThrow()[4..]
        }
        return None
    }

    /**
     * 获取服务器在被动模式下返回的主机名或IP地址（以字符串形式）。如果不处于被动模式，则返回空字符串。\n
     * 只有在成功调用 {@link #enterLocalPassiveMode enterLocalPassiveMode()} 并建立数据连接后，此方法才会返回有效值。
     * FTPClient在调用 enterLocalPassiveMode() 方法时，并不会立即发送 PASV 命令以与服务器建立连接。
     *
     * @return 如果处于被动模式，则返回被动主机名，否则为空字符串。
     */
    public func getPassiveHost() {
        return passiveHost;
    }

    /**
     * 获取被动模式下的本地IP地址。当有多个网卡时比较实用。
     *
     * @return 被动模式下的本地IP地址
     */
    public func getPassiveLocalIPAddress() {
        return this.passiveLocalHost;
    }

    /**
     * 获取被动模式下的本地数据端口。
     * 只有在成功调用 {@link #enterLocalPassiveMode enterLocalPassiveMode()} 并建立数据连接后，此方法才会返回有效值。
     * FTPClient在调用 enterLocalPassiveMode() 方法时，并不会立即发送 PASV 命令以与服务器建立连接。
     *
     * @return 被动服务器的数据端口。如果不处于被动模式，则为0。
     */
    public func getPassivePort() {
        return passivePort;
    }

    /**
     * 获取用于接受信息的数据套接字的缓冲区大小。
     *
     * @return 当前缓冲区大小
     */
    public func getReceiveDataSocketBufferSize() {
        return receiveDataSocketBufferSize;
    }

    /**
     * 获取主动模式下使用EPRT/PORT命令时报告的主机地址。\n
     * 允许覆盖 {@link #getHostAddress()} 。适用于那些位于防火墙 NAT 后的 FTP 客户端，这些客户端可能需要指定一个外部地址来确保数据传输正常。
     *
     * @return 如果 reportActiveExternalHost 非空，则返回 reportActiveExternalHost ，否则为 getHostAddress() 方法的值;
     */
    func getReportHostAddress() {
        if (reportActiveExternalHost.isSome()) {
            return reportActiveExternalHost.getOrThrow()
        }
        return getHostAddress();
    }

    /**
     * 获取重启偏移量。
     *
     * @return 下一个文件传输的位置相对于远程文件的偏移量
     */
    public func getRestartOffset() {
        return restartOffset;
    }

    /**
     * 获取用于发送数据的数据套接字的缓冲区大小。
     *
     * @return 当前缓冲区大小
     */
    public func getSendDataSocketBufferSize() {
        return sendDataSocketBufferSize;
    }

    /**
     * 向服务器发送FTP SIZE命令以获取给定路径名的文件大小。此方法将返回服务器给出的文件大小信息。
     *
     * @param pathname 文件名
     *
     * @return 服务器返回的大小信息，如果出错，则返回 None
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func getSize(pathname: String): ?String {
        if (FTPReply.isPositiveCompletion(size(pathname))) {
            return getReplyString(0).getOrThrow()[4..] // skip the return code (e.g. 213) and the space
        }
        return None
    }

    /**
     * 向服务器发送FTP STAT命令。此方法将返回服务器给出的状态信息。
     *
     * @return 服务器返回的状态信息
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func getStatus(): ?String {
        if (FTPReply.isPositiveCompletion(stat())) {
            return getReplyString();
        }
        return None
    }

    /**
     * 向服务器发送包含给定路径名的文件或目录的FTP STAT命令。此方法将返回服务器给出的文件或目录状态信息。
     *
     * @param pathname 文件名
     *
     * @return 服务器返回的状态信息
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func getStatus(pathname: String): ?String {
        if (FTPReply.isPositiveCompletion(stat(pathname))) {
            return getReplyString();
        }
        return None
    }

    /**
     * 从服务器获取系统类型并返回对应字符串。\n
     * 只有在第一次调用此方法时才会向 FTP 服务器发出 SYST 命令，之后 FTPClient 将记住返回的系统类型，并在断开连接之前返回缓存的值。
     *
     * @return 从服务器获取的系统类型。永不为空。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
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
     * 查询服务器是否支持某个特性。解析后的响应会缓存起来，避免重复发送命令。
     *
     * @param feature 特性的名称，在方法中字母会全被转换为大写。
     *
     * @return 如果特性存在，则返回 true ；如果特性不存在或 {@link #feat()} 命令失败，则返回 false 。如果需要区分返回 false 的两种情况，请检查 {@link #getReplyCode()} 或 {@link #getReplyString()} 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func hasFeature(feature: String): Bool {
        if (!initFeatureMap()) {
            return false
        }
        return featuresMap.getOrThrow().contains(feature.toAsciiUpper())
    }

    /**
     * 查询服务器是否支持具有特定值的特性。解析后的响应会缓存起来，避免重复发送命令。
     *
     * @param feature 特性的名称，在方法中字母会全被转换为大写
     * @param value   要查找的值
     *
     * @return 如果特性存在，则返回 true ；如果特性不存在或 {@link #feat()} 命令失败，则返回 false 。如果需要区分返回 false 的两种情况，请检查 {@link #getReplyCode()} 或 {@link #getReplyString()} 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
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

    /**
     * 初始化操作。
     */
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
     * 创建关于特征的MAP集合。
     *
     * @return 如果创建失败，返回 false 。否则，返回 true 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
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
     * 使用默认的自动检测机制，初始化一个包含服务器上当前工作目录的原始文件信息的 {@link FTPListParseEngine} 对象。\n
     * 文件信息是通过 LIST 命令获得的。然后，能够从创建的 {@link FTPListParseEngine} 对象中获取 FTPFile 对象序列。
     * 此方法与使用 {@link #listFiles()} 方法的不同之处在于 FTPFile 对象直到需要时才会被创建。
     *
     * @return 一个FTPListParseEngine对象，其中包含原始信息，并能够提供解析后的FTPFile对象。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     * @throws org.apache.commons.net.ftp.ParserInitializationException 自动检测机制无法解析连接的系统类型
     *
     * @see FTPListParseEngine
     */
    public func initiateListParsing(): FTPListParseEngine {
        return initiateListParsing(None)
    }

    /**
     * 使用默认的自动检测机制，初始化一个包含服务器上当前工作目录的原始文件信息的FTPListParseEngine对象。\n
     * 文件信息是通过 LIST 命令获得的。然后，能够从创建的 {@link FTPListParseEngine} 对象中获取 FTPFile 对象序列。
     * 此方法与使用 {@link #listFiles()} 方法的不同之处在于 FTPFile 对象直到需要时才会被创建。
     * 应该避免使用通配符表达式（glob expressions），不同的 FTP 服务器对于通配符表达式的返回格式可能有所不同，可能会导致此方法失败。
     *
     * @param parser 创建 FTPListParseEngine 对象时使用的 FTPFileEntryParser ，用于解析每个服务器文件列表
     * @param pathname 起始目录
     *
     * @return 一个FTPListParseEngine对象，其中包含原始信息，并能够提供解析后的 FTPFile 对象
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     * @throws org.apache.commons.net.ftp.ParserInitializationException 自动检测机制无法解析连接的系统类型
     *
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
     * 使用默认的自动检测机制，初始化一个包含服务器上当前工作目录的原始文件信息的FTPListParseEngine对象。\n
     * 文件信息是通过 LIST 命令获得的。然后，能够从创建的 {@link FTPListParseEngine} 对象中获取 FTPFile 对象序列。
     * 此方法与使用 {@link #listFiles()} 方法的不同之处在于 FTPFile 对象直到需要时才会被创建。
     * 应该避免使用通配符表达式（glob expressions），不同的 FTP 服务器对于通配符表达式的返回格式可能有所不同，可能会导致此方法失败。
     *
     * @param pathname 起始目录
     *
     * @return 一个FTPListParseEngine对象，其中包含原始信息，并能够提供解析后的 FTPFile 对象
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     * @throws org.apache.commons.net.ftp.ParserInitializationException 自动检测机制无法解析连接的系统类型
     *
     * @see FTPListParseEngine
     */
    public func initiateListParsing(pathname: ?String): FTPListParseEngine {
        return initiateListParsing(None, pathname)
    }

    /**
     * 使用默认的自动检测机制，初始化一个包含服务器上当前工作目录的原始文件信息的FTPListParseEngine对象。\n
     * 文件信息是通过 LIST 命令获得的。然后，能够从创建的 {@link FTPListParseEngine} 对象中获取 FTPFile 对象序列。
     * 此方法与使用 {@link #listFiles()} 方法的不同之处在于 FTPFile 对象直到需要时才会被创建。
     * 应该避免使用通配符表达式（glob expressions），不同的 FTP 服务器对于通配符表达式的返回格式可能有所不同，可能会导致此方法失败。
     *
     * @param parserKey 字符串或完全限定类名（可为 None ），用于表示创建 FTPListParseEngine 对象时使用的 FTPFileEntryParser 。在为None的情况下，代码首先检查服务器配置中属性 {@link #serverSystemKey} ，如果未定义，则使用 SYST 命令提供值。
     * @param pathname 起始目录
     *
     * @return 一个FTPListParseEngine对象，其中包含原始信息，并能够提供解析后的 FTPFile 对象
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     * @throws org.apache.commons.net.ftp.ParserInitializationException 自动检测机制无法解析连接的系统类型
     *
     * @see FTPListParseEngine
     */
    public func initiateListParsing(parserKey: ?String, pathname: ?String): FTPListParseEngine {
        createParser(parserKey) // create and cache parser
        return initiateListParsing(entryParser.getOrThrow(), pathname)
    }

    /**
     * 初始化当前工作目录中对 MLSD 列表的解析。
     *
     * @return 返回 FTPListParseEngine 对象，用于处理从服务器解析文件条目列表的整个过程。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func initiateMListParsing(): FTPListParseEngine {
        return initiateMListParsing(None)
    }

    /**
     * 初始化当前工作目录中对 MLSD 列表的解析。
     *
     * @param pathname MLSD 命令相关的目录
     *
     * @return 返回 FTPListParseEngine 对象，用于处理从服务器解析文件条目列表的整个过程。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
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
     * 从服务器响应中解析的 IP 地址是否被使用。
     *
     * @return 如果从 PASV 响应中解析服务器的 IP 地址，返回 true ；否则，返回 false 。
     *
     * @see #ipAddressFromPasvResponse
     * @see #setIpAddressFromPasvResponse()
     */
    public func isIpAddressFromPasvResponse(): Bool {
        return ipAddressFromPasvResponse
    }

    /**
     * 是否对参与数据连接的远程主机进行验证。
     *
     * @return 如果启用远程验证，返回 true ；否则，返回 false 。
     */
    public func isRemoteVerificationEnabled(): Bool {
        return remoteVerificationEnabled
    }

    /**
     * 是否在 IPv4 连接中尝试使用 EPSV 命令。默认值（如果未设置）为 false 。
     *
     * @return 如果在 IPv4 连接中使用 EPSV 命令，返回 true 。否则，返回 false 。
     */
    public func isUseEPSVwithIPv4(): Bool {
        return useEPSVwithIPv4
    }
    /**
     * 使用默认的系统自动检测机制，获取当前工作目录中包含的目录列表。\n
     * 通过 LIST 命令获取信息。返回的数组内容由使用的 FTPFileEntryParser 确定。
     *
     * @return 当前目录中包含的目录列表，格式由自动检测机制确定。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     * @throws org.apache.commons.net.ftp.ParserInitializationException 自动检测机制无法解析我们连接的系统类型
     *
     * @see FTPFileEntryParserFactory
     * @see FTPFileEntryParser
     *
     * @notic 本方法使用 LIST 命令通常不会返回非常精确的时间戳。对于最近的文件，响应通常只包含小时和分钟（不包括秒）。对于较旧的文件，输出可能只包含日期。如果服务器支持， MLSD 命令返回带有秒精度的时间戳，并且可能包括毫秒。请参阅 {@link #mlistDir()}
     */
    public func listDirectories(): Array<FTPFile> {
        return listDirectories(None)
    }

    /**
     * 使用默认的系统自动检测机制，获取指定目录中包含的目录列表。\n
     * 通过 LIST 命令获取信息。返回的数组内容由使用的 FTPFileEntryParser 确定。
     *
     * @param parent 起始目录
     *
     * @return 指定目录中包含的目录列表，格式由自动检测机制确定。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     * @throws org.apache.commons.net.ftp.ParserInitializationException 自动检测机制无法解析我们连接的系统类型
     *
     * @see FTPFileEntryParserFactory
     * @see FTPFileEntryParser
     *
     * @notic 本方法使用 LIST 命令通常不会返回非常精确的时间戳。对于最近的文件，响应通常只包含小时和分钟（不包括秒）。对于较旧的文件，输出可能只包含日期。如果服务器支持， MLSD 命令返回带有秒精度的时间戳，并且可能包括毫秒。请参阅 {@link #mlistDir()}
     */
    public func listDirectories(parent: ?String): Array<FTPFile> {
        return listFiles(parent, FTPFileFilters.DIRECTORIES) |> map<?FTPFile, FTPFile> {f => f.getOrThrow()} |>
            collectArray
    }

    /**
     * 使用默认的系统自动检测机制，获取当前工作目录中文件信息列表。\n
     * 通过 LIST 命令获取信息。返回的数组内容由使用的 FTPFileEntryParser 确定。
     *
     * @return 当前目录中包含的文件信息列表，格式由自动检测机制确定。（如果任何单独的文件列表解析失败，此数组可能包含空成员。调用者应在引用之前检查每个条目是否为空。）
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     * @throws org.apache.commons.net.ftp.ParserInitializationException 自动检测机制无法解析我们连接的系统类型
     *
     * @see FTPFileEntryParserFactory
     * @see FTPFileEntryParser
     *
     * @notic 本方法使用 LIST 命令通常不会返回非常精确的时间戳。对于最近的文件，响应通常只包含小时和分钟（不包括秒）。对于较旧的文件，输出可能只包含日期。如果服务器支持， MLSD 命令返回带有秒精度的时间戳，并且可能包括毫秒。请参阅 {@link #mlistDir()}
     */
    public func listFiles(): Array<FTPFile> {
        return listFiles(None)
    }

    /**
     * 使用默认的系统自动检测机制，获取当前工作目录或单个文件的文件信息列表。
     * 通过 LIST 命令获取信息。返回的数组内容由使用的 FTPFileEntryParser 确定。
     *
     * @param pathname 要列出的文件或目录。\n由于服务器可能不支持扩展通配符表达式，因此不建议在此处使用它们，这可能导致方法失败。另外，一些服务器将以'-'开头的路径视为选项。为避免这种解释，请使用绝对路径名或在路径名前加上'./'（类Unix风格的服务器）。 一些服务器可能支持"--"表示选项结束，在这种情况下，“-- -xyz”应该有效。
     *
     * @return 根据自动检测机制确定的给定路径中包含的文件信息列表
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     * @throws org.apache.commons.net.ftp.ParserInitializationException 自动检测机制无法解析我们连接的系统类型
     *
     * @see FTPFileEntryParserFactory
     * @see FTPFileEntryParser
     *
     * @notic 本方法使用 LIST 命令通常不会返回非常精确的时间戳。对于最近的文件，响应通常只包含小时和分钟（不包括秒）。对于较旧的文件，输出可能只包含日期。如果服务器支持， MLSD 命令返回带有秒精度的时间戳，并且可能包括毫秒。请参阅 {@link #mlistDir()}
     */
    public func listFiles(pathname: ?String): Array<FTPFile> {
        return initiateListParsing(None, pathname).getFiles()
    }

    /**
     * 提供了一个过滤器的 {@link #listFiles()} 版本。
     *
     * @param pathname 初始路径，可以为 None
     * @param filter   过滤器，不能为 None
     *
     * @return FTPFile条目数组
     * @see listFiles()
     */
    public func listFiles(pathname: ?String, filter: (?FTPFile) -> Bool): Array<?FTPFile> {
        return initiateListParsing(None, pathname).getFiles(filter)
    }

    /**
     * 从服务器获取给定命令的帮助信息并返回完整字符串。
     *
     * @param command 询问的命令
     *
     * @return 从服务器获取的给定命令的帮助字符串。如果无法获取信息，则返回 None 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func listHelp(command: String): ?String {
        return if (FTPReply.isPositiveCompletion(help(command))) {
            getReplyString()
        } else {
            None
        }
    }

    /**
     * 通过 NLST 命令获取当前工作目录中的文件名列表。如果目录不为空，则返回目录中的文件名数组。若目录为空，仅当 FTP 服务器返回正面完成代码时才返回零长度数组，否则返回 None（ 如：FTP 服务器返回 550 错误时表示未找到文件）。
     *
     * @return 当前工作目录中包含的文件名列表。如果无法获取列表，则返回 None 。如果目录中没有文件，则返回零长度数组。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接。
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func listNames(): ?Array<String> {
        return listNames(None)
    }

    /**
     * 通过 NLST 命令获取当前工作目录中的文件名列表。如果目录不为空，则返回目录中的文件名数组。若目录为空，仅当 FTP 服务器返回正面完成代码时才返回零长度数组，否则返回 None（ 如：FTP 服务器返回 550 错误时表示未找到文件）。
     *
     * @param pathname 要被列出的文件或目录。
     *
     * @return 当前工作目录中包含的文件名列表。如果无法获取列表，则返回 None 。如果目录中没有文件，则返回零长度数组。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接。
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     *
     * @notic 如果您的文件或目录名以减号 '-' 开头，服务器可能会将其误解为命令行选项的一部分，而不是路径名的一部分。此时，请尝试使用绝对路径，或在路径前加上./（ Unix 风格的服务器）。某些服务器可能支持 "--" 作为选项结束，在这种情况下可以使用 "-- -xyz" ，会被解释为结束选项并接受 "-xyz" 作为路径或参数的一部分。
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
     * 使用提供的用户名和密码登录FTP服务器。
     *
     * @param user 要登录的用户名
     * @param password 要使用的密码
     *
     * @return 如果操作成功，返回 true；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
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
     * 使用提供的用户名、密码和帐户登录 FTP 服务器。如果服务器不需要帐户信息，则只使用用户名和密码，不使用帐户信息。
     *
     * @param user 要登录的用户名
     * @param password 要使用的密码
     * @param account 要使用的帐户
     *
     * @return 如果操作成功，则返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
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
     * 向服务器发送 QUIT 命令，实现登出 FTP 服务器。
     *
     * @return 如果操作成功，返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func logout(): Bool {
        return FTPReply.isPositiveCompletion(quit())
    }

    /**
     * 在当前目录（如果给定的是相对路径名）或指定位置（如果给定的是绝对路径名）上创建一个新的子目录。
     *
     * @param pathname 要创建的目录的路径名
     *
     * @return 如果操作成功，返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func makeDirectory(pathname: String): Bool {
        return FTPReply.isPositiveCompletion(mkd(pathname))
    }

    /**
     * 使用 FTP MDTM 命令（并非所有服务器都支持）获取文件的最后修改时间。
     *
     * @param pathname 要查询的文件路径
     *
     * @return 表示最后文件修改时间的 DateTime 对象，可能为 None 。如果发生解析错误，返回对象为 None 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func mdtmDateTime(pathname: String): ?DateTime {
        let modificationTime: ?String = getModificationTime(pathname)
        if (modificationTime.isSome()) {
            return MLSxEntryParser.parseGMTDateTime(modificationTime.getOrThrow())
        }
        return None
    }

    /**
     * 使用 FTP MDTM 命令（并非所有服务器都支持）获取文件的最后修改时间。
     *
     * @param pathname 要查询的文件路径。
     *
     * @return 表示最后文件修改时间的 FTPFile 对象，可能为 None 。如果发生解析错误， FTPFile 的时间戳将为 None 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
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

    /*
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
     * 将本类使用的监听器与 store/retrieve 方法使用的监听器合并，其中一个或全部都可以为 None 。
     *
     * @param local 本类使用的监听器，可以为 None
     *
     * @return 合并后的监听器，合并前的监听器之一或 None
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
     * 发出 MLSD 命令，生成当前目录的目录列表。
     *
     * @return 文件条目数组
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func mlistDir(): Array<FTPFile> {
        return mlistDir(None)
    }

    /**
     * 发出 MLSD 命令，生成指定目录的目录列表。
     *
     * @param pathname 目录名称，可以为 None
     *
     * @return 文件条目数组
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func mlistDir(pathname: ?String): Array<FTPFile> {
        return initiateMListParsing(pathname).getFiles()
    }

    /**
     * 发出 MLSD 命令，生成指定目录的目录列表，并使用过滤器过滤。
     *
     * @param pathname 目录名称，可以为 None
     * @param filter   使用的过滤器
     *
     * @return 文件条目数组
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func mlistDir(pathname: ?String, filter: (?FTPFile) -> Bool): Array<FTPFile> {
        return initiateMListParsing(pathname).getFiles(filter) |> map {f: ?FTPFile => f.getOrThrow()} |> collectArray
    }

    /**
     * 发出MLST命令，获取文件详细信息。
     *
     * @param pathname 要列出的文件或目录，可以为 None
     *
     * @return 文件详细信息，可以为 None
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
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
     * 返回当前工作目录的路径名。
     *
     * @return 当前工作目录的路径名。如果无法获取，则返回 None 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func printWorkingDirectory(): ?String {
        if (pwd() != FTPReply.PATHNAME_CREATED) {
            return None
        }

        return parsePathname(_replyLines[_replyLines.size - 1])
    }

    /**
     * 发出 FTP REIN 命令，重新初始化 FTP 会话。并非所有 FTP 服务器都支持此命令。
     *
     * @return 如果操作成功，则返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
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
     * 启动一个服务器到服务器的文件传输。\n
     * 此方法告知客户端所连接的服务器一个文件名，该文件名位于另一台服务器上，将在它上面进行追加文件。
     * 另一台服务器必须已经通过另一个 FTPClient 发出了 {@link #remoteRetrieve()} 命令。
     *
     * @param fileName 要追加到的文件的名称，如果文件不存在，则为要存储的文件的名称。
     *
     * @return 如果操作成功，返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func remoteAppend(fileName: String): Bool {
        if (dataConnectionMode == ACTIVE_REMOTE_DATA_CONNECTION_MODE || dataConnectionMode ==
            PASSIVE_REMOTE_DATA_CONNECTION_MODE) {
            return FTPReply.isPositivePreliminary(appe(fileName))
        }
        return false
    }

    /**
     * 启动一个服务器到服务器的文件传输。\n
     * 此方法告知客户端所连接的服务器一个文件名，该文件名位于另一台服务器上，利用这个文件名进行检索。
     *
     * @param fileName 要检索的文件的名称
     *
     * @return 如果操作成功，则返回 true ;否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func remoteRetrieve(fileName: String): Bool {
        if (dataConnectionMode == ACTIVE_REMOTE_DATA_CONNECTION_MODE || dataConnectionMode ==
            PASSIVE_REMOTE_DATA_CONNECTION_MODE) {
            return FTPReply.isPositivePreliminary(retr(fileName))
        }
        return false
    }

    /**
     * 启动一个服务器到服务器的文件传输。\n
     * 此方法告知客户端所连接的服务器一个文件名，在另一台服务器上将使用给定的文件名存储文件。
     * 另一个服务器必须已经通过另一个 FTPClient 发出了 {@link #remoteRetrieve()} 命令。
     *
     * @param fileName 将要存储的文件的名称
     *
     * @return 如果操作成功，返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func remoteStore(fileName: String): Bool {
        if (dataConnectionMode == ACTIVE_REMOTE_DATA_CONNECTION_MODE || dataConnectionMode ==
            PASSIVE_REMOTE_DATA_CONNECTION_MODE) {
            return FTPReply.isPositivePreliminary(stor(fileName))
        }
        return false
    }

    /**
     * 启动一个服务器到服务器的文件传输。\n
     * 此方法使得客户端所连接的服务器用一个唯一文件名在另一台服务器上存储文件。
     * 另一个服务器必须已经通过另一个 FTPClient 发出了 {@link #remoteRetrieve()} 命令。
     *
     * @return 如果操作成功，返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func remoteStoreUnique(): Bool {
        if (dataConnectionMode == ACTIVE_REMOTE_DATA_CONNECTION_MODE || dataConnectionMode ==
            PASSIVE_REMOTE_DATA_CONNECTION_MODE) {
            return FTPReply.isPositivePreliminary(stou())
        }
        return false
    }

    /**
     * 启动一个服务器到服务器的文件传输。\n
     * 此方法使得客户端所连接的服务器用一个唯一文件名在另一台服务器上存储文件。该唯一文件名由给定文件名派生出来。
     * 另一个服务器必须已经通过另一个 FTPClient 发出了 {@link #remoteRetrieve()} 命令。
     *
     * @param fileName 用于派生要存储的文件的文件名的基本名称
     *
     * @return 如果操作成功，返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func remoteStoreUnique(fileName: String): Bool {
        if (dataConnectionMode == ACTIVE_REMOTE_DATA_CONNECTION_MODE || dataConnectionMode ==
            PASSIVE_REMOTE_DATA_CONNECTION_MODE) {
            return FTPReply.isPositivePreliminary(stou(fileName))
        }
        return false
    }

    /**
     * 删除 FTP 服务器上的目录（如果为空）。
     *
     * @param pathname 要删除的目录的路径名
     *
     * @return 如果操作成功，则返回 true ；否则，返回false。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func removeDirectory(pathname: String): Bool {
        return FTPReply.isPositiveCompletion(rmd(pathname))
    }

    /**
     * 重命名远程文件。
     *
     * @param from 要重命名的远程文件的名称
     * @param to   远程文件的新名称
     *
     * @return 如果操作成功，返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func rename(From: String, To: String): Bool {
        if (!FTPReply.isPositiveIntermediate(rnfr(From))) {
            return false
        }

        return FTPReply.isPositiveCompletion(rnto(To))
    }

    /**
     * 以给定的偏移量开始重新启动 STREAM_TRANSFER_MODE 文件传输。仅适用于支持 REST 命令的 FTP 服务器的流传输模式。\n
     * 大多数 FTP 服务器都支持这个功能，任何后续的文件传输将从指示的偏移量开始读取或写入远程文件。
     *
     * @param offset 开始下一个文件传输的远程文件中的偏移量
     *
     * @return 如果操作成功，返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    protected func restart(offset: Int64): Bool {
        restartOffset = 0
        return FTPReply.isPositiveIntermediate(rest(offset.toString()))
    }

    /**
     * 从服务器检索指定文件并将其写入给定的 OutputStream 。\n
     * 此方法不会关闭给定的 OutputStream 。如果当前文件类型为 ASCII ，文件中的行分隔符将转换为本地表示。
     * 另外，如果使用了 {@link #setRestartOffset()} ，文件数据将从选定的偏移量开始。
     *
     * @param remote 远程文件的名称
     * @param local  要将文件写入的本地 OutputStream
     *
     * @return 如果操作成功，返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func retrieveFile(remote: String, local: OutputStream): Bool {
        return _retrieveFile(FTPCmd.RETR, remote, local)
    }

    /**
     * 返回一个 InputStream ，从中可以从服务器读取文件。\n
     * 如果当前文件类型为 ASCII ，返回的 InputStream 将把文件中的行分隔符转换为本地表示。完成文件传输后，您必须关闭 InputStream 。当关闭 InputStream 时，它将自动关闭父数据连接套接字。\n
     * 完成文件传输后，您必须调用 {@link #completePendingCommand() completePendingCommand } 并检查其返回值以验证成功。如果不这样做，后续命令可能表现异常。\n
     * 如果您使用了 {@link #setRestartOffset()} ，文件数据将从选定的偏移量开始。
     *
     * @param remote 远程文件的名称
     *
     * @return 返回一个元组，第一个元素为用于读取数据的输入流，可以从中读取远程文件的InputStream。
     *         如果无法打开数据连接（例如，文件不存在），则返回None（在这种情况下，您可以检查回复代码以确定失败的确切原因）。
     *         第二个元素为一个函数，读取完成时调用该函数关闭流。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func retrieveFileStream(remote: String) {
        return _retrieveFileStream(FTPCmd.RETR, remote)
    }

    /**
     * 向FTP服务器发送一个 NOOP 命令。这有助于防止服务器超时。
     *
     * @return  如果操作成功，则返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func sendNoOp(): Bool {
        return FTPReply.isPositiveCompletion(noop())
    }

    /**
     * 发送特定的 SITE 命令。
     *
     * @param arguments 站点参数
     *
     * @return 如果操作成功，则返回 true ；否则，返回false。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func sendSiteCommand(arguments: String): Bool {
        return FTPReply.isPositiveCompletion(site(arguments))
    }

    /**
     * 设置主动模式下外部 IP 地址。
     *
     * @param ipAddress 此机器的外部IP地址
     */
    public func setActiveExternalIPAddress(ipAddress: String): Unit {
        this.activeExternalHost = ipAddress
    }

    /**
     * 设置主动模式下客户端端口范围。
     *
     * @param minPort 最低可用端口（包含）
     * @param maxPort 最高可用端口（包含）
     */
    public func setActivePortRange(minPort: UInt16, maxPort: UInt16): Unit {
        this.activeMinPort = minPort
        this.activeMaxPort = maxPort
    }

    /**
     * 启用或禁用自动服务器编码检测（仅支持UTF-8）。\n
     * 不会影响现有连接，必须在建立连接之前调用。
     *
     * @param autodetect 如果为 true ，则启用自动服务器编码检测。
     */
    public func setAutodetectUTF8(autodetect: Bool): Unit {
        autodetectEncoding = autodetect
    }

    /**
     * 设置缓冲数据流的内部缓冲区大小。
     *
     * @param bufSize 缓冲区的大小。使用非正值以使用默认值。
     */
    public func setBufferSize(bufSize: Int64): Unit {
        bufferSize = bufSize
    }

    /**
     * 设置用于等待保持活动消息回复的时间。
     *
     * @param timeout 等待的时间（默认为1秒）。禁用使用零（或更少）。
     *
     * @see #setControlKeepAliveTimeout()
     */
    public func setControlKeepAliveReplyTimeout(timeout: Duration): Unit {
        controlKeepAliveReplyTimeout = timeout
    }

    /*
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
     * 设置在发送下一个控制保持活动消息之前需要等待的时间。
     *
     * @param controlIdle 在发送下一个控制保持活动消息之前需要等待的时间。禁用使用零（或更少）。
     *
     * @see #setControlKeepAliveReplyTimeout()
     */
    public func setControlKeepAliveTimeout(controlIdle: Duration): Unit {
        controlKeepAliveTimeout = controlIdle
    }

    /*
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
     * 设置 store/retrieve 方法使用的监听器。默认值（如果未设置）为 None。
     *
     * @param listener 要使用的监听器
     */
    public func setCopyStreamListener(listener: CopyStreamListener): Unit {
        copyStreamListener = listener
    }

    /**
     * 设置从数据连接中读取数据的超时时间。在打开数据连接后立即设置此超时时间，值必须大于等于0。
     *
     * @param timeout 在打开数据连接套接字时使用的默认超时时间。值为0（或None）表示无限超时。
     *
     * @notic 在建立一个活跃的本地数据连接时调用 accept() 时，超时时间也会被应用。
     */
    public func setDataTimeout(timeout: ?Duration): Unit {
        dataTimeout = timeout
    }

    /*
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
     * 设置文件结构。如果从未调用此方法或调用过连接方法，则默认结构为 {@link FTP#FILE_STRUCTURE} 。
     *
     * @param structure 文件的结构（  FTP 类 _STRUCTURE 常量之一）。
     *
     * @return 如果操作成功，则返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func setFileStructure(structure: Int64): Bool {
        if (FTPReply.isPositiveCompletion(stru(structure))) {
            fileStructure = structure
            return true
        }
        return false
    }

    /**
     * 设置传输模式。如果从未调用此方法或调用过连接方法，则默认传输模式为 {@link FTP#STREAM_TRANSFER_MODE} 。
     *
     * @param mode 要使用的新传输模式（ FTP 类 _TRANSFER_MODE 常量之一）。
     *
     * @return 如果操作成功，则返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func setFileTransferMode(_mode: Int64): Bool {
        if (FTPReply.isPositiveCompletion(mode(_mode))) {
            fileTransferMode = _mode
            return true
        }
        return false
    }

    /**
     * 设置传输的文件类型。应为 FTP 类 _FILE_TYPE 常量之一。\n
     * 只有在想要更改类型时才需要设置文件类型。更改后，新类型会一直生效，直到再次更改。如果从未调用此方法，则默认文件类型为 FTP.ASCII_FILE_TYPE 。
     * 服务器默认值应该是 ASCII（参见 RFC 959），但是许多 FTP 服务器默认为 BINARY 。为确保与所有服务器的正确操作，请在连接到服务器后指定适当的文件类型。
     *
     * @param fileType 表示文件类型的 _FILE_TYPE 常量
     *
     * @return 如果操作成功，则为 true；否则为 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     *
     * @notic 调用任何连接方法都会将类型重置为 FTP.ASCII_FILE_TYPE 类型。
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
     * 设置传输的文件类型和格式。\n
     * 文件类型应为 FTP 类 _FILE_TYPE常量之一。
     * 只有在想要更改类型时才需要设置文件类型。更改后，新类型会一直生效，直到再次更改。如果从未调用此方法，则默认文件类型为 FTP.ASCII_FILE_TYPE 。
     * 服务器默认值应该是 ASCII（参见 RFC 959），但是许多 FTP 服务器默认为 BINARY 。为确保与所有服务器的正确操作，请在连接到服务器后指定适当的文件类型。\n
     * 格式应该是 FTP 类的 _TEXT_FORMAT 常量之一，或者如果文件类型是 FTP.LOCAL_FILE_TYPE ，则格式应该是该类型的字节大小。
     * 如果从未调用此方法，则默认格式为 FTP.NON_PRINT_TEXT_FORMAT 。
     *
     * @param fileType         表示文件类型的 _FILE_TYPE 常量
     * @param formatOrByteSize 文件的格式（ _TEXT_FORMAT 常量之一）。对于 LOCAL_FILE_TYPE，为是字节大小。
     *
     * @return 如果操作成功，则返回 true；否则，返回 false。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     *
     * @notice  当前调用任何连接方法都会将文件类型重置为 FTP.ASCII_FILE_TYPE 并将文件格式重置为 FTP.NON_PRINT_TEXT_FORMAT 。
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
     * 设置是否从 PASV 响应中解析服务器的 IP 地址。
     *
     * @param usingIpAddressFromPasvResponse 如果为true，则使用服务器响应中的 IP 地址，如果为 false ，则忽略该 IP 地址。
     */
    public func setIpAddressFromPasvResponse(usingIpAddressFromPasvResponse: Bool): Unit {
        this.ipAddressFromPasvResponse = usingIpAddressFromPasvResponse
    }

    /**
     * 在使用{@link #listFiles()}时是否获取隐藏文件。
     *
     * @param listHiddenFiles 如果为true，则列出隐藏文件。否则，不获取隐藏文件。
     */
    public func setListHiddenFiles(listHiddenFiles: Bool): Unit {
        this.listHiddenFiles = listHiddenFiles
    }

    /**
     * 发出 FTP MFMT 命令（并非所有服务器都支持）以设置文件的最后修改时间。\n
     * FTP服务器通过其对 FEAT 命令的响应来指示是否支持此功能，该响应可以通过 {@link #features()} 获取。更多信息参阅（http://tools.ietf.org/html/draft-somers-ftp-mfxx-04）
     *
     * @param pathname 需要更改最后修改时间的文件路径
     * @param timeval 要设置的时间戳，格式为 yyyyMMDDhhmmss
     *
     * @return 如果成功设置，则返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func setModificationTime(pathname: String, timeval: String): Bool {
        return FTPReply.isPositiveCompletion(mfmt(pathname, timeval))
    }

    /**
     * 设置创建 FTPFileEntryParsers 的工厂对象。
     *
     * @param parserFactory 用于创建 FTPFileEntryParsers 的工厂对象
     *
     * @see commonsNet.ftp.FTPFileEntryParserFactory
     * @see commonsNet.ftp.DefaultFTPFileEntryParserFactory
     */
    public func setParserFactory(parserFactory: FTPFileEntryParserFactory): Unit {
        this.parserFactory = parserFactory
    }

    /**
     * 设置被动模式下使用的本地 IP 地址。
     *
     * @param inetAddress 本机使用的数据套接字地址
     */
    public func setPassiveLocalIPAddress(inetAddress: SocketAddress): Unit {
        this.passiveLocalHost = inetAddress.hostAddress
    }

    /**
     * 设置被动模式下使用的本地 IP 地址。
     *
     * @param inetAddress 本机使用的本地 IP 地址
     */
    public func setPassiveLocalIPAddress(ipAddress: String): Unit {
        this.passiveLocalHost = ipAddress
    }

    /*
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
     * 设置解决策略以替换 PASV 模式回复地址。这解决了一些 NAT 设备可能会更改回复内容的问题。
     * 默认实现是{@link commonsNet.ftp.NatServerResolverImpl} ，即替换站点本地回复。
     *
     * @param resolver 用于替换被动模式下内部IP的策略，或者为 None 表示禁用解决方法（即使用PASV模式回复地址。）
     */
    public func setPassiveNatWorkaroundStrategy(resolver: ?HostnameResolver): Unit {
        this.passiveNatWorkaroundStrategy = resolver
    }

    /**
     * 设置接收数据套接字缓冲区大小。如果值大于0，则在创建数据套接字时将会被设置。
     *
     * @param bufSize 缓冲区的大小，零或负数表示忽略该值。
     */
    public func setReceieveDataSocketBufferSize(bufSize: Int64): Unit {
        receiveDataSocketBufferSize = bufSize
    }

    /**
     * 设置是否启用验证，用于判断参与数据连接的远程主机是否与控制连接所连接的主机相同。默认情况下，验证是禁止的。
     *
     * @param enable 如果为 true ，表示启用验证；如果为 false ，表示禁用验证。
     */
    public func setRemoteVerificationEnabled(enable: Bool): Unit {
        remoteVerificationEnabled = enable
    }

    /**
     * 设置主动模式下在 EPRT/PORT 命令中的使用的外部 IP 地址。
     *
     * @param ipAddress 此机器的外部IP地址
     *
     * @see #getReportHostAddress()
     */
    public func setReportActiveExternalIPAddress(ipAddress: String): Unit {
        this.reportActiveExternalHost = ipAddress
    }

    /**
     * 设置文件传输的重启偏移量。\n
     * 此方法应在传输之前调用。重启命令不会立即发送到服务器,它会在创建数据连接时作为后续命令的一部分发送。重启后重置为零。
     *
     * @param offset 远程文件中开始下一个文件传输的偏移量。这必须是一个大于或等于零的值，否则不会设置成功。
     */
    public func setRestartOffset(offset: Int64): Unit {
        if (offset >= 0) {
            restartOffset = offset
        }
    }

    /**
     * 设置发送数据套接字缓冲区大小。
     *
     * @param bufSize 缓冲区的大小，零或负值表示忽略该值。
     */
    public func setSendDataSocketBufferSize(bufSize: Int64): Unit {
        sendDataSocketBufferSize = bufSize
    }

    /**
     * 设置是否在 IPv4 连接中尝试使用 EPSV 命令。在某些情况下，例如使用 IPv4 与 NAT（网络地址转换）时，启用 EPSV 可能会有利于成功建立数据连接。
     *
     * @param selected 如果为 true ，表示在 IPv4 连接中尝试使用 EPSV 命令；否则，表示不使用。
     */
    public func setUseEPSVwithIPv4(selected: Bool): Unit {
        this.useEPSVwithIPv4 = selected
    }

    /**
     * 将文件存储到服务器上，使用指定的命令、给定的名称并从给定的 InputStream 获取输入。此方法不会关闭给定的 InputStream 。
     *
     * @param command 要执行的FTP命令
     * @param remote  给定的远程文件名称
     * @param local   要读取文件的本地 InputStream
     *
     * @return 如果操作成功，则返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     *
     * @see #storeFile(String, InputStream)
     */
    private func storeFile(command: String, remote: ?String, local: InputStream): Bool {
        return _storeFile(command, remote, local)
    }

    /**
     * 在服务器上使用给定名称存储文件，并从给定的 InputStream 获取输入。此方法不会关闭给定的 InputStream 。如果当前文件类型为 ASCII ，则文件中的行分隔符将透明地转换为 NETASCII 格式。
     *
     * @param remote 给定远程文件的名称
     * @param local  用于读取文件的本地 InputStream
     *
     * @return 如果成功完成，则为 true ；否则为 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func storeFile(remote: String, local: InputStream): Bool {
        return storeFile(FTPCmd.STOR, remote, local)
    }

    /**
     * 返回一个 OutputStream ，通过它可以将数据写入服务器上使用给定名称的文件。如果当前文件类型为 ASCII ，返回的 OutputStream 将把文件中的行分隔符转换为 NETASCII 格式。在完成写入后，必须关闭 OutputStream 。 OutputStream 本身将在关闭时负责关闭父数据连接套接字。
     *
     * @param command 要执行的FTP命令
     * @param remote  给定的远程文件的名称
     *
     * @return 返回一个元组。第一个元素为用于写入数据的输出流，通过它可以将数据写入服务器上使用给定名称的文件；
     *         如果无法打开数据连接（例如文件不存在），则返回 None（在这种情况下，您可以检查回复代码以确定失败的确切原因）。
     *         第二个元素为一个函数，写入完成时调用该函数关闭流。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    private func storeFileStream(command: String, remote: ?String) {
        return _storeFileStream(command, remote)
    }

    /**
     * 返回一个 OutputStream ，通过它可以将数据写入服务器上使用给定名称的文件。如果当前文件类型为 ASCII ，返回的 OutputStream 将把文件中的行分隔符转换为 NETASCII 格式。在完成写入后，必须关闭 OutputStream 。 OutputStream 本身将在关闭时负责关闭父数据连接套接字。
     * 完成文件传输后，必须调用 {@link #completePendingCommand() completePendingCommand} 并检查其返回值以验证成功。如果未完成此操作，后续命令可能会表现出意外的行为。
     *
     * @param remote 给定的远程文件的名称
     *
     * @return 返回一个元组。第一个元素为用于写入数据的输出流，通过它可以将数据写入服务器上使用给定名称的文件；
     *         如果无法打开数据连接（例如文件不存在），则返回 None（在这种情况下，您可以检查回复代码以确定失败的确切原因）。
     *         第二个元素为一个函数，写入完成时调用该函数关闭流。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func storeFileStream(remote: String) {
        return storeFileStream(FTPCmd.STOR, remote)
    }

    /**
     * 使用服务器分配的唯一名称在服务器上存储文件，并从给定的 InputStream 获取输入。此方法不会关闭给定的 InputStream 。如果当前文件类型为 ASCII ，文件中的行分隔符将透明地转换为 NETASCII 格式。
     *
     * @param local 要读取文件的本地 InputStream
     *
     * @return 如果操作成功，则为 true ；否则为 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func storeUniqueFile(local: InputStream): Bool {
        return storeFile(FTPCmd.STOU, None, local)
    }

    /**
     * 使用服务器分配的唯一名称在服务器上存储文件，并从给定的 InputStream 获取输入。此方法不会关闭给定的 InputStream 。如果当前文件类型为 ASCII ，文件中的行分隔符将透明地转换为 NETASCII 格式。
     *
     * @param remote 要用于派生唯一名称的基础名称，用于给远程文件命名
     * @param local  要读取文件的本地 InputStream
     *
     * @return 如果操作成功，则为 true ；否则为 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func storeUniqueFile(remote: ?String, local: InputStream): Bool {
        return storeFile(FTPCmd.STOU, remote, local)
    }

    /**
     * 返回一个 OutputStream ，通过它可以将数据写入服务器上使用服务器分配的唯一名称的文件。如果当前文件类型为 ASCII ，返回的 OutputStream 将把文件中的行分隔符转换为 NETASCII 格式。在完成写入后，必须关闭 OutputStream 。 OutputStream 本身将在关闭时负责关闭父数据连接套接字。
     * 完成文件传输后，必须调用 {@link #completePendingCommand completePendingCommand} 并检查其返回值以验证成功。如果未完成此操作，后续命令可能会表现出意外的行为。
     *
     * @return 返回一个元组。第一个元素为用于写入数据的输出流，通过它可以将数据写入服务器上使用给定名称的文件；
     *         如果无法打开数据连接（例如文件不存在），则返回 None（在这种情况下，您可以检查回复代码以确定失败的确切原因）。
     *         第二个元素为一个函数，写入完成时调用该函数关闭流。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func storeUniqueFileStream() {
        return storeFileStream(FTPCmd.STOU, None)
    }

    /**
     * 返回一个 OutputStream ，通过它可以将数据写入服务器上使用服务器分配的唯一名称的文件。如果当前文件类型为 ASCII ，返回的 OutputStream 将把文件中的行分隔符转换为 NETASCII 格式。在完成写入后，必须关闭 OutputStream 。 OutputStream 本身将在关闭时负责关闭父数据连接套接字。
     * 完成文件传输后，必须调用 {@link #completePendingCommand() completePendingCommand} 并检查其返回值以验证成功。如果未完成此操作，后续命令可能会表现出意外的行为。
     *
     *  @param remote 要用于派生唯一名称的基础名称，用于给远程文件命名。
     *
     * @return 返回一个元组。第一个元素为用于写入数据的输出流，通过它可以将数据写入服务器上使用给定名称的文件；
     *         如果无法打开数据连接（例如文件不存在），则返回 None（在这种情况下，您可以检查回复代码以确定失败的确切原因）。
     *         第二个元素为一个函数，写入完成时调用该函数关闭流。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func storeUniqueFileStream(remote: ?String) {
        return storeFileStream(FTPCmd.STOU, remote)
    }

    /**
     * 发送 FTP SMNT 命令,将当前工作目录更换为指定的目录。
     *
     * @param pathname 更换后目录的路径名
     *
     * @return 如果操作成功，则返回 true ；否则，返回 false 。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
     */
    public func structureMount(pathname: String): Bool {
        return FTPReply.isPositiveCompletion(smnt(pathname))
    }
}

/**
 * Configurable接口为其他类（尤其是列表解析器）添加了可配置性的功能，通过提供的 FTPClientConfig 对象来实现配置。
 */
public interface Configurable {

    /**
     * 使用提供 {@link commonsNet.ftp.FTPClientConfig} 对象来配置当前的 Configurable 对象。
     *
     * @param config 包含配置数据的 FTPClientConfig 对象
     *
     * @throws IllegalArgumentException 如果传入的 FTPClientConfig 对象的元素不足以配置 Configurable 对象，则抛出此异常。
     */
    func configure(config: ?FTPClientConfig): Unit
}

/**
 * 实现了 CopyStreamListener 接口，用于监听 FTPClient 的数据传输情况。
 * 主要负责在文件传输（如上传或下载）过程中，对数据的接收和发送进行监听和处理。
 */
class CSL <: CopyStreamListener {

    /**表示与该监听器关联的 FTPClient 对象*/
    private let parent: FTPClient

    /**表示空闲时间阈值，单位为毫秒*/
    private let idleDuration: Duration

    /**表示当前套接字读超时时间，单位为毫秒。*/
    private let currentReadTimeout: Option<Duration>

    /**表示当前套接字写超时时间，单位为毫秒。*/
    private let currentWriteTimeout: Option<Duration>

    //当前时间与 1970 年 1 月 1 日午夜 UTC（协调世界时）之间的差异，以毫秒为单位
    // private var lastIdleTimeMillis: Int64 = Duration.since(DateTime.UnixEpoch).toMilliseconds();
    /**表示上一次空闲时间的时间戳，初始值为当前系统时间*/
    private var lastIdleTime: Duration = DateTime.now().toUnixTimeStamp()

    /**表示未收到确认的次数*/
    private var notAcked: Int64

    /**表示已收到确认的次数*/
    private var acksAcked: Int64

    /**表示发生 I/O 错误的次数*/
    private var ioErrors: Int64

    //主构造函数
    /**
     * 构造一个 CSL 实例。
     *
     * @param parent 表示与该监听器关联的 FTPClient 对象
     * @param idleDuration 空闲时长的持续时间
     * @param maxWaitDuration 最大等待时长的持续时间
     *
     * @throws NoneValueException 相关的 FTPClient 对象中 writeTimeout 或 readTimeout 为 None
     */
    CSL(parent: FTPClient, idleDuration: Duration, maxWaitDuration: Duration) {
        this.idleDuration = idleDuration
        this.parent = parent

        this.currentWriteTimeout = parent.writeTimeout
        this.currentReadTimeout = parent.readTimeout
        parent.writeTimeout = maxWaitDuration
        parent.readTimeout = maxWaitDuration

        notAcked = 0
        acksAcked = 0
        ioErrors = 0
    }

    /**
     * 实现接口方法，处理字节传输事件。
     *
     * @param event 传输事件对象
     */
    public override func bytesTransferred(event: CopyStreamEvent): Unit {
        bytesTransferred(event.getTotalBytesTransferred(), event.getBytesTransferred(), event.getStreamSize());
    }

    /**
     * 处理字节传输事件，更新空闲时间并执行相应操作。
     *
     * @param totalBytesTransferred 总共传输的字节数
     * @param bytesTransferred 当前传输的字节数
     * @param streamSize 流的大小
     */
    public override func bytesTransferred(totalBytesTransferred: Int64, bytesTransferred: Int64, streamSize: Int64): Unit {
        let now = DateTime.now().toUnixTimeStamp()

        if (now - lastIdleTime > idleDuration) {
            try {
                parent.__noop();
                acksAcked++;
            } catch (e: SocketTimeoutException) {
                notAcked++;
            } catch (e: IOException) {
                ioErrors++;
                // Ignored
            }
            lastIdleTime = now
        }
    }

    /**
     * 清理未确认的操作并恢复原始的 Socket 超时设置。
     *
     * @return 包含确认、剩余未确认、当前未确认和 IO 错误计数的数组
     */
    func cleanUp(): Array<Int64> {
        let remain: Int64 = notAcked;
        try {
            while (notAcked > 0) {
                parent.getReply(); // we do want to see these
                notAcked--; // only decrement if actually received
            }
        } catch (e: SocketTimeoutException) { // NET-584
        // ignored
        } finally {
            parent.writeTimeout = currentWriteTimeout
            parent.readTimeout = currentReadTimeout
        }

        var debug_counts: Array<Int64> = [acksAcked, remain, notAcked, ioErrors];
        return debug_counts; // debug counts
    }
}
/**
 * 用于处理从FTP服务器接收的主机名，以便在被动模式NAT环境下进行适当的处理。
 */
public interface HostnameResolver {
    /**
     * 解析主机名。
     *
     * @param hostname 要解析的主机名
     * @return 解析后的主机名
     */
    func resolve(hostname: String): String
}

/**
 * 被动模式 NAT 回避的默认策略（替换站点本地回复）。
 */
public class NatServerResolverImpl <: HostnameResolver {
    /**使用此解决方案的FTPClient实例*/
    private let client: FTPClient

    /**
     * 构造函数，初始化NatServerResolverImpl实例。
     *
     * @param client 使用此解决方案的 FTPClient 实例
     */
    NatServerResolverImpl(client: FTPClient) {
        this.client = client
    }

    /**
     * 解析主机名以处理被动模式NAT问题。
     *
     * @param hostname 要解析的主机名
     * @return 更新后的主机名
     */
    public func resolve(hostname: String): String {
        if (let Some(host) <- SocketAddress.resolve(hostname, 0)) {
            if (isSiteLocalAddress(host) && !isSiteLocalAddress(this.client.remoteAddress)) {
                return this.client.remoteAddress.hostAddress
            }
        }
        return hostname
    }

    /**
     * 用于检查给定的套接字的IP地址是否为站点本地地址。
     *
     * @return 如果是站点本地地址，则返回 true；否则返回 false
     */
    private func isSiteLocalAddress(host: SocketAddress): Bool {
        let addr = host.address
        return match (host.kind) {
            case IPv4 => addr[0] == 10 || addr[0] == 172 && (addr[1] & 0xf0) == 16 || addr[0] == 192 && addr[1] == 168
            case IPv6 => (addr[0] & 0xff) == 0xfe && (addr[1] & 0xc0) == 0xc0
            case _ => false
        }
    }
}
