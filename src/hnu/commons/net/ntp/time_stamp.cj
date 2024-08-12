package hnu.commons.net.ntp

from serialization import serialization.*
from std import convert.*
from std import time.DateTime
from std import time.Duration
/**
 * TimeStamp class represents the Network Time Protocol (NTP) timestamp as defined in RFC-1305 and SNTP (RFC-2030). It is represented as a 64-bit unsigned
 * fixed-point number in seconds relative to 0-hour on 1-January-1900. The 32-bit low-order bits are the fractional seconds whose precision is about 200
 * picoseconds. Assumes overflow date when date passes MAX_LONG and reverts back to 0 is 2036 and not 1900. Test for most significant bit: if MSB=0 then 2036
 * basis is used otherwise 1900 if MSB=1.
 * <p>
 * Methods exist to convert NTP timestamps to and from the equivalent Java date representation, which is the number of milliseconds since the standard base time
 * known as "the epoch", namely January 1, 1970, 00:00:00 GMT.
 * </p>
 *
 * @see java.util.Date
 */
public class TimeStamp <: Serializable<TimeStamp> & Comparable<TimeStamp> {
    private static let serialVersionUID: Int64 = 8139806907588338737

    /**
     * Baseline NTP time if bit-0=0 is 7-Feb-2036 @ 06:28:16 UTC
     */
    protected static let msb0baseTime: Int64 = 2085978496000

    /**
     * Baseline NTP time if bit-0=1 is 1-Jan-1900 @ 01:00:00 UTC
     */
    protected static let msb1baseTime: Int64 = -2208988800000

    /**
     * Default NTP date string format. E.g. Fri, Sep 12 2003 21:06:23.860. See <code>java.text.SimpleDateFormat</code> for code descriptions.
     */
    public static let NTP_DATE_FORMAT: String = "EEE, MMM dd yyyy HH:mm:ss.SSS"

    /**
     * NTP timestamp value: 64-bit unsigned fixed-point number as defined in RFC-1305 with high-order 32 bits the seconds field and the low-order 32-bits the
     * fractional field.
     */
    private let ntpTime: Int64

    private var simpleFormatter: ?DateTime = None

    private var utcFormatter: ?DateTime = None

    /**
     * Constructs a newly allocated NTP timestamp object that represents the Java Date argument.
     *
     * @param d - the Date to be represented by the Timestamp object.
     */
    // public init(final Date d) {
    //     ntpTime = d == null ? 0 : toNtpTime(d.getTime());
    // }

    /**
     * Constructs a newly allocated NTP timestamp object that represents the native 64-bit long argument.
     *
     * @param ntpTime the timestamp
     */
    public init(ntpTime: Int64) {
        this.ntpTime = ntpTime
    }

    /**
     * Constructs a newly allocated NTP timestamp object that represents the value represented by the string in hexdecimal form (e.g. "c1a089bd.fc904f6d").
     *
     * @param hexStamp the hex timestamp
     *
     * @throws NumberFormatException - if the string does not contain a parsable timestamp.
     */
    public init(hexStamp: String) {
        ntpTime = decodeNtpHexString(hexStamp)
    }

    /**
     * Left-pad 8-character hex string with 0's
     *
     * @param buf - StringBuilder which is appended with leading 0's.
     * @param l   - a long.
     */
    private static func appendHexString(buf: StringBuilder, l: Int64): Unit {
        let s: String = l.format("X")
        for (i in s.size..8) {
            buf.append('0')
        }
        buf.append(s)
    }

    /**
     * Convert NTP timestamp hexstring (e.g. "c1a089bd.fc904f6d") to the NTP 64-bit unsigned fixed-point number.
     *
     * @param hexString the string to convert
     *
     * @return NTP 64-bit timestamp value.
     * @throws NumberFormatException - if the string does not contain a parsable timestamp.
     */
    protected static func decodeNtpHexString(hexString: ?String): Int64 {
        if (hexString.isNone()) {
            throw NumberFormatException("hexString is empty")
        }
        var splString: Array<String> = hexString.getOrThrow().split(".")
        if (splString.size == 1) {
            if (hexString.getOrThrow().isEmpty()) {
                return 0;
            }

            //测试的时候需要查看一下 十六进制能不能正确转换为Int64
            return Int64.parse(hexString.getOrThrow()) << 32 // no decimal
        }

        return Int64.parse(splString[0]) << 32 | Int64.parse(splString[1]);
    }

    /**
     * Constructs a NTP timestamp object and initializes it so that it represents the time at which it was allocated, measured to the nearest millisecond.
     *
     * @return NTP timestamp object set to the current time.
     * @see System#currentTimeMillis()
     */
    public static func getCurrentTime(): TimeStamp {
        return getNtpTime(DateTime.now().toUnixTimeStamp().toMilliseconds())
    }

    // initialization of static time bases
    /*
     * static { TimeZone utcZone = TimeZone.getTimeZone("UTC"); Calendar calendar = Calendar.getInstance(utcZone); calendar.set(1900, Calendar.JANUARY, 1, 0, 0,
     * 0); calendar.set(Calendar.MILLISECOND, 0); msb1baseTime = calendar.getTime().getTime(); calendar.set(2036, Calendar.FEBRUARY, 7, 6, 28, 16);
     * calendar.set(Calendar.MILLISECOND, 0); msb0baseTime = calendar.getTime().getTime(); }
     */

    /**
     * Helper method to convert Java time to NTP timestamp object. Note that Java time (milliseconds) by definition has less precision than NTP time
     * (picoseconds) so converting Ntptime to Javatime and back to Ntptime loses precision. For example, Tue, Dec 17 2002 09:07:24.810 is represented by a
     * single Java-based time value of f22cd1fc8a, but its NTP equivalent are all values from c1a9ae1c.cf5c28f5 to c1a9ae1c.cf9db22c.
     *
     * @param dateMillis the milliseconds since January 1, 1970, 00:00:00 GMT.
     * @return NTP timestamp object at the specified date.
     */
    public static func getNtpTime(dateMillis: Int64): TimeStamp {
        return TimeStamp(toNtpTime(dateMillis))
    }

    /**
     * Converts 64-bit NTP timestamp to Java standard time.
     *
     * Note that java time (milliseconds) by definition has less precision than NTP time (picoseconds) so converting NTP timestamp to java time and back to NTP
     * timestamp loses precision. For example, Tue, Dec 17 2002 09:07:24.810 EST is represented by a single Java-based time value of f22cd1fc8a, but its NTP
     * equivalent are all values ranging from c1a9ae1c.cf5c28f5 to c1a9ae1c.cf9db22c.
     *
     * @param ntpTimeValue the input time
     * @return the number of milliseconds since January 1, 1970, 00:00:00 GMT represented by this NTP timestamp value.
     */
    public func getTime(ntpTimeValue: Int64): Int64 {
        var seconds: Int64 = ntpTimeValue >> 32 & 0xffffffff // high-order 32-bits
        var fraction: Int64 = ntpTimeValue & 0xffffffff // low-order 32-bits

        // Use round-off on fractional part to preserve going to lower precision
        //不知道强制转换时有无四舍五入，原函数中四舍五入了
        // fraction = Math.round(1000D * fraction / 0x100000000L);
        fraction = Int64(Float64(1000 * fraction) / Float64(0x100000000))

        /*
         * If the most significant bit (MSB) on the seconds field is set we use a different time base. The following text is a quote from RFC-2030 (SNTP v4):
         *
         * If bit 0 is set, the UTC time is in the range 1968-2036 and UTC time is reckoned from 0h 0m 0s UTC on 1 January 1900. If bit 0 is not set, the time
         * is in the range 2036-2104 and UTC time is reckoned from 6h 28m 16s UTC on 7 February 2036.
         */
        let msb = seconds & 0x80000000
        if (msb == 0) {
            // use base: 7-Feb-2036 @ 06:28:16 UTC
            return msb0baseTime + seconds * 1000 + fraction
        }
        // use base: 1-Jan-1900 @ 01:00:00 UTC
        return msb1baseTime + seconds * 1000 + fraction
    }

    /**
     * Parses the string argument as a NTP hexidecimal timestamp representation string (e.g. "c1a089bd.fc904f6d").
     *
     * @param s - hexstring.
     * @return the Timestamp represented by the argument in hexidecimal.
     * @throws NumberFormatException - if the string does not contain a parsable timestamp.
     */
    public static func parseNtpString(s: String): TimeStamp {
        return TimeStamp(decodeNtpHexString(s))
    }

    /**
     * Converts Java time to 64-bit NTP time representation.
     *
     * @param millis Java time
     * @return NTP timestamp representation of Java time value.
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
            seconds = seconds | 0x80000000 // set high-order bit if msb1baseTime 1900 used
        }

        return seconds << 32 | fraction
    }

    /**
     * Converts 64-bit NTP timestamp value to a <code>String</code>. The NTP timestamp value is represented as hex string with seconds separated by fractional
     * seconds by a decimal point; e.g. c1a089bd.fc904f6d == Tue, Dec 10 2002 10:41:49.986
     *
     * @param ntpTime the 64 bit timestamp
     *
     * @return NTP timestamp 64-bit long value as hex string with seconds separated by fractional seconds.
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
     * Compares two Timestamps numerically.
     *
     * @param anotherTimeStamp - the <code>TimeStamp</code> to be compared.
     * @return the value <code>0</code> if the argument TimeStamp is equal to this TimeStamp; a value less than <code>0</code> if this TimeStamp is numerically
     *         less than the TimeStamp argument; and a value greater than <code>0</code> if this TimeStamp is numerically greater than the TimeStamp argument
     *         (signed comparison).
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
     * Compares this object against the specified object. The result is {@code true} if and only if the argument is not <code>null</code> and is a
     * <code>Long</code> object that contains the same <code>long</code> value as this object.
     *
     * @param obj the object to compare with.
     * @return {@code true} if the objects are the same; {@code false} otherwise.
     */
    public func equal(t: Object): Bool {
        if(t is TimeStamp){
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
     * Returns low-order 32-bits representing the fractional seconds.
     *
     * @return fractional seconds represented by this NTP timestamp.
     */
    public func getFraction(): Int64 {
        return ntpTime & 0xffffffff;
    }

    /**
     * Returns high-order 32-bits representing the seconds of this NTP timestamp.
     *
     * @return seconds represented by this NTP timestamp.
     */
    public func getSeconds(): Int64 {
        return ntpTime >> 32 & 0xffffffff;
    }

    /**
     * Converts NTP timestamp to Java standard time.
     *
     * @return the number of milliseconds since January 1, 1970, 00:00:00 GMT represented by this NTP timestamp value.
     */
    public func getTime(): Int64 {
        return getTime(ntpTime);
    }

    /**
     * Computes a hash code for this Timestamp. The result is the exclusive OR of the two halves of the primitive <code>long</code> value represented by this
     * <code>TimeStamp</code> object. That is, the hash code is the value of the expression: <blockquote>
     *
     * <pre>
     * {@code
     * (int) (this.ntpValue() ^ (this.ntpValue() >>> 32))
     * }
     * </pre>
     *
     * </blockquote>
     *
     * @return a hash code value for this object.
     */
    public func hashCode(): Int64 {
        return ntpTime ^ (ntpTime >> 32 & 0xffffffff)
    }

    /**
     * Returns the value of this Timestamp as a long value.
     *
     * @return the 64-bit long value represented by this object.
     */
    public func ntpValue(): Int64 {
        return ntpTime;
    }

    /**
     * Converts this <code>TimeStamp</code> object to a <code>String</code> of the form: <blockquote>
     *
     * <pre>
     * EEE, MMM dd yyyy HH:mm:ss.SSS
     * </pre>
     *
     * </blockquote> See java.text.SimpleDataFormat for code descriptions.
     *
     * @return a string representation of this date.
     */
    public func toDateString(): String {
        if (simpleFormatter.isNone()) {
            var intervaltime: Duration = Duration.millisecond * getTime()
            simpleFormatter = DateTime.fromUnixTimeStamp(intervaltime)
        }
        return simpleFormatter.getOrThrow().toString(NTP_DATE_FORMAT)
    }

    /**
     * Converts this <code>TimeStamp</code> object to a <code>String</code>. The NTP timestamp 64-bit long value is represented as hex string with seconds
     * separated by fractional seconds by a decimal point; e.g. c1a089bd.fc904f6d == Tue, Dec 10 2002 10:41:49.986
     *
     * @return NTP timestamp 64-bit long value as hex string with seconds separated by fractional seconds.
     */
    public func toString(): String {
        return toString(ntpTime);
    }

    /*
     * Serialization is unnecessary for this class. Reject attempts to do so until such time as the Serializable attribute can be dropped.
     */

    /**
     * Converts this <code>TimeStamp</code> object to a <code>String</code> of the form: <blockquote>
     *
     * <pre>
     * EEE, MMM dd yyyy HH:mm:ss.SSS UTC
     * </pre>
     *
     * </blockquote> See java.text.SimpleDataFormat for code descriptions.
     *
     * @return a string representation of this date in UTC.
     */
    public func toUTCString(): String {
        if (utcFormatter.isNone()) {
            var intervaltime: Duration = Duration.millisecond * getTime()
            utcFormatter = DateTime.fromUnixTimeStamp(intervaltime).inUTC()
        }
        return utcFormatter.getOrThrow().toString(NTP_DATE_FORMAT + " 'UTC'")
    }

    // private func readObject(in:DataModel) : Unit{
    //     throw new UnsupportedOperationException("Serialization is not supported");
    // }
    public static func deserialize(modelin: DataModel): TimeStamp {
        throw UnsupportedOperationException("Deserialization is not supported");
    }

    // private void writeObject(final java.io.ObjectOutputStream out) {
    //         throw new UnsupportedOperationException("Serialization is not supported");
    //     }
    public func serialize(): DataModel {
        throw UnsupportedOperationException("Serialization is not supported");
    }

    public operator func !=(that: TimeStamp): Bool {
        return this.ntpTime != that.ntpTime
    }

    public operator func ==(that: TimeStamp): Bool {
        return this.ntpTime == that.ntpTime
    }

    public operator func <(that: TimeStamp): Bool {
        return this.ntpTime < that.ntpTime
    }

    public operator func <=(that: TimeStamp): Bool {
        return this.ntpTime <= that.ntpTime
    }
    public operator func >(that: TimeStamp): Bool {
        return this.ntpTime > that.ntpTime
    }
    public operator func >=(that: TimeStamp): Bool {
        return this.ntpTime >= that.ntpTime
    }
}
