package hnu.commons.net.ntp

from std import sync.*
from std import collection.ArrayList
from encoding import hex.*
from std import format.*
from std import overflow.*
from std import math.*

/**
 * NtpV3Packet 的实现类，包含将其他类型对象与 NtpV3Impl 相互转换的方法。
 */
public class NtpV3Impl <: NtpV3Packet {
    let m: MultiConditionMonitor = MultiConditionMonitor()

    /** NTP 数据包中模式字段的起始位置。*/
    private static let MODE_INDEX: Int64 = 0;
    /**模式字段在 MODE_INDEX 位置的位移量。*/
    private static let MODE_SHIFT: Int32 = 0;

    /**NTP 数据包中版本号字段的起始位置。*/
    private static let VERSION_INDEX: Int64 = 0;
    /**版本号字段在 VERSION_INDEX 位置的位移量。*/
    private static let VERSION_SHIFT: UInt32 = 3;

    /**NTP 数据包中跳跃指示符字段的起始位置。*/
    private static let LI_INDEX: Int64 = 0;
    /**跳跃指示符字段在 LI_INDEX 位置的位移量。*/
    private static let LI_SHIFT: UInt32 = 6;

    /**NTP 数据包中层级字段的位置。*/
    private static let STRATUM_INDEX: Int64 = 1;
    /**NTP 数据包中轮询间隔字段的位置。*/
    private static let POLL_INDEX: Int64 = 2;
    /** NTP 数据包中精度字段的位置。*/
    private static let PRECISION_INDEX: Int64 = 3;

    /**NTP 数据包中根延迟字段的位置。*/
    private static let ROOT_DELAY_INDEX: Int64 = 4;
    /**NTP 数据包中根离散度字段的位置。*/
    private static let ROOT_DISPERSION_INDEX: Int64 = 8;
    /**NTP 数据包中参考 ID 字段的位置。*/
    private static let REFERENCE_ID_INDEX: Int64 = 12;

    /**NTP 数据包中参考时间戳字段的位置。*/
    private static let REFERENCE_TIMESTAMP_INDEX: Int64 = 16;
    /**NTP 数据包中发起时间戳字段的位置。*/
    private static let ORIGINATE_TIMESTAMP_INDEX: Int64 = 24;
    /**NTP 数据包中接收时间戳字段的位置。*/
    private static let RECEIVE_TIMESTAMP_INDEX: Int64 = 32;
    /**NTP 数据包中传输时间戳字段的位置。*/
    private static let TRANSMIT_TIMESTAMP_INDEX: Int64 = 40;

    //要发送的数据
    /** 缓冲区，用于保存 NTP 数据包的数据*/
    public var buf = Array<UInt8>(48, item: 0)

    // //源代码中private volatile DatagramPacket dp;
    /**NTP 客户端使用的套接字。*/
    private var dp: ?UdpSocket = None;

    /**要连接的远程端口。*/
    public var remote: ?SocketAddress = None

    /**构造一个默认的 NtpV3Impl 对象。*/
    public init() {
    }

    /**构造一个默认的 NtpV3Impl 对象，并使用给定 UdpSocket 设置对象中 NTP 客户端使用的套接字。*/
    public init(useSocket: UdpSocket) {
        dp = useSocket
    }

    //测试的时候看一下是必须为同一个数组还是只要值相同就可以 
    /**
     * 比较此对象与指定对象是否相等。当比较的对象为和此对象含有相同缓冲区信息的 NtpV3Impl 时返回 true ;否则返回 false 。
     *
     * @param obj 要比较的对象。
     * @return 如果对象相同，则返回 {@code true}；否则返回 {@code false}。
     */
    public func equals(obj: ?Object): Bool {
        if (obj.isNone()) {
            return false;
        }
        var other: Object = obj.getOrThrow()
        if (!(other is NtpV3Impl)) {
            return false
        }

        var otherntp = other as NtpV3Impl
        return this.buf == otherntp.getOrThrow().buf;
    }

    /**
     * 返回 NTP 客户端使用的套接字。
     *
     * @return NTP 客户端使用的套接字
     */
    public override func getUdpSocket(): UdpSocket {
        synchronized(m) {
            if (dp.isNone()) {
                dp = UdpSocket(bindAt: UInt16(NTP_PORT))
            }
            return dp.getOrThrow();
        }
    }

    /**
     * 获取从指定索引开始的4个字节，以32位有符号整数返回。
     *
     * @param index 起始索引
     * @return 32位有符号整数
     */
    private func getInt32(index: Int64): Int32 {
        var i = UInt32(buf[index]) << 24 | UInt32(buf[index + 1]) << 16 | UInt32(buf[index + 2]) << 8 | UInt32(buf[index +
                    3]);

        return NtpUtils.UInt32toInt32(i);
    }

    /**
     * 返回消息的跳跃指示符，如 RFC-1305 中的定义。
     * 跳跃指示符是一个两位编码：0=无警告，1=最后一分钟有61秒，2=最后一分钟有59秒，3=警报条件（时钟不同步）。
     *
     * @return 消息的跳跃指示符。
     */
    public override func getLeapIndicator(): UInt32 {
        return UInt32(buf[LI_INDEX]) >> LI_SHIFT & 0x3;
    }

    /**
     * 获取从指定索引开始的位表示的64位有符号整数。
     *
     * @param index 开始索引
     * @return 64位有符号整数
     */
    private func getInt64(index: Int64): Int64 {
        var i = UInt64(buf[index]) << 56 | UInt64(buf[index + 1]) << 48 | UInt64(buf[index + 2]) << 40 |
            UInt64(buf[index + 3]) << 32 | UInt64(buf[index + 4]) << 24 | UInt64(buf[index + 5]) << 16 |
            UInt64(buf[index + 6]) << 8 | UInt64(buf[index + 7]);
        return NtpUtils.UInt64toInt64(i);
    }

    /**
     * 返回RFC-1305中定义的模式，该模式是一个3位整数，其值由MODE_xxx参数指示。
     *
     * @return RFC-1305中定义的模式。
     */
    public override func getMode() {
        return UInt32(buf[MODE_INDEX]) >> MODE_SHIFT & 0x7;
    }

    /**
     * 返回消息模式类型对应的字符串，如RFC 1305所述。
     *
     * @return 模式名称字符串。
     */
    public override func getModeName(): String {
        return NtpUtils.getModeName(getMode());
    }

    /**
     * 返回RFC-1305中定义的 originate 时间。
     *
     * @return 发起时间
     */
    public override func getOriginateTimeStamp(): TimeStamp {
        return getTimestamp(ORIGINATE_TIMESTAMP_INDEX);
    }

    /**
     * 返回RFC-1305中定义的轮询间隔。\n
     * 这是一个八位有符号整数，表示连续消息之间的最大间隔，以最接近的2的幂秒为单位（例如，值为6表示64秒的间隔）。此字段的值的范围从 NTP_MINPOLL 到 NTP_MAXPOLL（包括边界）。
     *
     * @return RFC-1305中定义的轮询间隔。
     */
    public override func getPoll(): Int32 {
        return Int32(NtpUtils.UInt8toInt8(buf[POLL_INDEX]))
    }

    /**
     * 返回RFC-1305中定义的精度，编码为8位有符号整数（以最接近的2的幂秒为单位）。值通常范围从-6到-20。
     *
     * @return RFC-1305中定义的精度。
     */
    public override func getPrecision(): Int32 {
        return Int32(NtpUtils.UInt8toInt8(buf[PRECISION_INDEX]))
    }

    /**
     * 返回RFC-1305中定义的 receive 时间戳。
     *
     * @return receive 时间
     */
    public override func getReceiveTimeStamp(): TimeStamp {
        return getTimestamp(RECEIVE_TIMESTAMP_INDEX);
    }

    /**
     * 返回RFC-1305中定义的参考ID，这是一个32位整数。
     *
     * @return RFC-1305中定义的参考ID
     */
    public override func getReferenceId(): Int32 {
        return getInt32(REFERENCE_ID_INDEX);
    }

    /**
     * 返回引用标识字符串。字符串的值取决于支持的NTP规范版本和层级。可能的值包括空字符串、时钟类型字符串、IP地址或十六进制字符串。
     *
     * @return 引用标识字符串。
     */
    public override func getReferenceIdString(): String {
        let version = getVersion();
        let stratum = getStratum();
        if (version == VERSION_3 || version == VERSION_4) {
            if (stratum == 0 || stratum == 1) {
                return idAsString(); // 4-character ASCII string (e.g. GPS, USNO)
            }
            // in NTPv4 servers this is latest transmit timestamp of ref source
            if (version == VERSION_4) {
                return idAsHex();
            }
        }

        // Stratum 2 and higher this is a four-octet IPv4 address
        // of the primary reference host.
        if (stratum >= 2) {
            return idAsIPAddress();
        }
        return idAsHex();
    }

    /**
     * 返回RFC-1305中定义的引用时间。
     *
     * @return 引用时间
     */
    public override func getReferenceTimeStamp(): TimeStamp {
        return getTimestamp(REFERENCE_TIMESTAMP_INDEX);
    }

    /**
     * 返回根延迟，根据RFC-1305定义，即与主参考源的总往返延迟，单位为秒。值可以是正值也可以是负值，取决于时钟精度和偏差。
     *
     * @return 根延迟
     */
    public override func getRootDelay(): Int32 {
        return getInt32(ROOT_DELAY_INDEX);
    }

    /**
     * 返回根延迟，根据RFC-1305定义，即与主参考源的总往返延迟，单位为毫秒。值可以是正值也可以是负值，取决于时钟精度和偏差。
     *
     * @return 毫秒为单位的根延迟
     */
    public override func getRootDelayInMillisFloat64(): Float64 {
        var l: Float64 = Float64(getRootDelay());
        return l / 65.536;
    }

    /**
     * 返回根离散度，根据RFC-1305定义。
     *
     * @return 根离散度
     */
    public override func getRootDispersion(): Int32 {
        return getInt32(ROOT_DISPERSION_INDEX);
    }

    /**
     * 返回根离散度（根据RFC-1305定义），单位为毫秒。
     *
     * @return 毫秒为单位的根离散度
     */
    public override func getRootDispersionInMillis(): Int64 {
        var l: Int64 = Int64(getRootDispersion())
        return l.wrappingMul(1000) / 65536
    }

    /**
     * 返回根离散度（根据RFC-1305定义），单位为毫秒。
     *
     * @return 毫秒为单位的根离散度
     */
    public override func getRootDispersionInMillisFloat64(): Float64 {
        var l: Float64 = Float64(getRootDispersion());
        return l / 65.536;
    }

    /**
     * 返回层级，根据 RFC-1305 定义，指示本地时钟的层级。值定义如下：0=未指定，1=主参考时钟，其他所有值均为辅助参考。
     *
     * @return 根据 RFC-1305 定义的层级
     */
    public override func getStratum(): UInt32 {
        return UInt32(buf[STRATUM_INDEX]);
    }

    /**
     * 获取指定索引处的NTP时间戳。
     *
     * @param index 数据数组中的索引
     * @return 从索引开始的64位时间戳对象
     */
    private func getTimestamp(index: Int64): TimeStamp {
        return TimeStamp(getInt64(index));
    }

    /**
     * 返回RFC-1305中定义的传输时间戳。
     *
     * @return RFC-1305中定义的传输时间戳
     */
    public override func getTransmitTimeStamp(): TimeStamp {
        return getTimestamp(TRANSMIT_TIMESTAMP_INDEX);
    }

    /**
     * 返回时间包的类型。值（例如NTP、TIME、ICMP等）对应于用于获取时间信息的协议。
     *
     * @return 包类型字符串标识符，此处为"NTP"。
     */
    public override func getType(): String {
        return "NTP";
    }

    /**
     * 返回 NTP 版本号。
     *
     * @return NTP 版本号
     */
    public override func getVersion(): UInt32 {
        return UInt32(buf[VERSION_INDEX]) >> VERSION_SHIFT & 0x7;
    }

    /**
     * 计算此对象的哈希码。
     *
     * @return 此对象的哈希码值
     */
    public override func hashCode(): Int64 {
        if (buf.isEmpty()) {
            return 0;
        }
        var result: Int32 = 1;
        for (i in buf) {
            result = result.wrappingMul(31).wrappingAdd(Int32(NtpUtils.UInt8toInt8(i)))
        }
        return Int64(result)
    }

    /**
     * 返回参考标识的十六进制字符串。
     *
     * @return 参考标识字符串
     */
    private func idAsHex(): String {
        var id: Int32 = getReferenceId()
        if (id >= 0) {
            return id.format("x")
        } else {
            return (UInt32(id & 0x7fffffff) + 0x80000000).format("x")
        }
    }

    /**
     * 返回以点分 IP 地址表示的参考标识。
     *
     * @return 作为 IP 地址字符串的refId
     */
    private func idAsIPAddress(): String {
        return "${UInt32(buf[REFERENCE_ID_INDEX])}.${UInt32(buf[REFERENCE_ID_INDEX + 1])}.${UInt32(buf[REFERENCE_ID_INDEX + 2])}.${UInt32(buf[REFERENCE_ID_INDEX + 3])}"
    }

    /**
     * 返回参考标识字符串。
     *
     * @return 参考标识字符串。
     */
    private func idAsString(): String {
        let id: StringBuilder = StringBuilder()
        for (i in 0..=3) {
            var c: Char = Char(buf[REFERENCE_ID_INDEX + i])
            if (c == Char(0)) { // 0-terminated string
                break;
            }
            id.append(c);
            //println(c);
        }
        return id.toString();
    }

    //设置和端口相关的成员变量，值更改了本类中相关成员，并未对实际打开的端口造成影响
    /**
     * 根据 NTP 客户端使用的套接字对此对象进行设置。
     *
     * @param srcDp NTP 客户端使用的套接字
     * @throws IllegalArgumentException 如果srcDp为 None 或字节长度小于48字节的最小长度
     */
    public override func setSocketref(srcDp: ?UdpSocket): Unit {
        if (srcDp.isNone() || srcDp.getOrThrow().sendBufferSize < buf.size) {
            throw IllegalArgumentException();
        }
        let incomingBuf: Array<UInt8> = Array<UInt8>()
        srcDp.getOrThrow().receive(incomingBuf)
        var len = incomingBuf.size

        if (len > buf.size) {
            len = buf.size
        }

        incomingBuf.copyTo(buf, 0, 0, len)

        var newport: UInt16 = NTP_PORT
        if (srcDp.getOrThrow().remoteAddress.getOrThrow().port > 0) {
            newport = srcDp.getOrThrow().remoteAddress.getOrThrow().port
        }
        var newhostAddress = srcDp.getOrThrow().remoteAddress.getOrThrow().hostAddress
        var newAddress: SocketAddress = SocketAddress(newhostAddress, newport)
        remote = newAddress
    }

    /**
     * 在索引位置设置整数值。
     *
     * @param idx   索引位置
     * @param value 32位整数值
     */
    private func setInt(idx: Int64, value: Int32): Unit {
        var tempvalue:Int32=value
        for (i in 3..=0 : -1) {
            buf[idx + i] = UInt8(tempvalue & 0xff)
            tempvalue=tempvalue >> 8 & 0x00ffffff // shift right one-byte
        }
    }

    /**
     * 设置RFC-1305中定义的跳秒指示符。
     *
     * @param li 跳秒指示符。
     */
    public override func setLeapIndicator(li: Int32): Unit {
        buf[LI_INDEX] = UInt8((buf[LI_INDEX] & 0x3F | UInt8((li & 0x3) << LI_SHIFT)))
    }

    /**
     * 设置RFC-1305中定义的模式。
     *
     * @param mode 要设置的模式
     */
    public override func setMode(mode: Int32): Unit {
        buf[MODE_INDEX] = UInt8(Int32(buf[MODE_INDEX]) & 0xF8 | (mode & 0x7))
    }

    /**
     * 使用给定的NTP TimeStamp对象设置发起时间戳。如果 ts 为 None ，则使用零时间。
     *
     * @param ts NTP时间戳
     */
    public override func setOriginateTimeStamp(ts: ?TimeStamp): Unit {
        setTimestamp(Int64(ORIGINATE_TIMESTAMP_INDEX), ts)
    }

    /**
     * 设置RFC-1305中定义的轮询间隔。
     *
     * @param poll 轮询间隔
     */
    public override func setPoll(poll: Int32): Unit {
        buf[POLL_INDEX] = UInt8(poll & 0xFF)
    }

    /**
     * 设置RFC-1305中定义的精度。
     *
     * @param precision 要设置的精度
     */
    public override func setPrecision(precision: Int32): Unit {
        buf[PRECISION_INDEX] = UInt8(precision & 0xFF)
    }

    /**
     * 使用给定的 NTP TimeStamp 对象设置接收时间戳。如果 ts 为 None ，则使用零时间。
     *
     * @param ts 时间戳
     */
    public override func setReceiveTimeStamp(ts: ?TimeStamp): Unit {
        setTimestamp(Int64(RECEIVE_TIMESTAMP_INDEX), ts)
    }

    /**
     * 使用32位无符号整数值设置引用时钟标识字段。参见RFC-1305的描述。
     *
     * @param refId 引用时钟标识。
     */
    public override func setReferenceId(refId: UInt32): Unit {
        setInt(REFERENCE_ID_INDEX, NtpUtils.UInt32toInt32(refId));
    }

    /**
     * 使用NTP时间戳设置参考时间。如果 ts 为 None ，则使用零时间。
     *
     * @param ts NTP 时间戳
     */
    public override func setReferenceTime(ts: ?TimeStamp): Unit {
        setTimestamp(Int64(REFERENCE_TIMESTAMP_INDEX), ts)
    }

    /**
     * 设置RFC-1305中定义的根延迟。
     *
     * @param delay 根延迟
     */
    public override func setRootDelay(delay: Int32): Unit {
        setInt(ROOT_DELAY_INDEX, delay);
    }

    /**
     * 设置RFC-1305中定义的根离散度。
     *
     * @param dispersion 根离散度
     */
    public override func setRootDispersion(dispersion: Int32): Unit {
        setInt(ROOT_DISPERSION_INDEX, dispersion);
    }

    /**
     * 设置RFC-1305中定义的层级。
     *
     * @param stratum 层级
     */
    public override func setStratum(stratum: Int64): Unit {
        buf[STRATUM_INDEX] = UInt8(stratum & 0xFF)
    }

    /**
     * 在给定的数组索引处设置 NTP 时间戳。
     *
     * @param index 索引到字节数组。
     * @param t     TimeStamp
     */
    private func setTimestamp(index: Int64, t: ?TimeStamp): Unit {
        var ntpTime: Int64
        if (t.isNone()) {
            ntpTime = 0
        } else {
            ntpTime = t.getOrThrow().ntpValue()
        }
        // copy 64-bits from Long value into 8 x 8-bit bytes of array
        // one byte at a time shifting 8-bits for each position.
        for (i in 7..=0 : -1) {
            buf[index + i] = UInt8(ntpTime & 0xFF)
            ntpTime=ntpTime >> 8 ; // shift to next byte
        }
        // buf[index] |= 0x80; // only set if 1900 baseline....
    }

    /**
     * 使用NTP时间戳设置传输时间。如果 ts 为 None ，则使用零时间。
     *
     * @param ts NTP时间戳
     */
    public override func setTransmitTime(ts: ?TimeStamp): Unit {
        setTimestamp(Int64(TRANSMIT_TIMESTAMP_INDEX), ts);
    }
    /**
     * 设置RFC-1305中定义的NTP版本。
     *
     * @param version NTP版本
     */
    public override func setVersion(version: UInt32): Unit {
        buf[VERSION_INDEX] = UInt8(UInt32(buf[VERSION_INDEX]) & 0xC7 | ((version & 0x7) << VERSION_SHIFT))
    }

    /**
     * 返回NTP数据的详细信息字符串。
     *
     * @return NTP数据的详细信息字符串
     */
    public func toString(): String {
        return "[version:${getVersion()}, mode:${getMode()}, poll:${getPoll()}, precision:${getPrecision()}, delay:${getRootDelay()}, dispersion(ms):${getRootDispersionInMillisFloat64()}, id:${getReferenceIdString()}, xmitTime:${getTransmitTimeStamp().toDateString()}]"
    }
}
