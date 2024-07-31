package hnu.commons.net.smtp

from net import tls.TlsClientConfig
from net import tls.TlsServerConfig
from net import tls.CertificateVerifyMode
from net import tls.TlsSocket
from net import tls.TlsException
/**
 * SMTPSClient类为SMTPClient提供TLS连接加密。\n
 * 如果选择隐式模式（不是默认模式），TLS协商将在连接建立后立即开始。在显式模式（默认）下，当用户调用execTLS()并且服务器接受命令时，开始TLS协商。
 *
 * <pre>
 * //Implicit usage:
 *  let c = SMTPSClient(true)
 *  c.connect("127.0.0.1", 465)
 *
 * //Explicit usage:
 *  let c = IMAPSClient()
 *  c.connect("127.0.0.1", 25)
 *  if (c.execTLS()) { /rest of the commands here/ }
 * </pre>
 *
 */
public open class SMTPSClient <: SMTPClient {

    /** 默认的IMAP over SSL端口。 */
    public static let DEFAULT_IMAPS_PORT = 993u16;

    /** 安全模式。true-隐式模式/false-显式模式。 */
    private let isImplicit: Bool

    /** 客户端tls配置。 */
    private var tlsClientConfig = TlsClientConfig()

    /**
     * IMAPSClient的构造函数。将安全模式设置为显式（isImplicit=false）。
     */
    public init() {
        this(false)
    }

    /**
     *  IMAPSClient的构造函数。
     *
     * @param implicit 安全模式 (true-隐式模式/false-显式模式).
     */
    public init(isImplicit: Bool) {
        this(None, isImplicit)
    }

    /**
     *  IMAPSClient的构造函数。
     *
     * @param tlsConfig TLS客户端配置
     */
    public init(tlsConfig: TlsClientConfig) {
        this(tlsConfig, false)
    }

    /**
     *  IMAPSClient的构造函数。
     *
     * @param tlsConfig TLS客户端配置
     * @param implicit 安全模式 (true-隐式模式/false-显式模式).
     */
    public init(tlsConfig: ?TlsClientConfig, isImplicit: Bool) {
        if (let Some(tlsConfig) <- tlsConfig) {
            this.tlsClientConfig = tlsConfig
        }

        this.isImplicit = isImplicit
        _defaultPort_ = DEFAULT_IMAPS_PORT
    }

    /** 
     * 设置TLS客户端配置
     *
     * @param config 新的TLS客户端配置
     */
    public func setTlsConfig(config: TlsClientConfig) {
        tlsClientConfig = config
    }

    /** 
     * 设置证书认证模式
     *
     * @param verifyMode 新的证书认证模式
     */
    public func setVerifyMode(verifyMode: CertificateVerifyMode) {
        tlsClientConfig.verifyMode = verifyMode
    }

    protected override func _connectAction_() {
        // Implicit mode.
        if (isImplicit) {
            applySocketAttributes()
            performSSLNegotiation()
        }
        super._connectAction_()
        // Explicit mode - don't do anything. The user calls execTLS()
    }

    /**
     * TLS协商。获取连接的SSL套接字并执行握手处理。
     */
    private func performSSLNegotiation() {
        let socket = TlsSocket.client(_socket_.getOrThrow(), session: None, clientConfig: tlsClientConfig)
        socket.handshake()
        _socket_ = socket
        reader = StringReader(_socket_.getOrThrow())
        writer = StringWriter(_socket_.getOrThrow())
    }

    /**
     * 执行TLS命令。
     *
     * @return 如果命令和协商成功，则为true。
     */
    public func execTLS() {
        if (!SMTPReply.isPositiveCompletion(sendCommand("STARTTLS"))) {
            return false
            // throw new SSLException(getReplyString());
        }
        performSSLNegotiation()
        return true
    }
}
