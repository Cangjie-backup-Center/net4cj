package hnu.commons.net

import hnu.commons.net.util.SocketFactory
import hnu.commons.net.util.ServerSocketFactory
import hnu.commons.net.util.DEFAULT_SERVER_SOCKET_FACTORY
from std import time.Duration
from std import io.InputStream
from std import io.OutputStream
from std import io.IOStream
from std import io.IOException

/**
 * The SocketClient provides the basic operations that are required of client objects accessing sockets. It is meant to be subclassed to avoid having to rewrite
 * the same code over and over again to open a socket, close a socket, set timeouts, etc. Of special note is the {@link #setSocketFactory setSocketFactory }
 * method, which allows you to control the type of Socket the SocketClient creates for initiating network connections. This is especially useful for adding SSL
 * or proxy support as well as better support for applets. For example, you could create a {@link javax.net.SocketFactory} that requests browser security
 * capabilities before creating a socket. All classes derived from SocketClient should use the {@link #_socketFactory_ _socketFactory_ } member variable to
 * create Socket and ServerSocket instances rather than instantiating them by directly invoking a constructor. By honoring this contract you guarantee that a
 * user will always be able to provide his own Socket implementations by substituting his own SocketFactory.
 *
 * @see SocketFactory
 */
public abstract class SocketClient {
    /**
     * The end of line character sequence used by most IETF protocols. That is a carriage return followed by a newline: "\r\n"
     */
    public static let NETASCII_EOL: String = "\r\n"

    /** The default SocketFactory shared by all SocketClient instances. */
    private static let DEFAULT_SOCKET_FACTORY: SocketFactory = DefalutSocketFactory.DEFAULT

    /** The socket's connect timeout (0 = infinite timeout) */
    private static let DEFAULT_CONNECT_TIMEOUT: Duration = Duration.millisecond * 60000

    /** The timeout to use after opening a socket. */
    protected var _timeout_: Int64

    /** The socket used for the connection. */
    protected var _socket_: ?StreamingSocket

    protected var _input_: ?InputStream = None

    protected var _output_: ?OutputStream = None

    /** The hostname used for the connection (null = no hostname supplied). */
    protected var _hostname_: ?String

    /** The remote socket address used for the connection. */
    protected var _remoteSocketAddress_: ?SocketAddress

    /** The default port the client should connect to. */
    protected var _defaultPort_: UInt16

    /** The socket's SocketFactory. */
    protected var _socketFactory_: SocketFactory

    protected var _serverSocketFactory_: ServerSocketFactory

    /**
     * Defaults to {@link #DEFAULT_CONNECT_TIMEOUT}.
     */
    protected var _connectTimeout_: Duration = DEFAULT_CONNECT_TIMEOUT

    /**
     * A ProtocolCommandSupport object used to manage the registering of ProtocolCommandListeners and the firing of ProtocolCommandEvents.
     */
    private var _commandSupport: ?ProtocolCommandSupport = None

    private var _sendBufferSize: Int64
    private var _receiveBufferSize: Int64

    private var _connector: (SocketAddress, ?SocketAddress) -> StreamingSocket = {
        address, localAddress =>
        let socket = TcpSocket(address, localAddress: localAddress)
        socket.connect()
        return socket
    }

    /**
     * Default constructor for SocketClient. Initializes _socket_ to null, _timeout_ to 0, _defaultPort to 0,
     * and _socketFactory_ to a shared instance of DEFAULT_SOCKET_FACTORY.
     */
    public init() {
        _socket_ = None
        _hostname_ = None
        _timeout_ = 0
        _defaultPort_ = 0
        _socketFactory_ = DEFAULT_SOCKET_FACTORY
        _serverSocketFactory_ = DEFAULT_SERVER_SOCKET_FACTORY
        _remoteSocketAddress_ = None

        _sendBufferSize = -1
        _receiveBufferSize = -1
    }

    /**
     * The remote address to which the client is connected. Delegates to {@link Socket#remoteAddress}
     */
    public prop remoteAddress: SocketAddress {
        get() {
            _socket_.getOrThrow().remoteAddress
        }
    }
    /**
     * @return The remote address to which the client is connected. Delegates to {@link Socket#getInetAddress()}
     * @throws NullPointerException if the socket is not currently open
     */
    public func getRemoteAddress() {
        return _socket_.getOrThrow().remoteAddress
    }

    /**
     * The port number of the remote host to which the client is connected. Delegates to {@link Socket#remotePort}
     */
    public prop remotePort: UInt16 {
        get() {
            _socket_.getOrThrow().remoteAddress.port
        }
    }

    /**
     * Returns the port number of the remote host to which the client is connected. Delegates to {@link Socket#getPort()}
     *
     * @return The port number of the remote host to which the client is connected.
     * @throws NullPointerException if the socket is not currently open
     */
    public func getRemotePort() {
        return _socket_.getOrThrow().remoteAddress.port
    }

    /**
     * the local address to which the client's socket is bound. Delegates to {@link Socket#getLocalAddress()}
     *
     * @return The local address to which the client's socket is bound.
     * @throws NullPointerException if the socket is not currently open
     */
    public prop localAddress: SocketAddress {
        get() {
            _socket_.getOrThrow().localAddress
        }
    }

    /**
     * Returns the local address to which the client's socket is bound. Delegates to {@link Socket#getLocalAddress()}
     *
     * @return The local address to which the client's socket is bound.
     * @throws NullPointerException if the socket is not currently open
     */
    public func getLocalAddress() {
        return _socket_.getOrThrow().localAddress
    }

    public mut prop defaultPort: UInt16 {
        get() {
            this._defaultPort_
        }
        set(value) {
            this._defaultPort_ = value
        }
    }
    /**
     * Returns the current value of the default port (stored in {@link #_defaultPort_ _defaultPort_ }).
     *
     * @return The current value of the default port.
     */
    public func getDefaultPort() {
        return _defaultPort_
    }
    /**
     * Sets the default port the SocketClient should connect to when a port is not specified. The {@link #_defaultPort_ _defaultPort_ } variable stores this
     * value. If never set, the default port is equal to zero.
     *
     * @param port The default port to set.
     */
    public func setDefaultPort(port: UInt16) {
        _defaultPort_ = port
    }

    /**
     * The connection timeout in milliseconds, which will be passed to the {@link Socket} object's connect() method.
     */
    public mut prop connectTimeout: Duration {
        get() {
            this._connectTimeout_
        }
        set(value) {
            this._connectTimeout_ = value
        }
    }
    /**
     * Gets the underlying socket connection timeout.
     *
     * @return timeout
     */
    public func getConnectTimeout() {
        return this._connectTimeout_
    }
    /**
     * Sets the connection timeout in milliseconds, which will be passed to the {@link Socket} object's connect() method.
     *
     * @param connectTimeout The connection timeout to use (in ms)
     */
    public func setConnectTimeout(connectTimeout: Duration) {
        this._connectTimeout_ = connectTimeout
    }

    /** readTimeout */
    public mut prop readTimeout: ?Duration {
        get() {
            this._socket_.getOrThrow().readTimeout
        }
        set(value) {
            this._socket_.getOrThrow().readTimeout = value
        }
    }

    /** writeTimeout */
    public mut prop writeTimeout: ?Duration {
        get() {
            this._socket_.getOrThrow().writeTimeout
        }
        set(value) {
            this._socket_.getOrThrow().writeTimeout = value
        }
    }

    /** SO_RCVBUF */
    public mut prop receiveBufferSize: Int64 {
        get() {
            return this._receiveBufferSize
        }
        set(value) {
            this._receiveBufferSize = value
        }
    }
    /**
     * Gets the current receivedBuffer size
     *
     * @return the size, or -1 if not initialized
     */
    protected func getReceiveBufferSize() {
        return this._receiveBufferSize
    }
    /**
     * Sets the underlying socket receive buffer size.
     *
     * @param size The size of the buffer in bytes.
     * @throws SocketException never (but subclasses may wish to do so)
     */
    public func setReceiveBufferSize(size: Int64) {
        this._receiveBufferSize = size
    }

    /** SO_SNDBUF */
    public mut prop sendBufferSize: Int64 {
        get() {
            return this._sendBufferSize
        }
        set(value) {
            this._sendBufferSize = value
        }
    }
    /**
     * Sets the underlying socket send buffer size.
     *
     * @param size The size of the buffer in bytes.
     * @throws SocketException never thrown, but subclasses might want to do so
     * @since 2.0
     */
    public func setSendBufferSize(size: Int64) {
        this._sendBufferSize = size
    }

    /**
     * Gets the current sendBuffer size
     *
     * @return the size, or -1 if not initialized
     */
    protected func getSendBufferSize() {
        return this._sendBufferSize
    }

    /**
     * Subclasses can override this if they need to provide their own instance field for backwards compatibility.
     *
     * @return the CommandSupport instance, may be {@code null}
     */
    protected open func getCommandSupport(): ?ProtocolCommandSupport {
        return this._commandSupport
    }

    /**
     * Returns true if the socket is not None.
     *
     * @return True if the socket is not None, false otherwise.
     */
    public func isConnected(): Bool { // TODO is connected?
        return this._socket_.isSome()
    }

    public func setSocketFactory(socketFactory: ?SocketFactory): Unit {
        this._socketFactory_ = socketFactory ?? DEFAULT_SOCKET_FACTORY
    }

    public func setServerSocketFactory(serverSocketFactory: ?ServerSocketFactory): Unit {
        this._serverSocketFactory_ = serverSocketFactory ?? DEFAULT_SERVER_SOCKET_FACTORY
    }

    /**
     * Applies socket attributes.
     */
    public func applySocketAttributes(): Unit {
        if (this._timeout_ > 0) {
            this._socket_.getOrThrow().readTimeout = Duration.millisecond * this._timeout_
            this._socket_.getOrThrow().writeTimeout = Duration.millisecond * this._timeout_
        }
    }

    /**
     * Opens a Socket connected to a remote host at the current default port and originating from the current host at a system assigned port.
     *
     * @param address The address of the remote host.
     */
    public open func connect(address: String): Unit {
        connect(address, this._defaultPort_)
    }

    /**
     * Opens a Socket connected to a remote host at the specified port and originating from the current host at a system assigned port.
     *
     * @param address  The address of the remote host.
     * @param port     The port to connect to on the remote host.
     */
    public open func connect(address: String, port: UInt16): Unit {
        connect(address, port, localAddress: None)
    }

    /**
     * Opens a Socket connected to a remote host at the specified port and originating from the specified local address and port.
     *
     * @param address  The address of the remote host.
     * @param port     The port to connect to on the remote host.
     * @param localAddress The local address to use.
     */
    public open func connect(address: String, port: UInt16, localAddress!: Option<SocketAddress>): Unit {
        if (let Some(sa) <- SocketAddress.resolve(address, port)) {
            _hostname_ = address
            _connect(sa, localAddress: localAddress)
        } else {
            throw SocketException("resolve address faild.")
        }
    }

    /**
     * Opens a Socket connected to a remote host and originating from the current host at a system assigned port.
     *
     * @param address The remote address.
     */
    public open func connect(address: SocketAddress): Unit {
        connect(address, localAddress: None)
    }

    /**
     * Opens a Socket connected to a remote host at the specified port and originating from the specified local address and port.
     *
     * @param address  The address of the remote host.
     * @param localAddress The local address to use.
     */
    public open func connect(address: SocketAddress, localAddress!: Option<SocketAddress>): Unit {
        _hostname_ = None
        _connect(address, localAddress: localAddress)
    }

    /**
     * Adds a ProtocolCommandListener.
     *
     * @param listener The ProtocolCommandListener to add.
     */
    public func addProtocolCommandListener(listener: ProtocolCommandListener): Unit {
        this.getCommandSupport()?.addProtocolCommandListener(listener)
    }

    /**
     * Removes a ProtocolCommandListener.
     *
     * @param listener The ProtocolCommandListener to remove.
     */
    public func removeProtocolCommandListener(listener: ProtocolCommandListener): Unit {
        this.getCommandSupport()?.removeProtocolCommandListener(listener)
    }

    /**
     * If there are any listeners, send them the command details.
     *
     * @param command the command name
     * @param message the complete message, including command name
     */
    protected func fireCommandSent(command: String, message: String) {
        if (let Some(cs) <- getCommandSupport()) {
            if (cs.listenerCount > 0) {
                cs.fireCommandSent(command, message)
            }
        }
    }

    /**
     * If there are any listeners, send them the reply details.
     *
     * @param replyCode the code extracted from the reply
     * @param reply     the full reply text
     */
    protected open func fireReplyReceived(replyCode: Int64, message: String) {
        if (let Some(cs) <- getCommandSupport()) {
            if (cs.listenerCount > 0) {
                cs.fireReplyReceived(replyCode, message)
            }
        }
    }

    /**
     * Disconnects the socket connection. You should call this method after you've finished using the class instance and also before you call {@link #connect
     * connect() } again. _socket_ is set to None.
     */
    public open func disconnect(): Unit {
        this._socket_?.close()
        _socket_ = None
        _input_ = None
        _output_ = None
        _hostname_ = None
    }

    /**
     * Verifies that the remote end of the given socket is connected to the same host that the SocketClient is currently connected to. This is useful for
     * doing a quick security check when a client needs to accept a connection from a server, such as an FTP data connection or a BSD R command standard error
     * stream.
     *
     * @param socket the item to check against
     * @return True if the remote hosts are the same, false if not.
     */
    public func verifyRemote(socket: StreamingSocket) {
        return socket.remoteAddress.hostAddress == this.remoteAddress.hostAddress
    }

    /**
     * Create the CommandSupport instance if required
     */
    public func createCommandSupport() {
        this._commandSupport = ProtocolCommandSupport(this)
    }

    /**
     * Because there are so many connect() methods, the _connectAction_() method is provided as a means of performing some action immediately after establishing
     * a connection, rather than reimplementing all the connect() methods. The last action performed by every connect() method after opening a socket is to
     * call this method.
     * <p>
     * Subclasses overriding this method should start by calling <code> super._connectAction_() </code> first to ensure the initialization of the aforementioned
     * protected variables.
     */
    protected open func _connectAction_() {
        applySocketAttributes();
    }

    // helper method to allow code to be shared with connect(String,...) methods
    private func _connect(address: SocketAddress, localAddress!: Option<SocketAddress>) {
        this._remoteSocketAddress_ = address

        this._socket_ = this._socketFactory_.createSocket(address, localAddress: localAddress)

        match (this._socket_) {
            case Some(socket: TcpSocket) =>
                if (sendBufferSize != -1) {
                    socket.sendBufferSize = sendBufferSize
                }
                if (receiveBufferSize != -1) {
                    socket.receiveBufferSize = receiveBufferSize
                }
                socket.connect(timeout: this.connectTimeout)

            case Some(socket: UnixSocket) =>
                if (sendBufferSize != -1) {
                    socket.sendBufferSize = sendBufferSize
                }
                if (receiveBufferSize != -1) {
                    socket.receiveBufferSize = receiveBufferSize
                }
                socket.connect(timeout: this.connectTimeout)

            case Some(socket) => throw IOException("unsupported socket ${socket}")
            case None => this._socket_.getOrThrow()
        }

        this._input_ = this._socket_ ?? None
        this._output_ = this._socket_ ?? None
        _connectAction_()
    }
}
