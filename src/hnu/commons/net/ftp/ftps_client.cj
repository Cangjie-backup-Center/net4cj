package hnu.commons.net.ftp

from net import tls.TlsClientConfig
from net import tls.TlsServerConfig
from net import tls.CertificateVerifyMode
from net import tls.TlsSocket
from net import tls.TlsException
from encoding import base64.toBase64String
from encoding import base64.fromBase64String

/**
 * 用于处理 FTP over SSL（ FTPS ）连接的类。FTPS 是 FTP 协议的一个安全扩展，通过在传输层上添加 SSL/TLS 加密来保护数据传输的安全性。
 */
public class FTPSClient <: FTPClient {
    /** 默认的 FTPS 数据端口。*/
    public static let DEFAULT_FTPS_DATA_PORT: UInt16 = 989

    /** 默认的 FTPS 端口。*/
    public static let DEFAULT_FTPS_PORT: UInt16 = 990

    /** PROT 命令可以设置的值 (C = Clear, E = Clear data connection, S = Safe, P = Private)。*/
    private static let PROT_COMMAND_VALUE = ["C", "E", "S", "P"]

    /** 默认的 PROT 命令值。*/
    private static let DEFAULT_PROT = "C"

    /** 默认的安全套接字协议名称，初始化为 TLS 。*/
    private static let DEFAULT_PROTOCOL = "TLS"

    /** AUTH（认证/安全机制）命令。*/
    private static let CMD_AUTH = "AUTH"

    /** ADAT（认证/安全数据）命令。*/
    private static let CMD_ADAT = "ADAT"

    /** PROT（数据通道保护级别）命令。*/
    private static let CMD_PROT = "PROT"

    /** PBSZ（保护缓冲区大小）命令。*/
    private static let CMD_PBSZ = "PBSZ"

    /** MIC（完整性保护命令）命令。*/
    private static let CMD_MIC = "MIC"

    /** CONF（机密保护命令）命令。*/
    private static let CMD_CONF = "CONF"

    /** ENC（隐私保护命令）命令。*/
    private static let CMD_ENC = "ENC"

    /** CCC（清除命令通道）命令。*/
    private static let CMD_CCC = "CCC"

    /** 安全模式。为 true 表示为隐式模式，为 false 表示为显式模式。*/
    private let isImplicit: Bool

    /** AUTH 命令的值。*/
    private var auth = DEFAULT_PROTOCOL

    /** 套接字对象。*/
    private var plainSocket: ?StreamingSocket = None

    // /** Controls whether a new SSL session may be established by this socket. Default true. */
    // private var isCreation = true

    // /** The use client mode flag. */
    // private var isClientMode = true

    // /** The need client auth flag. */
    // private var isNeedClientAuth = false

    // /** The want client auth flag. */
    // private var isWantClientAuth = false

    /** 客户端使用的 TLS 配置。*/
    private var tlsClientConfig = TlsClientConfig()

    /** 如果为 true ，表示数据连接使用 TLS 。*/
    private var dataWithTls = false

    /**
     * 构造一个默认的 FTPSClient 对象。默认使用 TLS 协议，并且安全模式为显式（isImplicit = false）。
     */
    public init() {
        this(false)
    }

    /**
     * 构造一个 FTPSClient 对象，默认使用 TLS 协议，可以设置安全模式。
     *
     * @param isImplicit 安全模式（隐式/显式）。
     */
    public init(isImplicit: Bool) {
        this(None, isImplicit)
    }

    /**
     * 构造一个 FTPSClient 对象，默认使用 TLS 协议，并且安全模式为显式（isImplicit = false），可以使用给定的 TLS 配置。
     *
     * @param tlsConfig TLS 配置
     */
    public init(tlsConfig: TlsClientConfig) {
        this(tlsConfig, false)
    }

    /**
     * FTPSClient的构造方法，使用 TLS 协议，可以设置安全模式和使用给定的 TLS 配置。
     *
     * @param isImplicit 安全模式（隐式/显式）
     * @param tlsConfig  TLS 配置
     */
    public init(tlsConfig: ?TlsClientConfig, isImplicit: Bool) {
        if (tlsConfig.isSome()) {
            this.tlsClientConfig = tlsConfig.getOrThrow()
        }
        this.isImplicit = isImplicit
        if (isImplicit) {
            setDefaultPort(DEFAULT_FTPS_PORT)
            dataWithTls = true
        }
    }

    /**
     * 设置 TLS 配置。
     *
     * @param config 使用的 TLS 配置
     */
    public func setTlsConfig(config: TlsClientConfig) {
        tlsClientConfig = config
    }

    /**
     * 对设置或获取证书认证模式进行配置。
     *
     * @param verifyMode 给定的设置或获取证书认证模式
     */
    public func setVerifyMode(verifyMode: CertificateVerifyMode) {
        tlsClientConfig.verifyMode = verifyMode
    }

    /**
     * 提供了一种在建立连接后立即执行某些操作的方法，此处根据安全模式进行对应的操作。
     *
     * @throws IOException 在建立连接时出现错误
     */
    protected override func _connectAction_() {
        // Implicit mode.
        if (isImplicit) {
            applySocketAttributes()
            sslNegotiation()
        }
        super._connectAction_()
        // Explicit mode.
        if (!isImplicit) {
            execAUTH()
            sslNegotiation()
        }
    }

    /**
     * 检查 PROT 命令值是否合法。
     *
     * @param prot 数据通道保护级别
     *
     * @return 如果是合法的 PROT 命令值返回 true ，否则返回 false 。
     */
    private func checkPROTValue(prot: String): Bool {
        for (element in PROT_COMMAND_VALUE) {
            if (element == prot) {
                return true
            }
        }
        return false
    }

    /**
     * 断开与 FTP 服务器的连接，并将连接参数恢复为默认值。
     *
     * @throws IOException 如果断开连接时发生错误
     */
    public override func disconnect() {
        super.disconnect()
        if (let Some(socket) <- plainSocket) {
            socket.close()
        }
    }

    /**
     * 使用指定的认证数据发送 ADAT 命令。
     *
     * @param data 要与命令一起发送的数据
     *
     * @return 服务器的响应代码
     *
     * @throws IOException 如果发送命令时发生I/O错误
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func execADAT(data: ?Array<Byte>) {
        if (let Some(data) <- data) {
            return sendCommand(CMD_ADAT, toBase64String(data))
        }
        return sendCommand(CMD_ADAT)
    }

    /**
     * 执行 AUTH 命令。
     *
     * @throws TlsException 如果服务器响应代码既不是"234"也不是"334"
     * @throws IOException 如果发送命令时发生I/O错误
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    protected func execAUTH() {
        let replyCode = sendCommand(CMD_AUTH, auth)
        if (FTPReply.SECURITY_MECHANISM_IS_OK == replyCode) {
        // replyCode = 334
        // I carry out an ADAT command.
        } else if (FTPReply.SECURITY_DATA_EXCHANGE_COMPLETE != replyCode) {
            throw TlsException(getReplyString())
        }
    }

    /**
     * 使用指定的机制名称发送 AUTH 命令。
     *
     * @param mechanism 要与命令一起发送的机制名称
     *
     * @return 服务器的响应代码
     *
     * @throws IOException 如果发送命令时发生I/O错误
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func execAUTH(mechanism: String) {
        return sendCommand(CMD_AUTH, mechanism)
    }

    /**
     * 向服务器发送 CCC 命令。
     *
     * @return 服务器的响应代码
     *
     * @throws IOException 如果发送命令时发生I/O错误
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func execCCC() {
        let repCode = sendCommand(CMD_CCC)
        if (FTPReply.isPositiveCompletion(repCode)) {
            _socket_ = plainSocket
            _controlInput_ = CRLFLineReader(StringReader(_socket_.getOrThrow()))
            _controlOutput_ = StringWriter(_socket_.getOrThrow())
        }
        return repCode
    }

    /**
     * 发送 CONF 命令，并使用指定的数据。
     *
     * @param data 发送命令时附带的数据
     *
     * @return 服务器的回复代码
     *
     * @throws IOException 如果发送命令时发生 I/O 错误
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func execCONF(data: ?Array<Byte>) {
        if (let Some(data) <- data) {
            return sendCommand(CMD_CONF, toBase64String(data))
        }
        return sendCommand(CMD_CONF, "") // perhaps "=" or just sendCommand(String)?
    }

    /**
     * 发送 ENC 命令，并使用指定的数据。
     *
     * @param data 发送命令时附带的数据
     *
     * @return 服务器的回复代码
     *
     * @throws IOException 如果发送命令时发生 I/O 错误
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func execENC(data: ?Array<Byte>) {
        if (let Some(data) <- data) {
            return sendCommand(CMD_ENC, toBase64String(data))
        }
        return sendCommand(CMD_ENC, "") // perhaps "=" or just sendCommand(String)?
    }

    /**
     * 发送 MIC 命令，并使用指定的数据。
     *
     * @param data 发送命令时附带的数据
     *
     * @return 服务器的回复代码
     *
     * @throws IOException 如果发送命令时发生 I/O 错误
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func execMIC(data: ?Array<Byte>) {
        if (let Some(data) <- data) {
            return sendCommand(CMD_MIC, toBase64String(data))
        }
        return sendCommand(CMD_MIC, "") // perhaps "=" or just sendCommand(String)?
    }

    /**
     * 发送 PBSZ 命令。PBSZ 值范围：0 到 (2^32)-1 的十进制整数。
     *
     * @param pbsz 保护缓冲区大小
     *
     * @throws IllegalArgumentException PBSZ 值的大小不在指定范围中
     * @throws TlsException 如果服务器回复代码不等于 "200"
     * @throws IOException 如果发送命令时发生 I/O 错误
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func execPBSZ(pbsz: Int64): Unit {
        if (pbsz < 0 || 4294967295 < pbsz) { // 32-bit unsigned number
            throw IllegalArgumentException()
        }
        let status = sendCommand(CMD_PBSZ, pbsz.toString())
        if (FTPReply.COMMAND_OK != status) {
            throw TlsException(getReplyString())
        }
    }

    /**
     * 发送 PROT 命令。
     *
     * @param prot 数据通道保护级别，如果为 None ，使用 {@link #DEFAULT_PROT}。
     *
     * @throws  TlsException 如果服务器回复代码不等于200
     * @throws IOException 如果发送命令时发生 I/O 错误
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func execPROT(prot!: String = DEFAULT_PROT): Unit {
        if (!checkPROTValue(prot)) {
            throw IllegalArgumentException()
        }
        if (FTPReply.COMMAND_OK != sendCommand(CMD_PROT, prot)) {
            throw TlsException(getReplyString())
        }
        if (prot == DEFAULT_PROT) {
            dataWithTls = false
        } else {
            dataWithTls = true
        }
    }

    /**
     * 从带有前缀的回复中提取数据，例如 PBSZ=1234 => 1234。
     *
     * @param prefix 要查找的前缀
     * @param reply 要查找前缀的字符串
     *
     * @return 前缀后的剩余字符串，如果前缀不存在则返回 None 。
     */
    private func extractPrefixedData(prefix: String, reply: String): ?String {
        let idx = reply.indexOf(prefix)
        if (idx.isNone()) {
            return None
        }
        // N.B. Cannot use trim before substring as leading space would affect the offset.
        return reply[(idx.getOrThrow() + prefix.size)..].trimAscii()
    }

    /**
     * 解析给定的 ADAT 响应行并对数据进行 base64 解码。
     *
     * @param reply 要解析的 ADAT 响应
     *
     * @return 解码后的响应数据。
     */
    public func parseADATReply(reply: String): ?Array<Byte> {
        if (let Some(data) <- extractPrefixedData("ADAT=", reply)) {
            return fromBase64String(data)
        }
        return None
    }

    /**
     * 发送 PBSZ 命令，执行该命令并解析响应以返回协商的值。
     *
     * @param pbsz 保护缓冲区大小，范围：0 到 (2^32)-1 的十进制整数
     *
     * @return 协商的值
     *
       @throws TlsException 如果服务器回复代码不等于 "200"
     * @throws IOException 如果发送命令时发生 I/O 错误
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     *
     * @see #execPBSZ()
     */
    public func parsePBSZ(pbsz: Int64): Int64 {
        execPBSZ(pbsz)
        var minvalue = pbsz
        let remainder = extractPrefixedData("PBSZ=", getReplyString())
        if (let Some(remainder) <- remainder) {
            let replysz = Int64.parse(remainder)
            if (replysz < minvalue) {
                minvalue = replysz
            }
        }
        return minvalue
    }

    /**
     * 返回 AUTH 命令使用的值。
     *
     * @return AUTH 命令使用的值
     */
    public func getAuthValue() {
        return this.auth
    }

    /**
     * 返回数据连接使用套接字。如果数据连接使用 TLS ，则会包装为 TlsSocket ，执行握手处理。
     *
     * @param command 要发送的 FTP 命令的文本表示。
     * @param arg     FTP 命令的参数。如果此参数设置为 None，则发送不带参数的命令。
     * @return 建立的数据连接对应的套接字。如果在连接的建立和初始化过程中报告了任何 FTP 协议错误，则返回 None。
     * @throws IOException 如果在向服务器发送命令或从服务器接收回复时发生I/O错误
     * @throws FTPConnectionClosedException 如果FTP服务器由于客户端空闲或其他原因导致发送FTP回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @see FTPClient#_openDataConnection_()
     */
    protected override func _openDataConnection_(command: String, arg: ?String): ?StreamingSocket {
        let socket = super._openDataConnection_(command, arg)
        if (dataWithTls) {
            if (let Some(socket) <- socket) {
                let s = TlsSocket.client(socket, session: None, clientConfig: tlsClientConfig)
                s.handshake()
                return s
            }
        }
        return socket
    }

    /**
     * 执行SSL/TLS协商，用于建立安全的控制连接。
     * 从底层普通套接字获取SSL套接字并启动握手处理。
     *
     * @throws TlsException 当握手已经开始或者已经结束，或当握手阶段出现系统错误
     */
    protected func sslNegotiation(): Unit {
        plainSocket = _socket_
        let socket = TlsSocket.client(_socket_.getOrThrow(), session: None, clientConfig: tlsClientConfig)
        socket.handshake()
        _socket_ = socket
        _controlInput_ = CRLFLineReader(StringReader<StreamingSocket>(socket))
        _controlOutput_ = StringWriter(socket)
    }
}
