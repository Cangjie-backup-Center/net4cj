package hnu.commons.net.ftp

from net import tls.TlsClientConfig
from net import tls.TlsServerConfig
from net import tls.CertificateVerifyMode
from net import tls.TlsSocket
from net import tls.TlsException
from encoding import base64.toBase64String

public class FTPSClient <: FTPClient {

    /** Default FTPS data port. */
    public static let DEFAULT_FTPS_DATA_PORT: UInt16 = 989

    /** Default FTPS port. */
    public static let DEFAULT_FTPS_PORT: UInt16 = 990

    /** The value that I can set in PROT command (C = Clear, P = Protected) */
    private static let PROT_COMMAND_VALUE = ["C", "E", "S", "P"]

    /** Default PROT Command */
    private static let DEFAULT_PROT = "C"

    /** Default secure socket protocol name, i.e. TLS */
    private static let DEFAULT_PROTOCOL = "TLS"

    /** The AUTH (Authentication/Security Mechanism) command. */
    private static let CMD_AUTH = "AUTH"

    /** The ADAT (Authentication/Security Data) command. */
    private static let CMD_ADAT = "ADAT"

    /** The PROT (Data Channel Protection Level) command. */
    private static let CMD_PROT = "PROT"

    /** The PBSZ (Protection Buffer Size) command. */
    private static let CMD_PBSZ = "PBSZ"

    /** The MIC (Integrity Protected Command) command. */
    private static let CMD_MIC = "MIC"

    /** The CONF (Confidentiality Protected Command) command. */
    private static let CMD_CONF = "CONF"

    /** The ENC (Privacy Protected Command) command. */
    private static let CMD_ENC = "ENC"

    /** The CCC (Clear Command Channel) command. */
    private static let CMD_CCC = "CCC"

    /** The security mode. (True - Implicit Mode / False - Explicit Mode) */
    private let isImplicit: Bool

    /** The AUTH Command value */
    private var auth = DEFAULT_PROTOCOL

    /** The context object. */
    // private SSLContext context

    /** The socket object. */
    private var plainSocket: ?StreamingSocket = None

    /** Controls whether a new SSL session may be established by this socket. Default true. */
    private var isCreation = true

    /** The use client mode flag. */
    private var isClientMode = true

    /** The need client auth flag. */
    private var isNeedClientAuth = false

    /** The want client auth flag. */
    private var isWantClientAuth = false

    /** The client tls config. */
    private var tlsClientConfig = TlsClientConfig()

    /** The cipher suites */
    // private String[] suites

    /** The protocol versions */
    // private String[] protocols

    /**
     * The FTPS {@link TrustManager} implementation, default validate only {@link TrustManagerUtils#getValidateServerCertificateTrustManager()}.
     */
    // private TrustManager trustManager = TrustManagerUtils.getValidateServerCertificateTrustManager();

    /** The {@link KeyManager}, default null (i.e. use system default). */
    // private KeyManager keyManager;

    /** The {@link HostnameVerifier} to use post-TLS, default null (i.e. no verification). */
    // private HostnameVerifier hostnameVerifier;

    /** Use Java 1.7+ HTTPS Endpoint Identification Algorithm. */
    // private boolean tlsEndpointChecking;

    /**
     * Constructor for FTPSClient, calls {@link #FTPSClient(boolean)}.
     *
     * Sets security mode to explicit (isImplicit = false)
     */
    public init() {
        this(false)
    }

    /**
     * Constructor for FTPSClient
     *
     * @param isImplicit The security mode (Implicit/Explicit).
     */
    public init(isImplicit: Bool) {
        this(None, isImplicit)
    }

    public init(tlsConfig: TlsClientConfig) {
        this(tlsConfig, false)
    }

    public init(tlsConfig: ?TlsClientConfig, isImplicit: Bool) {
        if (tlsConfig.isSome()) {
            this.tlsClientConfig = tlsConfig.getOrThrow()
        }
        this.isImplicit = isImplicit
        if (isImplicit) {
            setDefaultPort(DEFAULT_FTPS_PORT)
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
     * @throws IOException If there is any problem with establishing the connection.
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
     * Check the value that can be set in PROT Command value.
     *
     * @param prot Data Channel Protection Level.
     * @return True - A set point is right / False - A set point is not right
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
     * Closes the connection to the FTP server and restores connection parameters to the default values.
     * <p>
     * Calls {@code setSocketFactory(null)} and {@code setServerSocketFactory(null)} to reset the factories that may have been changed during the session, e.g.
     * by {@link #execPROT(String)}
     *
     * @throws IOException If an error occurs while disconnecting.
     */
    public override func disconnect() {
        super.disconnect()
        if (let Some(socket) <- plainSocket) {
            socket.close()
        }
        setSocketFactory(None)
        setServerSocketFactory(None)
    }

    /**
     * Send the ADAT command with the specified authentication data.
     *
     * @param data The data to send with the command.
     * @return server reply.
     * @throws IOException If an I/O error occurs while sending the command.
     */
    public func execADAT(data: ?Array<Byte>) {
        if (let Some(data) <- data) {
            return sendCommand(CMD_ADAT, toBase64String(data))
        }
        return sendCommand(CMD_ADAT)
    }

    /**
     * AUTH command.
     *
     * @throws SSLException If the server reply code equals neither "234" nor "334".
     * @throws IOException  If an I/O error occurs while either sending the command.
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
     * Send the AUTH command with the specified mechanism.
     *
     * @param mechanism The mechanism name to send with the command.
     * @return server reply.
     * @throws IOException If an I/O error occurs while sending the command.
     * @since 3.0
     */
    public func execAUTH(mechanism: String) {
        return sendCommand(CMD_AUTH, mechanism)
    }

    /**
     * Send the CCC command to the server. The CCC (Clear Command Channel) command causes the underlying {@link SSLSocket} instance to be assigned to a plain
     * {@link Socket} instances
     *
     * @return server reply.
     * @throws IOException If an I/O error occurs while sending the command.
     */
    public func execCCC() {
        let repCode = sendCommand(CMD_CCC)
        if (FTPReply.isPositiveCompletion(repCode)) {
            _socket_?.close()
            _socket_ = plainSocket
            _controlInput_ = CRLFLineReader(_socket_.getOrThrow())
            _controlOutput_ = StringWriter(_socket_.getOrThrow())
        }
        return repCode
    }

    /**
     * Send the CONF command with the specified data.
     *
     * @param data The data to send with the command.
     * @return server reply.
     * @throws IOException If an I/O error occurs while sending the command.
     */
    public func execCONF(data: ?Array<Byte>) {
        if (let Some(data) <- data) {
            return sendCommand(CMD_CONF, toBase64String(data))
        }
        return sendCommand(CMD_CONF, "") // perhaps "=" or just sendCommand(String)?
    }

    /**
     * Send the ENC command with the specified data.
     *
     * @param data The data to send with the command.
     * @return server reply.
     * @throws IOException If an I/O error occurs while sending the command.
     */
    public func execENC(data: ?Array<Byte>) {
        if (let Some(data) <- data) {
            return sendCommand(CMD_ENC, toBase64String(data))
        }
        return sendCommand(CMD_ENC, "") // perhaps "=" or just sendCommand(String)?
    }

    /**
     * Send the MIC command with the specified data.
     *
     * @param data The data to send with the command.
     * @return server reply.
     * @throws IOException If an I/O error occurs while sending the command.
     * @since 3.0
     */
    public func execMIC(data: ?Array<Byte>) {
        if (let Some(data) <- data) {
            return sendCommand(CMD_MIC, toBase64String(data))
        }
        return sendCommand(CMD_MIC, "") // perhaps "=" or just sendCommand(String)?
    }

    /**
     * PBSZ command. pbsz value: 0 to (2^32)-1 decimal integer.
     *
     * @param pbsz Protection Buffer Size.
     * @throws SSLException If the server reply code does not equal "200".
     * @throws IOException  If an I/O error occurs while sending the command.
     * @see #parsePBSZ(long)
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
     * PROT command.
     * <ul>
     * <li>C - Clear</li>
     * <li>S - Safe(SSL protocol only)</li>
     * <li>E - Confidential(SSL protocol only)</li>
     * <li>P - Private</li>
     * </ul>
     * <b>N.B.</b> the method calls {@link #setSocketFactory(javax.net.SocketFactory)} and {@link #setServerSocketFactory(javax.net.ServerSocketFactory)}
     *
     * @param prot Data Channel Protection Level, if {@code null}, use {@link #DEFAULT_PROT}.
     * @throws SSLException If the server reply code does not equal {@code 200}.
     * @throws IOException  If an I/O error occurs while sending the command.
     */
    public func execPROT(prot!: String = DEFAULT_PROT): Unit {
        if (!checkPROTValue(prot)) {
            throw IllegalArgumentException()
        }
        if (FTPReply.COMMAND_OK != sendCommand(CMD_PROT, prot)) {
            throw TlsException(getReplyString())
        }
        if (DEFAULT_PROT == prot) {
            setSocketFactory(None)
            setServerSocketFactory(None)
        } else {
            // setSocketFactory(FTPSSocketFactory(context))
            // setServerSocketFactory(FTPSServerSocketFactory(context))
            // initSslContext()
        }
    }

    /**
     * Extract the data from a reply with a prefix, e.g. PBSZ=1234 => 1234
     *
     * @param prefix the prefix to find
     * @param reply  where to find the prefix
     * @return the remainder of the string after the prefix, or None if the prefix was not present.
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
     * Return AUTH command use value.
     *
     * @return AUTH command use value.
     */
    public func getAuthValue() {
        return this.auth
    }

    /**
     * Returns a socket of the data connection. Wrapped as an {@link SSLSocket}, which carries out handshake processing.
     *
     * @param command The textual representation of the FTP command to send.
     * @param arg     The arguments to the FTP command. If this parameter is set to null, then the command is sent with no arguments.
     * @return corresponding to the established data connection. Null is returned if an FTP protocol error is reported at any point during the establishment and
     *         initialization of the connection.
     * @throws IOException If there is any problem with the connection.
     * @see FTPClient#_openDataConnection_(int, String)
     */
    protected override func _openDataConnection_(command: String, arg: ?String): ?StreamingSocket {
        let socket = super._openDataConnection_(command, arg)
        _prepareDataSocket_(socket)
        if (let Some(socket) <- socket) {
            let s = TlsSocket.client(socket, session: None, clientConfig: tlsClientConfig)
            s.handshake()
            return s
        }
        return socket
    }

    /**
     * Performs any custom initialization for a newly created SSLSocket (before the SSL handshake happens). Called by {@link #_openDataConnection_(int, String)}
     * immediately after creating the socket. The default implementation is a no-op
     *
     * @param socket the socket to set up
     * @throws IOException on error
     */
    protected open func _prepareDataSocket_(socket: ?StreamingSocket): Unit {
    }

    /**
     * SSL/TLS negotiation. Acquires an SSL socket of a control connection and carries out handshake processing.
     *
     * @throws IOException If server negotiation fails
     */
    protected func sslNegotiation(): Unit {
        plainSocket = _socket_
        // initSslContext()
        let socket = TlsSocket.client(_socket_.getOrThrow(), session: None, clientConfig: tlsClientConfig)
        socket.handshake()
        _socket_ = socket
        _controlInput_ = CRLFLineReader(socket)
        _controlOutput_ = StringWriter(socket)
    }
}
