package commonsNet.discard

import commonsNet.SocketClient

import std.net.TcpSocket
import std.io.OutputStream

/**
 * DiscardTCPClient 类是实现了 RFC 863 中描述的 Discard 协议的 TCP 客户端。
 *
 * 要使用此类，只需通过  connect() 方法和服务器建立连接，然后调用 {@link #getSocket() getSocket()} 获取 Discard 协议的使用的套接字，可以用于写入数据。
 * 在完成写入后，请不要关闭输出流，而应调用 disconnect() 方法来进行适当的清理和关闭。
 *
 * @see DiscardUDPClient
 */
public open class DiscardTCPClient <: SocketClient {
    /** 默认的 Discard 协议端口，根据 RFC 863 设置为 9。*/
    public static let DISCARD_DEFAULT_PORT: UInt16 = 9

    /**
     * 默认的 DiscardTCPClient 构造函数。它仅将默认端口设置为 DISCARD_DEFAULT_PORT 。
     */
    public DiscardTCPClient() {
        _defaultPort_ = DISCARD_DEFAULT_PORT
    }

    /**
     * 返回一个 OutputStream ，通过它您可以向服务器写入数据。
     *
     * 在完成读取后，调用 disconnect() 方法进行适当的清理和关闭端口。
     *
     * @return 一个 OutputStream ，通过它可以向服务器写入数据和读取数据
     * @throws NoneValueException 未与服务器建立连接
     */
    public func getOutputStream(): OutputStream {
        return super._output_.getOrThrow()
    }
}
