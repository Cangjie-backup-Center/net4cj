package hnu.commons.net.whois

from std import io.InputStream
import hnu.commons.net.finger.FingerClient

/**
 * WhoisClient 类提供了一种简单的方式来查询 WHOIS 服务器，
 * 获取关于互联网资源（如域名、IP 地址或自治系统编号）的注册和所有权信息
 */
public open class WhoisClient <: FingerClient {
    /** 默认主机 */
    public static let DEFAULT_HOST = "whois.internic.net"
    /** 默认端口 */
    public static let DEFAULT_PORT_WHOIS: UInt16 = 43

    /**
     * 无参构造，设置默认端口为 DEFAULT_PORT_WHOIS
     * @todo
     */
    public init() {
        this._defaultPort_ = DEFAULT_PORT_WHOIS
    }

    /**
     * 向 WHOIS 服务器发送查询
     * @param handle 要查找的handle
     * @return 返回查询到的信息
     */
    public func query(handle: String): String {
        return this.query(false, handle)
    }

    /**
     * 获取 WHOIS 服务器输入流
     * @param handle 要查找的handle
     * @return 返回输入流
     */
    public func getInputStream(handle: String) {
        return this.getInputStream(false, handle)
    }
}
