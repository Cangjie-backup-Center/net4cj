package commonsNet.time

import std.net.*
import std.time.*
import std.io.IOException
import commonsNet.DatagramSocketClient

/**
 * TimeUDPClient 类是一个实现了 RFC 868 时间协议的 UDP 客户端。
 *
 * 使用该类，只需使用 open 方法打开一个本地数据报套接字，然后调用 {@link #getTime() getTime()}
 * 或 {@link #getDateTime() getDateTime()} 方法来获取时间。随后，调用 close 方法来正确关闭连接。
 * 与 TimeTCPClient 不同的是，UDP 是无连接的协议，而时间协议是无状态的，因此允许在不重新建立连接的情况下进行连续的 getTime 或 getDate getDate 调用。
 *
 * @see TimeTCPClient
 */
public class TimeUDPClient <: DatagramSocketClient {
    /** 默认时间端口，按照 RFC 868 规定将端口设置为 37。 */
    public static var DEFAULT_PORT: UInt16 = 37

    /** 1900年1月1日00:00到1970年1月31日00:00之间的秒数 */
    public static let SECONDS_1900_TO_1970: UInt64 = 2208988800

    /**用于发送的虚拟数据包。*/
    private let dummyData = Array<Byte>(1, repeat: 0)

    /**用于接收时间数据的字节数组。*/
    private let timeData = Array<Byte>(4, repeat: 0)

    /**
     * 与 getDateTime(host, DEFAULT_PORT) 等效。
     *
     * @param host  时间服务器的地址
     * @return      包含从服务器获取的时间并转换为本地时区的 DateTime 对象
     */
    public func getDateTime(host: String): DateTime {
        return getDateTime(host, DEFAULT_PORT)
    }

    /**
     * 从指定的服务器和端口获取时间，并返回转换为本地时区的 DateTime 对象。
     *
     * @param host  服务器的地址
     * @param port  服务的端口
     * @return      包含从服务器获取的时间并转换为本地时区的 DateTime 对象
     */
    public func getDateTime(host: String, port: UInt16): DateTime {
        var gettime = getTime(host, port)
        if (gettime < SECONDS_1900_TO_1970) {
            throw IOException("Received time is before the Unix epoch.Received buffer is " + timeData.toString())
        }
        var time = Duration.second * Int64(gettime - SECONDS_1900_TO_1970)
        return DateTime.fromUnixTimeStamp(time).inLocal()
    }

    /**
     * 与 getTime(host, DEFAULT_PORT) 等效。
     *
     * @param host  时间服务器的地址
     * @return      从服务器返回的时间（秒数）
     */
    public func getTime(host: String): UInt64 {
        return getTime(host, DEFAULT_PORT)
    }

    /**
     * 从指定的服务器和端口获取时间。时间是自1900年1月1日00:00:00 GMT起的秒数，符合 RFC 868 的要求。
     *
     * @param host  服务器的地址
     * @param port  服务的端口
     * @return      从服务器获取的时间值（秒数）
     */
    public func getTime(host: String, port: UInt16): UInt64 {

        let ips = IPAddress.resolve(host)
        if (ips.isEmpty()) {
            throw SocketException("resolve address faild.")
        }
        //向指定地址和端口发送请求，并接受数据
        checkOpen().sendTo(IPSocketAddress(ips[0], port), dummyData)
        checkOpen().receiveFrom(timeData)

        //将Array<Byte>中存储的时间转换成无符号整数
        var time: UInt64 = 0
        time |= ((UInt64(timeData[0])) << 24 & 0xffffffff)
        time |= ((UInt64(timeData[1])) << 16 & 0xffffffff)
        time |= ((UInt64(timeData[2])) << 8 & 0xffffffff)
        time |= (UInt64(timeData[3]) & 0xffffffff)
        return time
    }
}
