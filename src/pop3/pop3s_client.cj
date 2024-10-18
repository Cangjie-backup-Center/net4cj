package commonsNet.pop3

import commonsNet.io.CRLFLineReader
import net.tls.TlsClientConfig
import net.tls.TlsSocket
import net.tls.CertificateVerifyMode
import std.io.StringReader
import std.io.StringWriter
import std.net.StreamingSocket


/**
* POP3S 客户端类。
*/
public open class POP3SClient <: POP3Client {
    private static let DEFAULT_POP3S_PORT: UInt16 = 995

    /** 默认的安全套接字协议名称，如TLS */
    private static let DEFAULT_PROTOCOL = "TLS"

    /** 安全模式:true - 隐式模式/ flase - 显式模式 */
    private var isImplicit: Bool
    /** 要使用的安全套接字协议，如SSL/TLS */
    private var protocol: String
    /**客户端tls配置 */
    private var tlsClientConfig = TlsClientConfig()

    /** 数据连接是否使用TLS */
    private var dataWithTls = false

    /**
     * POP3SClient的构造函数，使用 DEFAULT_PROTOCOL
     */
    public init() {
        this(DEFAULT_PROTOCOL, false)
    }

    /**
     * POP3SClient的构造函数，使用 DEFAULT_PROTOCOL
     *
     * @param implicit 安全模式: true 表示隐式，false 表示显式
     */
    public init(implicit: Bool) {
        this(DEFAULT_PROTOCOL, implicit)
    }

    /**
     * POP3SClient的构造函数，使用 DEFAULT_PROTOCOL
     *
     * @param implicit 安全模式: true 表示隐式，false 表示显式
     * @param ctx      预先配置的SSL上下文
     */
    public init(implicit: Bool, ctx: TlsClientConfig) {
        this(DEFAULT_PROTOCOL, implicit, ctx)
    }

    /**
     * POP3SClient的构造函数，使用 DEFAULT_PROTOCOL, 并且显式模式
     *
     * @param context 预先配置的SSL上下文
     * 
     */
    public init(context: TlsClientConfig) {
        this(false, context)
    }

    /**
     * POP3SClient的构造函数。将安全模式设置为显式
     *
     * @param proto 协议
     */
    public init(proto: String) {
        this(proto, false)
    }

    /**
     * POP3SClient的构造函数
     *
     * @param proto    协议
     * @param implicit 安全模式: true 表示隐式，false 表示显式
     */
    public init(proto: String, implicit: Bool) {
        this(proto, implicit, None)
    }

    /**
     * POP3SClient的构造函数。如果使用隐式模式，则将默认端口设置为default_POP3S_port：995
     *
     * @param proto    协议
     * @param implicit 安全模式: true 表示隐式，false 表示显式
     * @param ctx      the context to be used
     */
    public init(proto: String, implicit: Bool, ctx: ?TlsClientConfig) {
        protocol = proto
        isImplicit = implicit
        if (ctx.isSome()) {
            tlsClientConfig = ctx.getOrThrow()
        }
        if (isImplicit) {
            _defaultPort_ = DEFAULT_PORT
            dataWithTls = true
        }
    }

    public func setTlsConfig(config: TlsClientConfig) {
        tlsClientConfig = config
    }

    public func setVerifyMode(verifyMode: CertificateVerifyMode) {
        tlsClientConfig.verifyMode = verifyMode
    }

    /**
     * 因为有太多的connect方法，所以提供_connectAction_方法是为了在建立连接后立即执行一些操作，而不是重新实现所有的connect方法。
     *
     * @throws IOException 如果它是由_connectAction_（）引发的
     * 
     */
    protected override func _connectAction_(): Unit {
        // 隐式模式
        if (isImplicit) {
            performSSLNegotiation()
        }
        super._connectAction_()
        // 隐式模式 - 什么都不要做。用户调用execTLS（）
    }

    /**
     * TLS命令执行
     *
     * @throws SSLException 如果服务器回复代码不是POP3Reply.OK
     * @throws IOException  如果在发送命令或执行协商时发生I/O错误
     * @return TRUE 如果命令和协商成功
     */
    public func execTLS(): Bool {
        if (sendCommand("STLS") != POP3Reply.OK) {
            return false
            // throw new SSLException(getReplyString())
        }
        performSSLNegotiation()
        return true
    }

    /**
     * SSL/TLS协商：获取连接的SSL套接字并执行握手处理。
     *
     * @throws IOException 如果服务器协商失败
     */
    private func performSSLNegotiation(): Unit {
        let socket = TlsSocket.client(_socket_.getOrThrow(), session: None, clientConfig: tlsClientConfig)
        socket.handshake()
        _socket_ = socket
        reader = StringReader<StreamingSocket>(socket)
        writer = StringWriter(socket)
    }
}
