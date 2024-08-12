package hnu.commons.net.time

from std import io.BufferedInputStream
from std import time.*
from std import io.IOException
import hnu.commons.net.SocketClient
from std import format.*

/**
 * TimeTCPClient 类是基于 TCP 的时间协议客户端实现，遵循 RFC 868 规范。
 * 使用这个类时，只需通过 connect 方法建立连接，然后调用 {@link #getTime getTime()} 或 {@link #getDateTime() getDateTime()} 方法获取时间，
 * 最后调用 disconnect 方法正确关闭连接。
 *
 * @see TimeUDPClient
 */
public class TimeTCPClient <: SocketClient {
    /** 默认时间端口，根据 RFC 868 将端口设置为 37 。*/
    public static var DEFAULT_PORT: UInt16 = 37

    /** 1900年1月1日00:00到1970年1月31日00:00之间的秒数 */
    public static let SECONDS_1900_TO_1970: UInt64 = 2208988800

    /**放置从服务器对区数据的缓冲区。*/
    private let buffer_byte = Array<Byte>(4, item: 0x00)

    /**
     * 默认的 TimeTCPClient 构造函数。它仅将默认端口设置为 DEFAULT_PORT 。
     */
    public TimeTCPClient() {
        this._defaultPort_ = DEFAULT_PORT
    }

    /**
     * 从服务器检索时间并返回一个包含转换为本地时区时间的 DateTime 对象。
     * 在调用这个方法后，服务器将关闭连接，所以你应该在调用这个方法后调用 disconnect() 方法显式的关闭连接。
     * 要检索另一个时间，必须在再次调用 getTime() 之前先通过 connect 方法重新建立连接。
     *
     * @return 包含从服务器检索到的时间(转换为本地时区)的 DateTime 对象
     */
    public func getDateTime(): DateTime {
        var gettime = getTime()
        if(gettime < SECONDS_1900_TO_1970){
            throw IOException("Received time is before the Unix epoch.Received buffer is "+ buffer_byte.toString())
        }
        var time = Duration.second * Int64(gettime-SECONDS_1900_TO_1970)
        return DateTime.fromUnixTimeStamp(time).inLocal()
    }

    /**
     * 从服务器检索时间并返回时间值。时间表示为自1900年1月1日00:00(午夜)GMT以来的秒数，遵循 RFC 868 规范。
     *
     * 在调用这个方法后，服务器将关闭连接，所以你应该在调用这个方法后调用 disconnect() 方法显式的关闭连接。
     * 要检索另一个时间，必须在再次调用 getTime() 之前先通过 connect 方法重新建立连接。
     *
     * @return 从服务器检索到的时间值。
     */
    public func getTime(): UInt64 {
        let input = BufferedInputStream(_socket_.getOrThrow())
        input.read(buffer_byte)

        //将Array<Byte>中存储的时间转换成无符号整数
        var time: UInt64 = 0
        time |= ((UInt64(buffer_byte[0])) << 24 & 0xffffffff)
        time |= ((UInt64(buffer_byte[1])) << 16 & 0xffffffff)
        time |= ((UInt64(buffer_byte[2])) << 8 & 0xffffffff)
        time |= (UInt64(buffer_byte[3]) & 0xffffffff)
        return time
    }
}
