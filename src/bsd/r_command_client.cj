package commonsNet.bsd

import std.net.SocketException
import std.net.ServerSocket
import std.net.SocketAddress
import std.net.IPSocketAddress
import std.net.IPAddress
import std.net.TcpSocket
import std.net.StreamingSocket
import std.io.IOException
import net.http.Server
import std.net.TcpServerSocket

/**
 * RCommandClient与RExecClient非常相似，它是从RExecClient派生而来的，并实现了在4.2BSD Unix中的rcmd()功能。
 *
 * rcmd()是rsh(rshell)和其他命令使用的工具，用于从受信任的主机在另一台计算机上执行命令，而无需发出密码。
 * 两台机器之间的信任关系是由机器的/etc/hosts.equiv文件和用户的.rhosts文件建立的。
 * 这些文件指定将接受来自哪些主机和这些主机上的帐户的rcmd()请求。建立信任的唯一附加措施是，所有客户端连接都必须源自512到1023之间的端口。
 * 因此，可以同时运行的rcmd连接数有一个上限。所需的端口是Unix系统上的保留端口，只能由具有根权限的进程绑定（为了实现这一点，rsh、rlogin和相关命令通常都设置了suid位）。
 * 因此，在Unix系统上，只有当进程以root身份运行时，才能成功使用RCommandClient类。然而，在Windows95和其他一些系统上没有这样的限制。
 * 安全风险是显而易见的。但是，如果仔细使用，rcmd()在防火墙后面使用时会非常有用。\n
 *
 * 与net中其他几乎所有的client类一样，这个类派生自SocketClient。但它覆盖了大多数connect方法，以使本地套接字将源自可接受的rshell端口。
 * 使用RCommandClient的方法是首先连接到服务器，调用rcommand()方法，然后获取连接的输入、输出和可选的错误流。
 * 与远程命令的交互完全通过I/O流来控制。一旦处理完流，就应该调用disconnect()来正确清理。\n
 *
 * 默认情况下，远程进程的标准输出和标准错误流通过同一连接传输，可从getInputStream()返回的输入流中读取。
 * 但是，可以告诉rshd守护进程通过单独的连接返回标准错误流，该连接可从getErrorStream()返回的输入流中读取。
 * 通过将rcommand()的布尔separateErrorStream参数设置为true，可以指定应为标准错误创建单独的连接。
 * 远程进程的标准输入可以通过getOutputStream()返回的输出流写入。\n
 */
public open class RCommandClient <: RExecClient {

    /**
     * 默认的rshell端口。在BSD Unix中设置为514。
     */
    public static let RC_DEFAULT_PORT = 514u16

    /**
     * rcmd客户端可以使用的最小端口号。按照BSD的约定，这个数字是512。
     */
    public static let MIN_CLIENT_PORT = 512u16

    /**
     * rcmd客户端可以使用的最大端口号。按照BSD的约定，这个数字是1023。
     */
    public static let MAX_CLIENT_PORT = 1023u16

    /**
     * RCommandClient的默认构造器. 初始化默认端口为 <code> RC_DEFAULT_PORT </code>.
     */
    public init() {
        _defaultPort_ = RC_DEFAULT_PORT
    }

    /**
     * 打开一个套接字，该套接字在指定的端口连接到远程主机，并使用BSD rshell守护进程可接受的范围内的端口从指定的本地地址发起。
     *
     * 返回之前，将调用_connectAction_（）来执行连接初始化操作。
     *
     * @param host      远端主机
     * @param port      远端端口
     * @param localAddr 本地地址
     */
    public func connect(address: SocketAddress, localAddress: String) {
        var localPort = MAX_CLIENT_PORT
        while (localPort >= MIN_CLIENT_PORT) {
            try {
                let s = _socketFactory_.createSocket(address, localAddress: IPSocketAddress(localAddress, localPort))
                s.connect(timeout: connectTimeout)
                _socket_ = s
            } catch (e: SocketException) {
                localPort--
                continue
            }
            break
        }

        if (localPort < MIN_CLIENT_PORT) {
            throw SocketException("All ports in use or insufficient permssion.");
        }

        _connectAction_()
    }

    /**
     * 打开一个套接字，该套接字在指定的端口连接到远程主机，并使用BSD rshell守护进程可接受的范围内的端口从指定的本地地址发起。
     *
     * 返回之前，将调用_connectAction_（）来执行连接初始化操作。
     *
     * @param address 远端地址
     */
    public override func connect(address: SocketAddress): Unit {
        connect(address, "0.0.0.0")
    }

    /**
     * 在指定端口打开连接到远程主机的套接字，该套接字源自指定的本地地址和端口。
     *
     * 本地端口必须位于MIN_CLIENT_PORT和MAX_CLIENT_PORT之间，否则将引发IllegalArgumentException。
     * 返回之前，将调用_connectAction_（）来执行连接初始化操作。
     *
     * @param address  远端地址
     * @param localAddress 本地地址和端口
     */
    public override func connect(address: SocketAddress, localAddress!: Option<SocketAddress>): Unit {
        if (let Some(local) <- localAddress) {
            let ipsa = IPSocketAddress.parse(local.toString())
            if (ipsa.port < MIN_CLIENT_PORT || ipsa.port > MAX_CLIENT_PORT) {
                throw IllegalArgumentException("Invalid port number ${ipsa.port}")
            }
            super.connect(address, localAddress: localAddress)
        } else {
            connect(address)
        }
    }

    /**
     * 打开一个套接字，该套接字在指定的端口连接到远程主机，并使用BSD rshell守护进程可接受的范围内的端口从指定的本地地址发起。
     *
     * 返回之前，将调用_connectAction_（）来执行连接初始化操作。
     *
     * @param address 远端地址
     * @param port    远端端口
     */
    public override func connect(address: String, port: UInt16): Unit {
        let ips = IPAddress.resolve(address)
        if (!ips.isEmpty()) {
            connect(IPSocketAddress(ips[0], port))
        } else {
            throw SocketException("resolve address faild.")
        }
    }

    /**
     * 在指定端口打开连接到远程主机的套接字，该套接字源自指定的本地地址和端口。
     *
     * 本地端口必须位于MIN_CLIENT_PORT和MAX_CLIENT_PORT之间，否则将引发IllegalArgumentException。
     * 返回之前，将调用_connectAction_（）来执行连接初始化操作。
     *
     * @param address  远端地址
     * @param port     远端端口
     * @param localAddress 本地地址和端口
     */
    public override func connect(address: String, port: UInt16, localAddress!: Option<SocketAddress>): Unit {
        if (let Some(local) <- localAddress) {
            let ipsa = IPSocketAddress.parse(local.toString())
            if (ipsa.port < MIN_CLIENT_PORT || ipsa.port > MAX_CLIENT_PORT) {
                throw IllegalArgumentException("Invalid port number ${ipsa.port}")
            }

            super.connect(address, port, localAddress: localAddress)
        } else {
            connect(address, port)
        }
    }

    private func createServer(): ServerSocket {
        var localPort = MAX_CLIENT_PORT
        while (localPort >= MIN_CLIENT_PORT) {
            var server: ?TcpServerSocket = None
            try {
                server = _serverSocketFactory_.createServerSocket(IPSocketAddress(localAddress, localPort))
                server?.backlogSize = 1
                server?.bind()
                return server.getOrThrow()
            } catch (_: SocketException) {
                server?.close()
                localPort--
                continue
            }
        }
        throw SocketException("All ports in use.")
    }

    // Overrides method in RExecClient in order to implement proper
    // port number limitations.
    protected override func createErrorStream(): StreamingSocket {
        var socket = None<StreamingSocket>
        let output = _output_.getOrThrow()

        try (server = createServer()) {
            let port = IPSocketAddress.parse(server.localAddress.toString()).port
            output.write(port.toString().toArray())
            output.write(NULL_CHAR)
            output.flush()
            socket = server.accept(timeout: Duration.second * 5)
        }

        if (isRemoteVerificationEnabled() && !verifyRemote(socket.getOrThrow())) {
            socket.getOrThrow().close()
            throw IOException(
                "Security violation: unexpected connection attempt by " + socket.getOrThrow().remoteAddress.toString())
        }

        return socket.getOrThrow()
    }

    /**
     * 与 <code> rcommand(localUsername, remoteUsername, command, false) </code> 相同
     *
     * @param localUser  本地用户
     * @param remoteUser 远端用户
     * @param command    要执行的指令
     */
    public func rcommand(localUser: String, remoteUser: String, command: String) {
        rcommand(localUser, remoteUser, command, false)
    }

    /**
     *
     * 通过与RCommandClient连接的服务器上的rshd守护进程远程执行命令。
     *
     * 调用此方法后，您可以通过远程进程的标准输入、输出和错误流与远程进程进行交互。
     * 您通常能够在远程进程的标准输出（可通过getInputStream()访问）到达文件末尾后检测到远程进程的终止。
     * 在到达文件末尾之前断开与服务器的连接或关闭进程流并不一定会终止远程进程。\n
     * 如果请求单独的错误流，远程服务器将连接到RCommandClient打开的本地套接字，提供一个独立的流，通过该流传输标准错误。
     * 本地套接字必须源自一个安全端口（512-1023），rcommand()确保了这一点。
     * RCommandClient在接受此错误流的连接时也会进行简单的安全检查。如果连接不是源自远程服务器，则会引发IOException。
     * 这是一种简单的保护措施，可以防止监视rexec()协商的攻击者劫持错误流。您可以使用setRemoteVerificationEnabled()禁用此行为。
     *
     * @param localUser       请求执行命令的本地计算机上的用户帐户。
     * @param remoteUser      服务器上用于执行命令的帐户名。
     * @param command             要执行的命令，包括任何参数。
     * @param separateErrorStream 如果希望通过与标准输出不同的流传输标准错误，则为true。否则为false。
     */
    public func rcommand(localUser: String, remoteUser: String, command: String, separateErrorStream: Bool) {
        rexec(localUser, remoteUser, command, separateErrorStream)
    }
}
