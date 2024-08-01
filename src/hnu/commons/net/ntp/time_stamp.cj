package hnu.commons.net.ntp

from serialization import serialization.*
from std import convert.*
from std import time.DateTime
from std import time.Duration
from std import math.round
/**
 * TimeStamp 类表示网络时间协议（NTP）时间戳，按照 RFC-1305 和简单网络时间协议（SNTP，RFC-2030）定义。
 * 它包含一个64位无符号定点数，表示相对于1900年1月1日0时0分0秒的时间，单位为秒。
 * 高阶的32位用来表示整数秒部分，低阶的32位用来表示小数部分。小数部分中，精确度大约为200皮秒。
 * 当日期超过 MAX_LONG 并且回归到0时，假定溢出日期为2036年而非1900年。
 * 根据最高有效位（MSB）选定时间基准：如果 MSB=0，则使用2036年作为基准；如果 MSB=1，则使用1900年作为基准。
 */
public class TimeStamp <: Serializable<TimeStamp> & Comparable<TimeStamp> {
    //用于验证序列化对象的版本
    private static let serialVersionUID: Int64 = 8139806907588338737

    /**
     * 如果 bit-0 = 0，则基准NTP时间是2036年2月7日 @ 06:28:16 UTC。
     */
    protected static let msb0baseTime: Int64 = 2085978496000

    /**
     * 如果 bit-0 = 1，则基准NTP时间是1900年1月1日 @ 01:00:00 UTC。
     */
    protected static let msb1baseTime: Int64 = -2208988800000

    /**
     * 默认的 NTP 日期字符串格式。例如：Fri, Sep 12 2003 21:06:23.860。
     */
    public static let NTP_DATE_FORMAT: String = "www, MMM dd YYYY HH:mm:ss.S"

    /**NTP 时间戳的值。*/
    private let ntpTime: Int64

    /**用于处理时间戳到日期和时间字符串的格式化，针对本地时区。*/
    private var simpleFormatter: ?DateTime = None

    /**用于处理时间戳到日期和时间字符串的格式化，针对 UTC 时区。*/
    private var utcFormatter: ?DateTime = None

    // /**
    //  * Constructs a newly allocated NTP timestamp object that represents the Java Date argument.
    //  *
    //  * @param d - the Date to be represented by the Timestamp object.
    //  */
    // public init(final Date d) {
    //     ntpTime = d == null ? 0 : toNtpTime(d.getTime());
    // }

    /**
     * 创建一个 TimeStamp 对象，使用给定64位长整型参数对时间戳进行赋值。
     *
     * @param ntpTime 要用来初始化 NTP 时间戳对象的时间戳值
     */
    public init(ntpTime: Int64) {
        this.ntpTime = ntpTime
    }

    /**
     * 创建一个 TimeStamp 对象，从给定的十六进制形式的字符串（例如 "c1a089bd.fc904f6d"）获取时间戳的值。
     *
     * @param hexStamp 十六进制字符串表示的NTP时间戳
     * @throws NumberFormatException 给定的字符串为 None ，不包含可解析的时间戳
     */
    public init(hexStamp: ?String) {
        ntpTime = decodeNtpHexString(hexStamp)
    }

    /**
     * 将给定 Int64 类型的整数转换为8字符十六进制字符串，并用0填充高位。
     *
     * @param buf  附加前导0的 StringBuilder
     * @param l  给定 Int64 类型的整数
     */
    private static func appendHexString(buf: StringBuilder, l: Int64): Unit {
        let s: String = l.format("X")
        for (i in s.size..8) {
            buf.append('0')
        }
        buf.append(s)
    }

    /**
     * 将 NTP 时间戳十六进制字符串（例如“c1a089bd.fc904f6d”）转换为 NTP 64 位无符号定点数。
     *
     * @param hexString 要转换的字符串
     *
     * @return NTP 64位时间戳值。
     * @throws NumberFormatException 给定的字符串为 None ，不包含可解析的时间戳
     */
    protected static func decodeNtpHexString(hexString: ?String): Int64 {
        if (hexString.isNone()) {
            throw NumberFormatException("hexString is empty")
        } else if (hexString.getOrThrow().isEmpty()) {
            return 0;
        } else {
            var splString: Array<String> = hexString.getOrThrow().split(".")
            if (splString.size == 1) {
                return Int64.parse("0x" + hexString.getOrThrow()) << 32 // no decimal
            }
            return Int64.parse("0x" + splString[0]) << 32 | Int64.parse("0x" + splString[1]);
        }
    }

    /**
     * 构造一个 NTP TimeStamp 对象，并初始化为分配时的本地时区时间，精确到最近的毫秒。
     *
     * @return 使用当前时间设置的 NTP TimeStamp 对象
     */
    public static func getCurrentTime(): TimeStamp {
        return getNtpTime(DateTime.now().toUnixTimeStamp().toMilliseconds())
    }

    /**
     * 将给定时间转换为 NTP TimeStamp 对象。
     *
     * @param dateMillis 自 1970年1月1日00:00:00 GMT 以来的毫秒数
     * @return 指定日期的 NTP TimeStamp 对象
     */
    public static func getNtpTime(dateMillis: Int64): TimeStamp {
        return TimeStamp(toNtpTime(dateMillis))
    }

    /**
     * 将64位 NTP 时间戳转换为自 1970年1月1日00:00:00 GMT 以来的毫秒数。
     *
     * @param ntpTimeValue 输入的64位无符号定点数
     * @return 此NTP时间戳值表示的自 1970年1月1日00:00:00 GMT 以来的毫秒数
     */
    public func getTime(ntpTimeValue: Int64): Int64 {
        var seconds: Int64 = ntpTimeValue >> 32 & 0xffffffff // high-order 32-bits
        var fraction: Int64 = ntpTimeValue & 0xffffffff // low-order 32-bits

        // Use round-off on fractional part to preserve going to lower precision
        //不知道强制转换时有无四舍五入，原函数中四舍五入了
        // fraction = Math.round(1000D * fraction / 0x100000000L);
        fraction = Int64(round(Float64(1000 * fraction) / Float64(0x100000000)))

        let msb = seconds & 0x80000000
        if (msb == 0) {
            // use base: 7-Feb-2036 @ 06:28:16 UTC
            return msb0baseTime + seconds * 1000 + fraction
        }
        // use base: 1-Jan-1900 @ 01:00:00 UTC
        return msb1baseTime + seconds * 1000 + fraction
    }

    /**
     * 将字符串参数解析为 NTP 十六进制时间戳表示形式（例如 "c1a089bd.fc904f6d"），并创建对应 TimeStamp 对象。
     *
     * @param s 十六进制字符串
     * @return 给定字符串对应的 TimeStamp 对象
     * @throws NumberFormatException 给定的字符串为 None ，不包含可解析的时间戳
     */
    public static func parseNtpString(s: ?String): TimeStamp {
        return TimeStamp(decodeNtpHexString(s))
    }

    /**
     * 将给定时间（毫秒数）转换为64位 NTP 时间表示形式。
     *
     * @param millis 自 1970年1月1日00:00:00 GMT 以来的毫秒数
     * @return 对应的 NTP 时间戳表示的值
     */
    protected static func toNtpTime(millis: Int64): Int64 {
        let useBase1: Bool = millis < msb0baseTime // time < Feb-2036
        var baseTimeMillis: Int64
        if (useBase1) {
            baseTimeMillis = millis - msb1baseTime // dates <= Feb-2036
        } else {
            // if base0 needed for dates >= Feb-2036
            baseTimeMillis = millis - msb0baseTime
        }

        var seconds: Int64 = baseTimeMillis / 1000
        var fraction: Int64 = baseTimeMillis % 1000 * 0x100000000 / 1000

        if (useBase1) {
            seconds |= 0x80000000 // set high-order bit if msb1baseTime 1900 used
        }

        return seconds << 32 | fraction
    }

    /**
     * 将64位 NTP 时间戳值转换为字符串表示形式。\n
     * NTP时间戳值以十六进制字符串表示，其中秒和小数秒部分由小数点分隔；例如，c1a089bd.fc904f6d == Tue, Dec 10 2002 10:41:49.986
     *
     * @param ntpTime 64位时间戳
     * @return 表示NTP时间戳64位无符号定点数的十六进制字符串，秒和小数秒部分由小数点分隔
     */
    public func toString(ntpTime: Int64): String {
        let buf: StringBuilder = StringBuilder();
        // high-order second bits (32..63) as hexstring
        appendHexString(buf, ntpTime >> 32 & 0xffffffff)

        // low-order fractional seconds bits (0..31) as hexstring
        buf.append('.');
        appendHexString(buf, ntpTime & 0xffffffff);

        return buf.toString();
    }

    /**
     * 比较两个时间戳的大小。
     *
     * @param anotherTimeStamp 用于比较的另一个时间戳 {@link TimeStamp} 对象。
     * @return 如果参数 TimeStamp 等于此 TimeStamp，则返回值为 Ordering.GT;\n
     *         如果此 TimeStamp 在数值上小于 TimeStamp 参数，则返回值为 Ordering.LT;\n
     *         如果此 TimeStamp 在数值上大于 TimeStamp 参数，则返回值为 Ordering.GT 。
     */
    public override func compare(anotherTimeStamp: TimeStamp): Ordering {
        let thisVal = this.ntpTime;
        let anotherVal = anotherTimeStamp.ntpTime;
        if (thisVal < anotherVal) {
            return Ordering.LT
        } else if (thisVal == anotherVal) {
            return Ordering.EQ
        } else {
            return Ordering.GT
        }
    }

    /**
     * 比较此对象与指定对象是否相等。\n
     * 如果参数为含有与此对象相同时间戳值的 TimeStamp 对象，则返回 true 。
     *
     * @param obj 要与之比较的对象。
     * @return 如果对象相同，则返回 true ；否则返回 false 。
     */
    public func equal(t: Object): Bool {
        if (t is TimeStamp) {
            var other = (t as TimeStamp).getOrThrow()
            return ntpTime == other.ntpValue();
        }
        return false
    }

    // /**
    //  * Converts NTP timestamp to Java Date object.
    //  *
    //  * @return NTP Timestamp in Java Date
    //  */
    // public Date getDate() {
    //     return new Date(getTime(ntpTime));
    // }

    /**
     * 返回表示此 NTP 时间戳的低位 32 位，即表示小数秒部分。
     *
     * @return 此 NTP 时间戳表示的小数秒部分
     */
    public func getFraction(): Int64 {
        return ntpTime & 0xffffffff;
    }

    /**
     * 返回表示此 NTP 时间戳的高位 32 位，即表示秒数部分。
     *
     * @return 此 NTP 时间戳表示的秒数部分。
     */
    public func getSeconds(): Int64 {
        return ntpTime >> 32 & 0xffffffff;
    }

    /**
     * 将 NTP 时间戳转换为自 1970年1月1日00:00:00 GMT 以来的毫秒数。
     *
     * @return 此 NTP 时间戳值表示的自 1970年1月1日 00:00:00 GMT 以来的毫秒数
     */
    public func getTime(): Int64 {
        return getTime(ntpTime);
    }

    /**
     * 计算此 Timestamp 的哈希码。\n
     * 结果是由此 TimeStamp 对象表示的64位无符号定点数值的前后两个部分的异或值。
     * @return 此对象的哈希码值
     */
    public func hashCode(): Int32 {
        var tempnum: Int64 = (ntpTime & 0xffffffff) ^ (ntpTime >> 32 & 0xffffffff)
        var hashnum: Int32
        if ((tempnum & 0x80000000) == 0) {
            hashnum = Int32(tempnum)
        } else {
            var temp: Int64 = 0x100000000 - tempnum
            hashnum = -Int32(temp)
        }
        return hashnum
    }

    /**
     * 将此 Timestamp 的值作为 Int64 类型的整数值返回。
     *
     * @return 此对象表示的 Int64 类型的整数值
     */
    public func ntpValue(): Int64 {
        return ntpTime;
    }

    /**
     * 将此 TimeStamp 对象的值转换为格式化的字符串，格式为 NTP_DATE_FORMAT 的值"EEE, MMM dd yyyy HH:mm:ss.SSS"
     * @return 此日期在本地时区的字符串表示形式
     */
    public func toDateString(): String {
        if (simpleFormatter.isNone()) {
            var intervaltime: Duration = Duration.millisecond * getTime()
            simpleFormatter = DateTime.fromUnixTimeStamp(intervaltime).inLocal()
        }
        return simpleFormatter.getOrThrow().toString(NTP_DATE_FORMAT)
    }

    /**
     * 将此 TimeStamp 对象的值转换为字符串表示形式。\n
     * NTP时间戳值以十六进制字符串表示，其中秒和小数秒部分由小数点分隔；例如，c1a089bd.fc904f6d == Tue, Dec 10 2002 10:41:49.986
     *
     * @return 表示NTP时间戳64位无符号定点数的十六进制字符串，秒和小数秒部分由小数点分隔
     */
    public func toString(): String {
        return toString(ntpTime);
    }

    /*
     * Serialization is unnecessary for this class. Reject attempts to do so until such time as the Serializable attribute can be dropped.
     */

    /**
     * 将此将此 TimeStamp 对象的值转换为格式化的字符串，格式为：\n
     * EEE, MMM dd yyyy HH:mm:ss.SSS UTC
     *
     * @return 此日期在 UTC 时区的字符串表示形式
     */
    public func toUTCString(): String {
        if (utcFormatter.isNone()) {
            var intervaltime: Duration = Duration.millisecond * getTime()
            utcFormatter = DateTime.fromUnixTimeStamp(intervaltime).inUTC()
        }
        return utcFormatter.getOrThrow().toString(NTP_DATE_FORMAT + " UTC")
    }

    // private func readObject(in:DataModel) : Unit{
    //     throw new UnsupportedOperationException("Serialization is not supported");
    // }
    /**
     * 将 DataModel 反序列化为 TimeStamp 对象。TimeStamp 不支持反序列化操作。
     * @throws UnsupportedOperationException TimeStamp 不支持反序列化操作
     */
    public static func deserialize(modelin: DataModel): TimeStamp {
        throw UnsupportedOperationException("Deserialization is not supported");
    }

    // private void writeObject(final java.io.ObjectOutputStream out) {
    //         throw new UnsupportedOperationException("Serialization is not supported");
    //     }
    /**
     * 将自身序列化为 DataModel。TimeStamp 不支持序列化操作。
     * @throws UnsupportedOperationException TimeStamp 不支持反序列化操作
     */
    public func serialize(): DataModel {
        throw UnsupportedOperationException("Serialization is not supported");
    }

    /**
     * 比较 TimeStamp 对象是否不相等。
     * @param that 比较的另外一个 TimeStamp 对象
     * @return 不相等返回 true，相等返回 false
     */
    public operator func !=(that: TimeStamp): Bool {
        return this.ntpTime != that.ntpTime
    }

    /**
     * 比较 TimeStamp 对象是否相等。
     * @param that 比较的另外一个 TimeStamp 对象
     * @return 相等返回 true，不相等返回 false
     */
    public operator func ==(that: TimeStamp): Bool {
        return this.ntpTime == that.ntpTime
    }

    /**
     * 比较 TimeStamp 对象的大小。
     * @param that 比较的另外一个 TimeStamp 对象
     * @return 原 TimeStamp 对象小于 that TimeStamp 对象返回 true ，否则返回 false
     */
    public operator func <(that: TimeStamp): Bool {
        return this.ntpTime < that.ntpTime
    }

    /**
     * 比较 TimeStamp 对象的大小。
     * @param that 比较的另外一个 TimeStamp 对象
     * @return 原 TimeStamp 对象小于等于 that TimeStamp 对象返回 true ，否则返回 false
     */
    public operator func <=(that: TimeStamp): Bool {
        return this.ntpTime <= that.ntpTime
    }

    /**
     * 比较 TimeStamp 对象的大小。
     * @param that 比较的另外一个 TimeStamp 对象
     * @return 原 TimeStamp 对象大于 that TimeStamp 对象返回 true ，否则返回 false
     */
    public operator func >(that: TimeStamp): Bool {
        return this.ntpTime > that.ntpTime
    }

    /**
     * 比较 TimeStamp 对象的大小。
     * @param that 比较的另外一个 TimeStamp 对象
     * @return 原 TimeStamp 对象大于等于 that TimeStamp 对象返回 true ，否则返回 false
     */
    public operator func >=(that: TimeStamp): Bool {
        return this.ntpTime >= that.ntpTime
    }
}
