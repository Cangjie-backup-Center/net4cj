package hnu.commons.net.smtp

public open class SMTPSClient <: SMTPClient {
    private static let DEFAULT_PROTOCOL = "TLS"
    private let isImplicit: Bool
    private let protocol: String
    private var context: SSLContext
    private var suites: Array<String>
    private var protocols: Array<String>
    private var trustManager: TrustManager
    private var keyManager: KeyManager
    private var hostnameVerifier: HostnameVerifier
    private var tlsEndpointChecking: Bool

    public SMTPSClient() {
        this("TLS", false)
    }

    public init(implicit: Bool) {
        this("TLS", implicit)
    }

    public init(proto: String) {
        this(proto, false)
    }

    public init(proto: String, implicit: Bool) {
        this.protocol = proto
        this.isImplicit = implicit
    }

    public init(proto: String, implicit: Bool, encoding: String) {
        super(encoding)
        this.protocol = proto
        this.isImplicit = implicit
    }

    public init(implicit: Bool, ctx: SSLContext) {
        this.isImplicit = implicit
        this.context = ctx
        this.protocol = "TLS"
    }

    public init(context: SSLContext) {
        this(false, context)
    }

    protected void _connectAction_() throws IOException {
        if (this.isImplicit) {
            this.applySocketAttributes();
            this.performSSLNegotiation();
        }

        super._connectAction_();
    }

    private void initSSLContext() throws IOException {
        if (this.context == null) {
            this.context = SSLContextUtils.createSSLContext(this.protocol, this.getKeyManager(), this.getTrustManager());
        }

    }

    private void performSSLNegotiation() throws IOException {
        this.initSSLContext();
        SSLSocketFactory ssf = this.context.getSocketFactory();
        String host = this._hostname_ != null ? this._hostname_ : this.getRemoteAddress().getHostAddress();
        int port = this.getRemotePort();
        SSLSocket socket = (SSLSocket)ssf.createSocket(this._socket_, host, port, true);
        socket.setEnableSessionCreation(true);
        socket.setUseClientMode(true);
        if (this.tlsEndpointChecking) {
            SSLSocketUtils.enableEndpointNameVerification(socket);
        }

        if (this.protocols != null) {
            socket.setEnabledProtocols(this.protocols);
        }

        if (this.suites != null) {
            socket.setEnabledCipherSuites(this.suites);
        }

        socket.startHandshake();
        this._socket_ = socket;
        this._input_ = socket.getInputStream();
        this._output_ = socket.getOutputStream();
        this.reader = new CRLFLineReader(new InputStreamReader(this._input_, this.encoding));
        this.writer = new BufferedWriter(new OutputStreamWriter(this._output_, this.encoding));
        if (this.hostnameVerifier != null && !this.hostnameVerifier.verify(host, socket.getSession())) {
            throw new SSLHandshakeException("Hostname doesn't match certificate");
        }
    }

    public KeyManager getKeyManager() {
        return this.keyManager;
    }

    public void setKeyManager(KeyManager newKeyManager) {
        this.keyManager = newKeyManager;
    }

    public void setEnabledCipherSuites(String[] cipherSuites) {
        this.suites = (String[])cipherSuites.clone();
    }

    public String[] getEnabledCipherSuites() {
        return this._socket_ instanceof SSLSocket ? ((SSLSocket)this._socket_).getEnabledCipherSuites() : null;
    }

    public void setEnabledProtocols(String[] protocolVersions) {
        this.protocols = (String[])protocolVersions.clone();
    }

    public String[] getEnabledProtocols() {
        return this._socket_ instanceof SSLSocket ? ((SSLSocket)this._socket_).getEnabledProtocols() : null;
    }

    public boolean execTLS() throws IOException {
        if (!SMTPReply.isPositiveCompletion(this.sendCommand("STARTTLS"))) {
            return false;
        } else {
            this.performSSLNegotiation();
            return true;
        }
    }

    public TrustManager getTrustManager() {
        return this.trustManager;
    }

    public void setTrustManager(TrustManager newTrustManager) {
        this.trustManager = newTrustManager;
    }

    public HostnameVerifier getHostnameVerifier() {
        return this.hostnameVerifier;
    }

    public void setHostnameVerifier(HostnameVerifier newHostnameVerifier) {
        this.hostnameVerifier = newHostnameVerifier;
    }

    public boolean isEndpointCheckingEnabled() {
        return this.tlsEndpointChecking;
    }

    public void setEndpointCheckingEnabled(boolean enable) {
        this.tlsEndpointChecking = enable;
    }
}
