package hnu.commons.net.echo

import hnu.commons.net.discard.DiscardTCPClient
from std import io.InputStream
from std import io.OutputStream

/**
 * EchoTCPClient 类是实现了 RFC 862 中描述的 Echo 协议的 TCP 客户端。
 * 要使用此类，只需通过 connect() 方法建立连接，
 * 然后调用 get() 获取 echo 输出流，以及 getInputStream() 获取 echo 输入流。
 * 在使用这些流结束后，请不要关闭它们，而应调用 disconnect() 方法进行适当的清理。
 *
 * @see EchoUDPClient
 * @see DiscardTCPClient
 */
public class EchoTCPClient <: DiscardTCPClient {
    /** 默认的 echo 协议端口，根据 RFC 862 设置为 7。*/
    public static let ECHO_DEFAULT_PORT: UInt16 = 7;

    /**
     * 构造一个默认的 EchoTCPClient 对象。它仅将默认端口设置为 ECHO_DEFAULT_PORT 。
     */
    public EchoTCPClient() {
        setDefaultPort(ECHO_DEFAULT_PORT);
    }
}
