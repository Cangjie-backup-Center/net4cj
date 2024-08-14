package hnu.commons.net.ntp

from std import socket.UdpSocket

/**
 * RFC 1305 中描述的 NTP 数据消息头的接口，包含了对应字段的获取和设置方法。
 */
public abstract class NtpV3Packet <: Hashable {

    /**标准 NTP UDP 端口*/
    static let NTP_PORT: UInt16 = 123;

    /**跳秒指示符。*/
    static let LI_NO_WARNING: Int32 = 0;
    /**跳秒指示符。*/
    static let LI_LAST_MINUTE_HAS_61_SECONDS: Int32 = 1;
    /**跳秒指示符。*/
    static let LI_LAST_MINUTE_HAS_59_SECONDS: Int32 = 2;
    /**跳秒指示符。*/
    static let LI_ALARM_CONDITION: Int32 = 3;

    // 模式选项
    /**模式选项0。*/
    static let MODE_RESERVED: Int32 = 0;

    /**模式选项1。*/
    static let MODE_SYMMETRIC_ACTIVE: Int32 = 1;

    /**模式选项2。*/
    static let MODE_SYMMETRIC_PASSIVE: Int32 = 2;

    /**模式选项3。*/
    static let MODE_CLIENT: Int32 = 3;

    /**模式选项4。*/
    static let MODE_SERVER: Int32 = 4;

    /**模式选项5。*/
    static let MODE_BROADCAST: Int32 = 5;

    /**模式选项6。*/
    static let MODE_CONTROL_MESSAGE: Int32 = 6;

    /**模式选项7。*/
    static let MODE_PRIVATE: Int32 = 7;

    /**最小轮询间隔。*/
    static let NTP_MINPOLL: Int32 = 4; // 16 seconds
    /**最大轮询间隔。*/
    static let NTP_MAXPOLL: Int32 = 14; // 16284 seconds

    /**时钟精度最小值。*/
    static let NTP_MINCLOCK: Int32 = 1;
    /**时钟精度最大值。*/
    static let NTP_MAXCLOCK: Int32 = 10;

    /**NTP 版本号：VERSION_3*/
    static let VERSION_3: UInt32 = 3;
    /**NTP 版本号：VERSION_4*/
    static let VERSION_4: UInt32 = 4;

    /**可能的 {@link #getType()} 值，NTP协议。*/
    static let TYPE_NTP: String = "NTP"; // RFC-1305/2030
    /**可能的 {@link #getType()} 值，ICMP协议。*/
    static let TYPE_ICMP: String = "ICMP"; // RFC-792
    /**可能的 {@link #getType()} 值，TIME协议。*/
    static let TYPE_TIME: String = "TIME"; // RFC-868
    /**可能的 {@link #getType()} 值，DAYTIME协议。*/
    static let TYPE_DAYTIME: String = "DAYTIME"; // RFC-867

    /**
     * 获取 NTP 客户端使用的的套接字。
     * @return NTP 客户端使用的的套接字
     */
    public func getUdpSocket(): UdpSocket

    /**
     * 获取跳秒指示符。
     * @return 跳秒指示符（在 RFC-1305 中定义）
     */
    public func getLeapIndicator(): UInt32

    /**
     * 获取 NTP 中使用的模式。
     * @return 模式（在 RFC-1305 中定义）
     */
    public func getMode():UInt32

    /**
     * 获取 NTP 中使用的模式对应的字符串。例如 3=Client
     * @return NTP 中使用的模式对应的字符串
     */
    public func getModeName(): String

    /**
     * 获取源时间戳。
     * @return 源时间戳，如 RFC-1305 中定义的 "originate" 时间
     */
    public func getOriginateTimeStamp(): TimeStamp

    /**
     * @return 轮询间隔，如 RFC-1305 中定义。字段范围在 NTP_MINPOLL 和 NTP_MAXPOLL 之间
     */
    public func getPoll(): Int32

    /**
     * @return 精度，如 RFC-1305 中定义
     */
    public func getPrecision(): Int32

    /**
     * @return 接收时间戳，如 RFC-1305 中定义的 "receive" 时间
     */
    public func getReceiveTimeStamp(): TimeStamp

    /**
     * @return 参考 ID (32 位代码)，如 RFC-1305 中定义
     */
    public func getReferenceId(): Int32

    /**
     * @return 参考 ID 的字符串表示
     */
    public func getReferenceIdString(): String

    /**
     * @return 参考时间，如 RFC-1305 中定义的 "reference" 时间
     */
    public func getReferenceTimeStamp(): TimeStamp

    /**
     * @return 根延迟，如 RFC-1305 中定义
     */
    public func getRootDelay(): Int32

    /**
     * @return 根延迟的毫秒表示
     */
    public func getRootDelayInMillisFloat64(): Float64

    /**
     * @return 根离散度，如 RFC-1305 中定义
     */
    public func getRootDispersion(): Int32

    /**
     * @return 根离散度的毫秒表示
     */
    public func getRootDispersionInMillis(): Int64

    /**
     * @return 根离散度的毫秒表示
     */
    public func getRootDispersionInMillisFloat64(): Float64

    /**
     * @return 层级，如 RFC-1305 中定义的 stratum
     */
    public func getStratum(): UInt32

    /**
     * @return 传输时间戳，如 RFC-1305 中定义的 "transmit" 时间
     */
    public func getTransmitTimeStamp(): TimeStamp

    /**
     * 返回时间包的类型。值（例如 NTP、TIME、ICMP 等）对应于用于获取时间信息的协议。
     *
     * @return 数据包类型的字符串标识符
     */
    public func getType(): String

    /**
     * @return 版本，如 RFC-1305 中定义
     */
    public func getVersion(): UInt32

    /**
     * 根据 NTP 使用的套接字设置此对象的内容
     *
     * @param dp NTP 使用的套接字
     */
    public func setSocketref(dp: ?UdpSocket): Unit

    /**
     * 设置跳秒指示符。
     *
     * @param li 跳秒指示符代码
     */
    public func setLeapIndicator(li: Int32): Unit

    /**
     * 设置模式，如 RFC-1305 中定义
     *
     * @param mode 要设置的模式
     */
    public func setMode(mode: Int32): Unit

    /**
     * 设置源时间戳。
     *
     * @param ts 时间戳
     */
    public func setOriginateTimeStamp(ts:? TimeStamp): Unit

    /**
     * 设置轮询间隔，如 RFC-1305 中定义。字段范围在 NTP_MINPOLL 和 NTP_MAXPOLL 之间
     *
     * @param poll 要设置的间隔
     */
    public func setPoll(poll: Int32): Unit

    /**
     * 设置精度，如 RFC-1305 中定义
     *
     * @param precision 精度
     */
    public func setPrecision(precision: Int32): Unit

    /**
     * 设置接收时间戳。
     *
     * @param ts 时间戳
     */
    public func setReceiveTimeStamp(ts:? TimeStamp): Unit

   /**
     * 设置参考时钟标识字段。
     *
     * @param refId 要设置的时钟 ID 字段
     */
    public func setReferenceId(refId: UInt32): Unit

    /**
     * 设置参考时间戳。
     *
     * @param ts 时间戳
     */
    public func setReferenceTime(ts:? TimeStamp): Unit

    /**
     * 设置根延迟，如 RFC-1305 中定义。
     *
     * @param delay 要设置的延迟
     */
    public func setRootDelay(delay: Int32): Unit

    /**
     *设置根离散度，如 RFC-1305 中定义。
     * @param dispersion 要设置的值
     */
    public func setRootDispersion(dispersion: Int32): Unit

   /**
     * 设置层级，如 RFC-1305 中定义。
     *
     * @param stratum 要设置的层级
     */
    public func setStratum(stratum: Int64): Unit

    /**
     * 设置传输时间戳。
     *
     * @param ts 时间戳
     */
    public func setTransmitTime(ts:? TimeStamp): Unit

     /**
     * 设置版本，如 RFC-1305 中定义。
     *
     * @param version 要设置的版本
     */
    public func setVersion(version: UInt32): Unit
}
