package commonsNet.chargen

import commonsNet.DatagramSocketClient
import std.net.IPSocketAddress
import std.net.IPAddress
import std.net.SocketException

/**
 * CharGenUDPClient类是RFC 864中描述的字符生成器协议的客户端的UDP实现。
 *
 * 它也可以用于Systat（RFC 866）、Quote of the Day（RFC 865）和netstat（端口15）。
 * 所有这些协议都涉及将数据报发送到适当的端口，并读取一个或多个应答数据报中包含的数据。
 * chargen和Quote of the Day协议只发送一个包含512字节或更少字节的回复数据报。其他协议可能使用多个数据报进行回复，在这种情况下，您必须等待超时以确定所有回复数据报都已发送。\n
 * 要使用CharGenUDPClient类，只需通过open打开一个本地UDP端口，并调用send来发起产生数据回复的数据报。
 * 对于chargen和Quote of the Day，只需调用receive，就完成了。
 * 对于netstat和systat，在while循环中调用receive，并捕获SocketTimeoutException来检测超时（不要忘记提前设置超时持续时间）。
 * 不要忘记调用close()来正确清理。
 */
public class CharGenUDPClient <: DatagramSocketClient {
    /** 根据RFC 866，systat 端口值为11。*/
    public static let SYSTAT_PORT = 11u16
    /** netstat 端口值为 19。*/
    public static let NETSTAT_PORT = 15u16
    /** 根据 RFC 865，quote of the day 端口值为 17。*/
    public static let QUOTE_OF_DAY_PORT = 17u16
    /** 根据RFC 864，character generator 端口值为 19。*/
    public static let CHARGEN_PORT = 19u16
    /** 根据RFC 864，chargen默认端口设为19。 */
    public static let DEFAULT_PORT = 19u16

    private let receiveData: Array<Byte>

    /**
     * CharGenUDPClient的默认构造函数
     */
    public init() {
        receiveData = Array<Byte>(512, repeat: 0)
    }

    /**
     * 从服务器接收回复数据。这将始终是512字节或更少。
     * 
     * chargen和Quote of the Day只返回一个数据包。Netstat和systat需要多次调用receive并检测超时才能接收。
     *
     * @return 服务器返回的数据
     */
    public func receive(): Array<Byte> {
        var length = 0
        (_, length) = checkOpen().receiveFrom(receiveData)
        return receiveData.clone(0..length)
    }

    /**
     * 发送初始化数据报。数据包中的这些数据被服务器忽略，仅用于服务器应该进行回复的信号。
     *
     * @param host 目标主机
     */
    public func send(host: String): Unit {
        let ips = IPAddress.resolve(host)
        if (!ips.isEmpty()) {
            send(IPSocketAddress(ips[0], DEFAULT_PORT))
        } else {
            throw SocketException("can't resolve host ${host}")
        }
    }

    /**
     * 发送初始化数据报。数据包中的这些数据被服务器忽略，仅用于服务器应该进行回复的信号。
     *
     * @param address 服务器地址
     */
    public func send(address: IPSocketAddress) {
        checkOpen().sendTo(address, [0]);
    }
}
