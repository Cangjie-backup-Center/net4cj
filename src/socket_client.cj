package commonsNet

import std.io.InputStream
import std.io.OutputStream
import std.io.IOStream
import std.io.IOException
import std.net.StreamingSocket
import std.net.IPSocketAddress
import std.net.SocketException
import std.net.TcpSocket
import std.net.SocketAddress
import std.net.IPAddress

// type SocketCreator = (address: IPSocketAddress, localAddress: ?IPSocketAddress) -> (StreamingSocket, (timeout: ?Duration) -> Unit)

// let DEFAULT_SOCKET_CREATOR: SocketCreator = {
//     address, localAddress =>
//     let socket = TcpSocket(address, localAddress: localAddress)
//     return (socket, {timeout: ?Duration => socket.connect(timeout: timeout)})
// }

// type ServerSocketCreator = (bindAt: ?IPSocketAddress) -> ServerSocket

// let DEFAULT_SERVER_SOCKET_CREATOR: ServerSocketCreator = {
//     bindAt => return match (bindAt) {
//         case None => TcpServerSocket(bindAt: 0)
//         case Some(address) => TcpServerSocket(bindAt: address)
//     }
// }

/**
 * SocketClient类提供客户端对象访问套接字所需的基本操作。打开套接字、关闭套接字、设置超时等。
 */
public abstract class SocketClient {
    /**
     * 大多数IETF协议使用的换行符，CRLF
     */
    public static let NETASCII_EOL: String = "\r\n"

    /** 套接字的默认连接超时时间 */
    private static let DEFAULT_CONNECT_TIMEOUT: Duration = Duration.millisecond * 60000

    /** 连接使用的socket */
    protected var _socket_: ?StreamingSocket

    /** socket输入流 */
    protected var _input_: ?InputStream = None

    /** socket输出流 */
    protected var _output_: ?OutputStream = None

    /** 用于连接的主机名 */
    protected var _hostname_: ?String

    /** 用于连接的远程套接字地址。 */
    protected var _remoteSocketAddress_: ?SocketAddress

    /** 客户端应连接的默认端口。 */
    protected var _defaultPort_: UInt16

    protected var _socketFactory_: SocketFactory
    protected var _serverSocketFactory_: ServerSocketFactory

    // protected var sc = DEFAULT_SOCKET_CREATOR
    // protected var ssc = DEFAULT_SERVER_SOCKET_CREATOR

    /**
     * 连接超时时间
     */
    protected var _connectTimeout_: Duration = DEFAULT_CONNECT_TIMEOUT

    /**
     * ProtocolCommandSupport对象，用于管理ProtocolCommandListeners的注册和ProtocolCommandEvents的触发。
     */
    protected let _commandSupport: ProtocolCommandSupport

    /**
     * 默认构造函数
     */
    public init() {
        _socket_ = None
        _hostname_ = None
        _defaultPort_ = 0
        _socketFactory_ = DEFAULT_SOCKET_FACTORY
        _serverSocketFactory_ = DEFAULT_SERVER_SOCKET_FACTORY
        _remoteSocketAddress_ = None
        _commandSupport = ProtocolCommandSupport()
    }

    public mut prop readTimeout: ?Duration {
        get() {
            return _socket_.getOrThrow().readTimeout
        }
        set(value) {
            _socket_.getOrThrow().readTimeout = value
        }
    }

    public mut prop writeTimeout: ?Duration {
        get() {
            return _socket_.getOrThrow().writeTimeout
        }
        set(value) {
            _socket_.getOrThrow().writeTimeout = value
        }
    }

    /**
     * 客户端连接到的远程地址。委托给{@link StreamingSocket#remoteAddress}
     */
    public prop remoteAddress: IPAddress {
        get() {
            IPSocketAddress.parse(_socket_.getOrThrow().remoteAddress.toString()).address
        }
    }

    /**
     * @return 客户端连接到的远程地址。委托给{@link StreamingSocket#remoteAddress}
     */
    public func getRemoteAddress() {
        return remoteAddress
    }

    /**
     * 客户端连接到的远程主机的端口号
     */
    public prop remotePort: UInt16 {
        get() {
            IPSocketAddress.parse(_socket_.getOrThrow().remoteAddress.toString()).port
        }
    }

    /**
     * 客户端连接到的远程主机的端口号
     *
     * @return 客户端连接到的远程主机的端口号
     */
    public func getRemotePort() {
        return remotePort
    }

    /**
     * 客户端套接字绑定到的本地地址。委托给{@link StreamingSocket#localAddress}
     */
    public prop localAddress: IPAddress {
        get() {
            IPSocketAddress.parse(_socket_.getOrThrow().localAddress.toString()).address
        }
    }

    /**
     * 客户端套接字绑定到的本地地址。委托给{@link StreamingSocket#localAddress}
     *
     * @return 客户端套接字绑定到的本地地址
     */
    public func getLocalAddress() {
        return localAddress
    }

    /**
     * 客户端绑定到的本地端口号
     */
    public prop localPort: UInt16 {
        get() {
            IPSocketAddress.parse(_socket_.getOrThrow().localAddress.toString()).port
        }
    }

    /**
     * 客户端绑定到的本地端口号
     *
     * @return 客户端绑定到的本地端口号
     */
    public func getLocalPort() {
        return localPort
    }

    /** 客户端应连接的默认端口。 */
    public mut prop defaultPort: UInt16 {
        get() {
            this._defaultPort_
        }
        set(value) {
            this._defaultPort_ = value
        }
    }

    /**
     * 获取当前记录的默认端口号
     *
     * @return 当前记录的默认端口号
     */
    public func getDefaultPort() {
        return _defaultPort_
    }
    /**
     * 设置客户端应该连接的默认端口号
     *
     * @param port 默认端口号
     */
    public func setDefaultPort(port: UInt16) {
        _defaultPort_ = port
    }

    /**
     * 连接超时时间，将传递给socket对象的connect方法。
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
     * 获取连接超时时间
     *
     * @return timeout
     */
    public func getConnectTimeout() {
        return this._connectTimeout_
    }
    /**
     * 设置连接超时时间
     *
     * @param connectTimeout 连接超时时间
     */
    public func setConnectTimeout(connectTimeout: Duration) {
        this._connectTimeout_ = connectTimeout
    }

    /**
     * 如果套接字不是None，则返回true。
     *
     * @return 如果套接字不是None，则返回true。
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
     * 连接到远程主机
     *
     * @param address 远程主机地址
     */
    public open func connect(address: String): Unit {
        connect(address, this._defaultPort_)
    }

    /**
     * 连接到远程主机
     *
     * @param address  远程主机地址
     * @param port     远程主机端口
     */
    public open func connect(address: String, port: UInt16): Unit {
        connect(address, port, localAddress: None)
    }

    /**
     * 连接到远程主机
     *
     * @param address  远程主机地址
     * @param port     远程主机端口
     * @param localAddress 绑定的本地地址
     */
    public open func connect(address: String, port: UInt16, localAddress!: Option<SocketAddress>): Unit {
        let ips = IPAddress.resolve(address)
        if (!ips.isEmpty()) {
            _hostname_ = address
            _connect(IPSocketAddress(ips[0], port), localAddress: localAddress)
        } else {
            throw SocketException("resolve address faild.")
        }
    }

    /**
     * 连接到远程主机
     *
     * @param address 远端地址
     */
    public open func connect(address: SocketAddress): Unit {
        connect(address, localAddress: None)
    }

    /**
     * 连接到远程主机
     *
     * @param address  远端地址
     * @param localAddress 绑定的本地地址
     */
    public open func connect(address: SocketAddress, localAddress!: Option<SocketAddress>): Unit {
        _hostname_ = None
        _connect(address, localAddress: localAddress)
    }

    /**
     * 添加一个ProtocolCommandListener
     *
     * @param listener 要添加的ProtocolCommandListener
     */
    public func addProtocolCommandListener(listener: ProtocolCommandListener): Unit {
        this._commandSupport.addProtocolCommandListener(listener)
    }

    /**
     * 移除一个ProtocolCommandListener
     *
     * @param listener 要移除的ProtocolCommandListener
     */
    public func removeProtocolCommandListener(listener: ProtocolCommandListener): Unit {
        this._commandSupport.removeProtocolCommandListener(listener)
    }

    /**
     * 如果有任何监听器，则向他们发送命令的详细信息。
     *
     * @param command 命令名称
     * @param message 完整的消息，包含命令名称
     */
    protected func fireCommandSent(command: String, message: String) {
        if (_commandSupport.listenerCount > 0) {
            _commandSupport.fireCommandSent(command, message)
        }
    }

    /**
     * 如果有任何监听器，则向他们发送回复的详细信息。
     *
     * @param replyCode 从回复中提取的代码
     * @param reply     完整的回复文本
     */
    protected open func fireReplyReceived(replyCode: Int64, reply: String) {
        if (_commandSupport.listenerCount > 0) {
            _commandSupport.fireReplyReceived(replyCode, reply)
        }
    }

    /**
     * 端口socket连接。应该在完成使用后以及再次连接之前调用此方法。_socket_将设为None
     */
    public open func disconnect(): Unit {
        this._socket_?.close()
        _socket_ = None
        _input_ = None
        _output_ = None
        _hostname_ = None
    }

    /**
     * 验证给定套接字的远端是否为当前SocketClient连接的同一主机。这对于在客户端需要接受来自服务器的连接时进行快速安全检查非常有用，例如FTP数据连接或BSD R command标准错误流。
     *
     * @param socket 要检查的socket
     * @return 如果远程主机相同，则为true，否则为false。
     */
    public func verifyRemote(socket: StreamingSocket) {
        return IPSocketAddress.parse(socket.remoteAddress.toString()).address == this.remoteAddress
    }

    /**
     * 由于存在较多的connect方法，因此提供_connectAction_方法作为在建立连接后立即执行某些操作的手段，而不是重新实现所有connect方法。
     */
    protected open func _connectAction_() {
        this._input_ = this._socket_ ?? None
        this._output_ = this._socket_ ?? None
    }

    // helper method to allow code to be shared with connect(String,...) methods
    private func _connect(address: SocketAddress, localAddress!: Option<SocketAddress>) {
        this._remoteSocketAddress_ = address
        this._socket_ = this._socketFactory_.createSocket(address, localAddress: localAddress)
        match (this._socket_) {
            case Some(socket: TcpSocket) => socket.connect(timeout: connectTimeout)
            case _ => ()
        }
        _connectAction_()
    }
}
