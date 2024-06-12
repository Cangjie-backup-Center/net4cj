package hnu.commons.net.pop3

import hnu.commons.net.io.CRLFLineReader
from net import tls.TlsClientConfig
from net import tls.TlsSocket
from net import tls.CertificateVerifyMode

public open class POP3SClient <: POP3Client {
    private static let DEFAULT_POP3S_PORT: UInt16 = 995

    /** Default secure socket protocol name, like TLS */
    private static let DEFAULT_PROTOCOL = "TLS"

    /** The security mode. True - Implicit Mode / False - Explicit Mode. */
    private var isImplicit: Bool
    /** The secure socket protocol to be used, like SSL/TLS. */
    private var protocol: String
    /** The client tls config. */
    private var tlsClientConfig = TlsClientConfig()

    /** 数据连接是否使用TLS */
    private var dataWithTls = false

    /**
     * Constructor for POP3SClient, using {@link #DEFAULT_PROTOCOL} i.e. TLS Sets security mode to explicit.
     */
    public init() {
        this(DEFAULT_PROTOCOL, false)
    }

    /**
     * Constructor for POP3SClient, using {@link #DEFAULT_PROTOCOL} i.e. TLS
     *
     * @param implicit The security mode, {@code true} for implicit, {@code false} for explicit
     */
    public init(implicit: Bool) {
        this(DEFAULT_PROTOCOL, implicit)
    }

    /**
     * Constructor for POP3SClient, using {@link #DEFAULT_PROTOCOL} i.e. TLS
     *
     * @param implicit The security mode, {@code true} for implicit, {@code false} for explicit
     * @param ctx      A pre-configured SSL Context.
     */
    public init(implicit: Bool, ctx: TlsClientConfig) {
        this(DEFAULT_PROTOCOL, implicit, ctx)
    }

    /**
     * Constructor for POP3SClient, using {@link #DEFAULT_PROTOCOL} - TLS - and isImplicit = false
     *
     * @param context A pre-configured SSL Context.
     * @see #POP3SClient(boolean, SSLContext)
     */
    public init(context: TlsClientConfig) {
        this(false, context)
    }

    /**
     * Constructor for POP3SClient. Sets security mode to explicit.
     *
     * @param proto the protocol.
     */
    public init(proto: String) {
        this(proto, false)
    }

    /**
     * Constructor for POP3SClient.
     *
     * @param proto    the protocol.
     * @param implicit The security mode, {@code true} for implicit, {@code false} for explicit
     */
    public init(proto: String, implicit: Bool) {
        this(proto, implicit, None)
    }

    /**
     * Constructor for POP3SClient. Sets the default port to {@link #DEFAULT_POP3S_PORT} - 995 - if using implicit mode
     *
     * @param proto    the protocol.
     * @param implicit The security mode, {@code true} for implicit, {@code false} for explicit
     * @param ctx      the context to be used
     */
    public init(proto: String, implicit: Bool, ctx: ?TlsClientConfig) {
        protocol = proto
        isImplicit = implicit
        tlsClientConfig = ctx.getOrThrow()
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
     * Because there are so many connect() methods, the _connectAction_() method is provided as a means of performing some action immediately after establishing
     * a connection, rather than reimplementing all the connect() methods.
     *
     * @throws IOException If it is thrown by _connectAction_().
     * @see org.apache.commons.net.SocketClient#_connectAction_()
     */
    protected override func _connectAction_(): Unit {
        // Implicit mode.
        if (isImplicit) {
            applySocketAttributes()
            performSSLNegotiation()
        }
        super._connectAction_()
        // Explicit mode - don't do anything. The user calls execTLS()
    }

    /**
     * The TLS command execution.
     *
     * @throws SSLException If the server reply code is not positive.
     * @throws IOException  If an I/O error occurs while sending the command or performing the negotiation.
     * @return TRUE if the command and negotiation succeeded.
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
     * SSL/TLS negotiation. Acquires an SSL socket of a connection and carries out handshake processing.
     *
     * @throws IOException If server negotiation fails.
     */
    private func performSSLNegotiation(): Unit {
        let socket = TlsSocket.client(_socket_.getOrThrow(), session: None, clientConfig: tlsClientConfig)
        socket.handshake()
        _socket_ = socket
        reader = CRLFLineReader(StringReader<StreamingSocket>(socket))
        writer = StringWriter(socket)
    }
}
