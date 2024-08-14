package hnu.commons.net.daytime

from std import socket.*
import hnu.commons.net.DatagramSocketClient

/**
 * DaytimeUDPClient 类是 Daytime 协议（在 RFC 867 中描述）的 UDP 客户端实现。
 * 要使用此类，只需使用 open() 方法打开本地数据报套接字，然后调用 getTime() 方法以检索日期时间字符串，
 * 然后调用 close() 方法正确关闭连接。
 * 与 DaytimeTCPClient 不同，连续调用 {@link #getTime() getTime } 不需要重新建立连接。
 * 因为 UDP 是一种无连接协议，而 Daytime 协议是无状态的。
 *
 * @see DaytimeTCPClient
 */
public class DaytimeUDPClient <: DatagramSocketClient {
    /**默认的日期时间端口。根据 RFC 867 将端口号设置为 13。 */
    public static var DEFAULT_PORT: UInt16 = 13

    /**向 Daytime 服务器发送的数据，用于请求时间。*/
    private let dummyData = Array<Byte>(1, item: 0)

    /**接收日期数据时使用的临时缓冲区，不多于256个字节。*/
    private let timeData = Array<Byte>(256, item: 0)

    /**
     * 与 getTime(host, DaytimeUDPClient.DEFAULT_PORT) 相同。
     *
     * @param host 服务器的主机地址
     * @return 日期时间字符串
     */
    public func getTime(host: String): String {
        return getTime(host, DEFAULT_PORT)
    }

    /** 
     * 从指定的服务器和端口检索时间字符串并返回。
     * @param host 服务器的地址
     * @param port 服务的端口
     *
     * @return 时间字符串
     */
    public func getTime(host: String, port: UInt16): String {
        /** 向指定地址和端口发送请求，并接受数据 */
        checkOpen().sendTo(SocketAddress(host, port), dummyData)
        checkOpen().receiveFrom(timeData)

        var timeData_char = Array<Char>(256, item: ' ')
        let len: Int64 = timeData.size
        for (i in 0..len) {
            timeData_char[i] = Char(timeData[i])
        }
        return String(timeData_char)
    }
}
