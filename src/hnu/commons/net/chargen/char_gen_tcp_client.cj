package hnu.commons.net.chargen

from std import io.InputStream
import hnu.commons.net.SocketClient

/**
 *
 * CharGenTCPClient类是RFC 864中描述的字符生成器协议的客户端的TCP实现。
 * 它也可以用于Systat（RFC 866）、Quote of the Day（RFC 865）和netstat（端口15）。
 * 所有这些协议都涉及到连接到适当的端口，并从输入流中读取数据。\n
 *
 * 要使用CharGenTCPClient类，只需使用connect建立连接并调用getInputStream()来访问数据。完成后不要关闭输入流，而应该调用disconnect来正确清理。
 *
 * @see CharGenUDPClient
 */
public class CharGenTCPClient <: SocketClient {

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

    /**
     * CharGenTCPClient的默认构造函数，将默认端口设置为DEFAULT_PORT
     */
    public init() {
        setDefaultPort(DEFAULT_PORT)
    }

    /**
     * 返回一个InputStream，可以从中读取服务器生成的数据。您不应该在完成对InputStream的阅读后关闭它。
     * 相反，您应该调用disconnect来正确清理。
     *
     * @return 可以从中读取服务器生成的数据的InputStream。
     */
    public func getInputStream(): InputStream {
        return _socket_.getOrThrow()
    }
}
