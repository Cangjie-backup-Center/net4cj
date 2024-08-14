package hnu.commons.net.daytime

from std import core.StringBuilder
from std import io.InputStream
from std import io.BufferedInputStream
from std import io.StringReader
import hnu.commons.net.SocketClient

/**
 * DaytimeTCPClient 类是 Daytime 协议（在 RFC 867 中描述）的 TCP 客户端实现。
 * 要使用此类，只需使用 connect() 方法建立连接，
 * 然后调用 {@link #getTime getTime() } 方法以检索日期时间字符串，然后调用  disconnect() 方法正确关闭连接。
 *
 * @see DaytimeUDPClient
 */
public class DaytimeTCPClient <: SocketClient {
    /** 默认的日期时间端口。根据 RFC 867 将端口号设置为 13。*/
    public static var DEFAULT_PORT: UInt16 = 13

    /**接收数据时使用的临时缓冲区，不多于64个字符。*/
    private let buffer_byte = Array<Byte>(64, item: 0x00)

    /** 
     * 构造一个默认的 DaytimeTCPClient 对象，仅将默认端口设置为 DaytimeTCPClient.DEFAULT_PORT 。
     */
    public DaytimeTCPClient() {
        this._defaultPort_ = DEFAULT_PORT
    }

    /**
     * 从服务器检索时间字符串并返回。服务器会在返回时间后主动关闭连接，此时你需要确保调用 disconnect() 方法来显式地关闭客户端与服务器之间的连接。
     * 如果你想要获取另一个时间（即进行另一次请求），你需要重新建立连接。
     *
     * @return 从服务器检索到的时间字符串
     */
    public func getTime(): String {
        var read: Int64

        var buffer_char = Array<Char>(64, item: ' ')
        /** 通过 Array<Char> 创建一个 StringBuilder 对象 */
        let result = StringBuilder(buffer_char)

        let reader = BufferedInputStream(_socket_.getOrThrow())

        while (true) {
            /** 从绑定的输入流读出数据到 Array<Byte> 中，返回读取字节数 */
            read = reader.read(buffer_byte)
            if (read <= 0) {
                break
            }

            /**  Array<Byte> 转换成 Array<Char> */
            for (i in 0..read) {
                buffer_char[i] = Char(buffer_byte[i])
            }
            result.append(buffer_char)
        }

        return result.toString()
    }
}
