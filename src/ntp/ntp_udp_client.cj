package commonsNet.ntp

import commonsNet.DatagramSocketClient
import std.io.IOException
import std.time.DateTime
import std.net.IPSocketAddress
import std.net.IPAddress
import std.net.SocketException

/**
 * NTPUDPClient 类是基于UDP协议的 Network Time Protocol (NTP) 客户端实现，
 * 符合 RFC 1305 描述的 NT P协议以及 RFC-2030 描述的简单网络时间协议（SNTP）。
 *
 * 使用本类时，只需通过 open 方法打开本地数据报套接字，
 * 调用 getTime 方法获取时间，然后调用 close 方法正确关闭连接。
 */
public class NTPUDPClient <: DatagramSocketClient {

    /**默认NTP端口号，根据RFC 1305设置为123。*/
    public static let DEFAULT_PORT: Int32 = 123;

    /**版本号，默认为 VERSION_3 。*/
    private var version: UInt32 = NtpV3Packet.VERSION_3;

    /**
     * 从指定服务器上的默认 NTP 端口检索时间信息并返回。
     *
     * 时间以毫秒为单位，自1900年1月1日00:00（午夜）以来的毫秒数，根据RFC 1305规定。
     * 此方法读取原始的NTP数据包，并构造一个 TimeInfo 对象，允许访问 NTP 消息头的所有字段。
     *
     * @param host 服务器的地址
     * @return 从服务器检索到的时间值
     * @throws IOException 在检索时间时发生错误
     */
    public func getTime(host: String): TimeInfo {
        return getTime(host, NtpV3Packet.NTP_PORT);
    }

    /**
     * 从指定服务器和端口检索时间信息并返回。
     *
     * 时间以毫秒为单位，自1900年1月1日00:00（午夜）以来的毫秒数，根据RFC 1305规定。
     * 此方法读取原始的NTP数据包，并构造一个 TimeInfo 对象，允许访问 NTP 消息头的所有字段。
     *
     * @param host 服务器的地址
     * @param port 服务的端口
     * @return 从服务器检索到的时间值
     * @throws IOException 在检索时间时发生错误，或者接收到的数据包与请求不匹配。
     */
    public func getTime(host: String, port: UInt16): TimeInfo {
        // if not connected then open to next available UDP port
        if (!isOpen()) {
            setDefaultTimeout(100000)
            open()
        }

        var sendmessage: NtpV3Impl = NtpV3Impl(_socket_.getOrThrow())

        sendmessage.setMode(NtpV3Packet.MODE_CLIENT)
        sendmessage.setVersion(version)

        let ip = IPAddress.resolve(host)
        if (!ip.isEmpty()) {
            _socket_.getOrThrow().connect(IPSocketAddress(ip[0], port))
        } else {
            throw SocketException("can not resolve address ${host}")
        }

        var recMessage: NtpV3Impl = NtpV3Impl(_socket_.getOrThrow())

        /*
         * Must minimize the time between getting the current time, timestamping the packet, and sending it out which introduces an error in the delay time. No
         * extraneous logging and initializations here !!!
         */
        let now: TimeStamp = TimeStamp.getCurrentTime();

        // Note that if you do not set the transmit time field then originating time
        // in server response is all 0's which is "Thu Feb 07 01:28:16 EST 2036".
        sendmessage.setTransmitTime(now);

        checkOpen().send(sendmessage.buf);
        checkOpen().receive(recMessage.buf);

        let returnTimeMillis: Int64 = DateTime.now().toUnixTimeStamp().toMilliseconds();

        // Prevent invalid time information if response does not match request
        if (!(now == recMessage.getOriginateTimeStamp())) {
            throw IOException("Originate time does not match the request");
        }

        // create TimeInfo message container but don't pre-compute the details yet
        return TimeInfo(recMessage, returnTimeMillis, false);
    }

    /**
     * 返回客户端在发送到远程主机的请求数据包上设置的 NT P协议版本号（例如 3 = NTP v3，4 = NTP v4 等）。
     *
     * @return 客户端在请求数据包上设置的 NTP 协议版本号
     * @see #setVersion()
     */
    public func getVersion(): UInt32 {
        return version;
    }

    /**
     * 设置客户端在与远程主机通信时发送的 NTP 协议版本号。
     *
     * @param version NTP 协议版本号。
     */
    public func setVersion(version: UInt32) {
        this.version = version
    }
}
