package commonsNet.bsd

import std.io.InputStream
import std.io.OutputStream
import std.io.IOException
import std.net.StreamingSocket
import std.net.IPSocketAddress
import commonsNet.SocketClient

/**
 * RExecClient实现了在4.2BSD Unix中的rexec()功能。
 *
 * 此类可能仅用于连接到Unix系统，并且仅在rexecd守护进程配置为运行时使用，这在当今是罕见的，因为涉及到安全风险。
 * 但是，rexec（）对于在防火墙后面的网络上执行管理任务非常有用。\n
 *
 * 与net中其他几乎所有的client类一样，这个类派生自SocketClient，继承了它的connect方法。
 * 使用RExecClient的方法是首先连接到服务器，调用rexec()方法，然后获取连接的输入、输出以及可选的错误流。
 * 与远程命令的交互完全通过I/O流来控制。一旦处理完流，应该调用disconnect()来正确清理。\n
 *
 * 默认情况下，远程进程的标准输出和标准错误流通过同一连接传输，可从getInputStream()返回的输入流中读取。
 * 但是，可以告诉rexecd守护进程通过单独的连接返回标准错误流，该连接可从getErrorStream()返回的输入流中读取。
 * 通过将rexec()的布尔separateErrorStream参数设置为true，可以指定应为标准错误创建单独的连接。
 * 远程进程的标准输入可以通过getOutputSream()返回的输出流写入。\n
 */
public open class RExecClient <: SocketClient {
    protected static let NULL_CHAR = b'\0'

    /**
     * 默认的rexec端口。在BSD Unix中设置为512。
     */
    public static let RE_DEFAULT_PORT = 512u16

    private var remoteVerificationEnabled: Bool = false

    /**
     * 如果请求单独的错误流，<code>_errorStream_</code>将指向一个InputStream，从中可以读取远程进程的标准错误（在调用rexec()之后）。
     * 否则，<code>_errorStream_</code>将为None。
     */
    protected var _errorStream_: ?StreamingSocket = None

    /**
     * RExecClient 的默认构造器. 初始化默认端口为 <code> RE_DEFAULT_PORT </code>.
     */
    public init() {
        _defaultPort_ = RE_DEFAULT_PORT
    }

    // This can be overridden in local package to implement port range
    // limitations of rcmd and rlogin
    protected open func createErrorStream(): StreamingSocket {
        var socket = None<StreamingSocket>
        let _output_ = _socket_.getOrThrow()

        try (server = _serverSocketFactory_.createServerSocket(IPSocketAddress(localAddress, 0))) {
            server.bind()
            let port = IPSocketAddress.parse(server.localAddress.toString()).port
            _output_.write(port.toString().toArray()) // $NON-NLS-1$
            _output_.write(NULL_CHAR)
            _output_.flush()
            socket = server.accept()
        }

        if (remoteVerificationEnabled && !verifyRemote(socket.getOrThrow())) {
            socket.getOrThrow().close()
            throw IOException(
                "Security violation: unexpected connection attempt by " + socket.getOrThrow().remoteAddress.toString())
        }

        return socket.getOrThrow()
    }

    /**
     * 断开与服务器的连接，关闭所有相关的打开的套接字和流。
     */
    public override func disconnect() {
        _errorStream_?.close()
        _errorStream_ = None
        super.disconnect()
    }

    /**
     * 返回InputStream，如果从服务器请求单独的错误流，则可以从中读取远程进程的标准错误。否则，将返回None。只有在成功调用rexec()之后才会设置错误流。
     *
     * @return 如果从服务器请求单独的错误流，则返回可以从中读取远程进程的标准错误的InputStream。否则，将返回None。
     */
    public func getErrorStream(): ?InputStream {
        return _errorStream_ ?? None
    }

    /**
     * 返回InputStream，从中可以读取远程进程的标准输出。 只有在成功调用rexec()之后才会设置输入流。
     *
     * @return InputStream，可以从中读取远程进程的标准输出。
     */
    public func getInputStream(): ?InputStream {
        return _socket_ ?? None
    }

    /**
     * 返回OutputStream，通过它可以写入远程进程的标准输入。 只有在成功调用rexec()之后才会设置输出流。
     *
     * @return OutputStream，通过它可以编写远程进程的标准输入。
     */
    public func getOutputStream(): ?OutputStream {
        return _socket_ ?? None
    }

    /**
     * 返回是否启用了对提供单独错误流的远程主机的验证。默认行为是启用验证。
     *
     * @return 如果启用了验证，则为true，如果未启用，则为false。
     */
    public func isRemoteVerificationEnabled() {
        return remoteVerificationEnabled
    }

    /**
     * 与 <code> rexec(user, password, command, false); </code> 相同
     *
     * @param user 用户名
     * @param password 密码
     * @param command  要执行的命令
     */
    public func rexec(user: String, password: String, command: String) {
        rexec(user, password, command, false)
    }

    /**
     * 通过与RExecClient连接的服务器上的rexecd守护进程远程执行命令。
     *
     * 调用此方法后，您可以通过远程进程的标准输入、输出和错误流与远程进程进行交互。
     *  您通常能够在远程进程的标准输出（可通过getInputStream()访问）到达文件末尾后检测到远程进程的终止。
     * 在到达文件末尾之前断开与服务器的连接或关闭进程流并不一定会终止远程进程。\n
     * 如果请求单独的错误流，远程服务器将连接到RExecClient打开的本地套接字，提供一个独立的流，通过该流传输标准错误。
     * 当RExecClient接受此错误流的连接时，它将进行简单的安全检查。如果连接不是源自远程服务器，则会引发IOException。
     * 这是一种简单的保护措施，可以防止监视rexec()协商的攻击者劫持错误流。您可以使用setRemoteVerificationEnabled()禁用此行为。\n
     *
     * @param user            服务器上用于执行命令的帐户名。
     * @param password            用户帐户的纯文本密码。
     * @param command             要执行的命令，包括任何参数。
     * @param separateErrorStream 如果希望通过与标准输出不同的流传输标准错误，则为true。否则为False。
     */
    public func rexec(user: String, password: String, command: String, separateErrorStream: Bool) {
        let _output_ = _socket_.getOrThrow()

        if (separateErrorStream) {
            _errorStream_ = createErrorStream()
        } else {
            _output_.write(NULL_CHAR)
        }

        _output_.write(user.toArray())
        _output_.write(NULL_CHAR)
        _output_.write(password.toArray())
        _output_.write(NULL_CHAR)
        _output_.write(command.toArray())
        _output_.write(NULL_CHAR)
        _output_.flush()

        let _input_ = _socket_.getOrThrow()
        let buf: Array<Byte> = [0]
        if (_input_.read(buf) == 1) {
            var ch = buf[0]
            if (ch != 0) {
                let sb = StringBuilder()

                while (_input_.read(buf) == 1) {
                    ch = buf[0]
                    if (ch == b'\n') {
                        break
                    }
                    sb.append(Rune(ch))
                }

                throw IOException(sb.toString())
            }
        } else {
            throw IOException("Server closed connection.")
        }
    }

    /**
     * 启用或禁用创建单独错误流的远程主机是否与标准输出流所连接的主机相同的验证。默认情况下启用验证。您可以随时设置此值，无论客户端当前是否已连接。
     *
     * @param enable true表示启用验证，false表示禁用验证。
     */
    public func setRemoteVerificationEnabled(enable: Bool) {
        remoteVerificationEnabled = enable
    }
}
