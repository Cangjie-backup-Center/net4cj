package hnu.commons.net.ntp

from std import sync.*
from std import collection.ArrayList
from encoding import hex.*
from std import format.*

public class NtpV3Impl <: NtpV3Packet {
    let m: MultiConditionMonitor = MultiConditionMonitor()

    private static let MODE_INDEX: Int64 = 0;
    private static let MODE_SHIFT: Int32 = 0;

    private static let VERSION_INDEX: Int64 = 0;
    private static let VERSION_SHIFT: UInt32 = 3;

    private static let LI_INDEX: Int64 = 0;
    private static let LI_SHIFT: UInt32 = 6;

    private static let STRATUM_INDEX: Int64 = 1;
    private static let POLL_INDEX: Int64 = 2;
    private static let PRECISION_INDEX: Int64 = 3;

    private static let ROOT_DELAY_INDEX: Int64 = 4;
    private static let ROOT_DISPERSION_INDEX: Int64 = 8;
    private static let REFERENCE_ID_INDEX: Int64 = 12;

    private static let REFERENCE_TIMESTAMP_INDEX: Int64 = 16;
    private static let ORIGINATE_TIMESTAMP_INDEX: Int64 = 24;
    private static let RECEIVE_TIMESTAMP_INDEX: Int64 = 32;
    private static let TRANSMIT_TIMESTAMP_INDEX: Int64 = 40;

    //要发送的数据
    public var buf = Array<UInt8>()

    // //源代码中private volatile DatagramPacket dp;
    private var dp: ?UdpSocket = None;

    //要连接的远程端口
    public var remote: ?SocketAddress = None

    /** Creates a new instance of NtpV3Impl */
    public init() {
    }

    public init(useSocket: UdpSocket) {
        dp = useSocket
    }

    /**
     * Compares this object against the specified object. The result is {@code true} if and only if the argument is not <code>null</code> and is a
     * <code>NtpV3Impl</code> object that contains the same values as this object.
     *
     * @param obj the object to compare with.
     * @return {@code true} if the objects are the same; {@code false} otherwise.
     * @since 3.4
     */
    public func equals(obj: ?Object): Bool {
        if (obj.isNone() || !(obj is NtpV3Impl)) {
            return false;
        }

        var other: ?NtpV3Impl = obj as NtpV3Impl
        return this.buf == other.getOrThrow().buf;
    }

    /**
     * Returns the datagram packet with the NTP details already filled in.
     *
     * @return a datagram packet.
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
     * @return 4 bytes as 32-bit int
     */
    private func getInt(index: Int64): UInt32 {
        var i = UInt32(buf[index]) << 24 | UInt32(buf[index + 1]) << 16 | UInt32(buf[index + 2]) << 8 | UInt32(buf[index +
                    3]);
        return i;
    }

    /**
     * Returns leap indicator as defined in RFC-1305 which is a two-bit code: 0=no warning 1=last minute has 61 seconds 2=last minute has 59 seconds 3=alarm
     * condition (clock not synchronized)
     *
     * @return leap indicator as defined in RFC-1305.
     */
    public override func getLeapIndicator(): UInt32 {
        return UInt32(buf[LI_INDEX]) >> LI_SHIFT & 0x3;
    }

    /**
     * Get Long value represented by bits starting at specified index.
     *
     * @return 8 bytes as 64-bit long
     */
    private func getLong(index: Int64): UInt64 {
        var i = UInt64(buf[index]) << 56 | UInt64(buf[index + 1]) << 48 | UInt64(buf[index + 2]) << 40 |
            UInt64(buf[index + 3]) << 32 | UInt64(buf[index + 4]) << 24 | UInt64(buf[index + 5]) << 16 |
            UInt64(buf[index + 6]) << 8 | UInt64(buf[index + 7]);
        return i;
    }

    /**
     * Returns mode as defined in RFC-1305 which is a 3-bit integer whose value is indicated by the MODE_xxx parameters.
     *
     * @return mode as defined in RFC-1305.
     */
    public override func getMode() {
        return UInt32(buf[MODE_INDEX]) >> MODE_SHIFT & 0x7;
    }

    /**
     * Return human-readable name of message mode type as described in RFC 1305.
     *
     * @return mode name as string.
     */
    public override func getModeName(): String {
        return NtpUtils.getModeName(getMode());
    }

    /**
     * Returns the {@code originate} time as defined in RFC-1305.
     *
     * @return the {@code originate} time. Never returns null.
     */
    public override func getOriginateTimeStamp(): TimeStamp {
        return getTimestamp(ORIGINATE_TIMESTAMP_INDEX);
    }

    /**
     * Returns poll interval as defined in RFC-1305, which is an eight-bit signed integer indicating the maximum interval between successive messages, in
     * seconds to the nearest power of two (e.g. value of six indicates an interval of 64 seconds). The values that can appear in this field range from
     * NTP_MINPOLL to NTP_MAXPOLL inclusive.
     *
     * @return poll interval as defined in RFC-1305.
     */
    public override func getPoll(): Int32 {
        return Int32(buf[POLL_INDEX]);
    }

    /**
     * Returns precision as defined in RFC-1305 encoded as an 8-bit signed integer (seconds to the nearest power of two). Values normally range from -6 to -20.
     *
     * @return precision as defined in RFC-1305.
     */
    public override func getPrecision(): Int32 {
        return Int32(buf[PRECISION_INDEX]);
    }

    /**
     * Returns {@code receive} timestamp as defined in RFC-1305.
     *
     * @return the {@code receive} time. Never returns null.
     */
    public override func getReceiveTimeStamp(): TimeStamp {
        return getTimestamp(RECEIVE_TIMESTAMP_INDEX);
    }

    /**
     * Returns the reference id as defined in RFC-1305, which is a 32-bit integer whose value is dependent on several criteria.
     *
     * @return the reference id as defined in RFC-1305.
     */
    public override func getReferenceId(): UInt32 {
        return getInt(REFERENCE_ID_INDEX);
    }

    /**
     * Returns the reference id string. String cannot be null but value is dependent on the version of the NTP spec supported and stratum level. Value can be an
     * empty string, clock type string, IP address, or a hex string.
     *
     * @return the reference id string.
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
     * Returns the reference time as defined in RFC-1305.
     *
     * @return the reference time as <code>TimeStamp</code> object. Never returns null.
     */
    public override func getReferenceTimeStamp(): TimeStamp {
        return getTimestamp(REFERENCE_TIMESTAMP_INDEX);
    }

    /**
     * Return root delay as defined in RFC-1305, which is the total roundtrip delay to the primary reference source, in seconds. Values can take positive and
     * negative values, depending on clock precision and skew.
     *
     * @return root delay as defined in RFC-1305.
     */
    public override func getRootDelay(): UInt32 {
        return getInt(ROOT_DELAY_INDEX);
    }

    /**
     * Return root delay as defined in RFC-1305 in milliseconds, which is the total roundtrip delay to the primary reference source, in seconds. Values can take
     * positive and negative values, depending on clock precision and skew.
     *
     * @return root delay in milliseconds
     */
    public override func getRootDelayInMillisFloat64(): Float64 {
        var l: Float64 = Float64(getRootDelay());
        return l / 65.536;
    }

    /**
     * Returns root dispersion as defined in RFC-1305.
     *
     * @return root dispersion.
     */
    public override func getRootDispersion(): UInt32 {
        return getInt(ROOT_DISPERSION_INDEX);
    }

    /**
     * Returns root dispersion (as defined in RFC-1305) in milliseconds.
     *
     * @return root dispersion in milliseconds
     */
    public override func getRootDispersionInMillis(): Int64 {
        var l: UInt32 = getRootDispersion();
        return Int64(l * 1000) / 65536;
    }

    /**
     * Returns root dispersion (as defined in RFC-1305) in milliseconds as double precision value.
     *
     * @return root dispersion in milliseconds
     */
    public override func getRootDispersionInMillisDouble(): Float64 {
        var l: Float64 = Float64(getRootDispersion());
        return l / 65.536;
    }

    /**
     * Returns Stratum as defined in RFC-1305, which indicates the stratum level of the local clock, with values defined as follows: 0=unspecified, 1=primary
     * ref clock, and all others a secondary reference (via NTP).
     *
     * @return Stratum level as defined in RFC-1305.
     */
    public override func getStratum(): UInt32 {
        return UInt32(buf[STRATUM_INDEX]);
    }

    /**
     * Get NTP Timestamp at specified starting index.
     *
     * @param index index into data array
     * @return TimeStamp object for 64 bits starting at index
     */
    private func getTimestamp(index: Int64): TimeStamp {
        return TimeStamp(Int64(getLong(index)));
    }

    /**
     * Returns the {@code transmit} timestamp as defined in RFC-1305.
     *
     * @return the {@code transmit} timestamp as defined in RFC-1305. Never returns a null object.
     */
    public override func getTransmitTimeStamp(): TimeStamp {
        return getTimestamp(TRANSMIT_TIMESTAMP_INDEX);
    }

    /**
     * Return type of time packet. The values (e.g. NTP, TIME, ICMP, ...) correspond to the protocol used to obtain the timing information.
     *
     * @return packet type string identifier which in this case is "NTP".
     */
    public override func getType(): String {
        return "NTP";
    }

    /**
     * Returns NTP version number as defined in RFC-1305.
     *
     * @return NTP version number.
     */
    public override func getVersion(): UInt32 {
        return UInt32(buf[VERSION_INDEX]) >> VERSION_SHIFT & 0x7;
    }

    /**
     * Computes a hash code for this object. The result is the exclusive OR of the values of this object stored as a byte array.
     *
     * @return a hash code value for this object.
     * @since 3.4
     */
    public override func hashCode(): Int64 {
        if (buf.isEmpty()) {
            return 0;
        }
        var result: Int64 = 1;
        for (i in buf) {
            result = 31 * result + Int64(i)
        }
        return result;
    }

    private func idAsHex(): String {
        return getReferenceId().format("X"); //将数字转换为十六进制的字面量
    }

    /**
     * Returns Reference id as dotted IP address.
     *
     * @return refId as IP address string.
     */
    private func idAsIPAddress(): String {
        return "${UInt32(buf[REFERENCE_ID_INDEX])}.${UInt32(buf[REFERENCE_ID_INDEX + 1])}.${UInt32(buf[REFERENCE_ID_INDEX + 2])}. ${UInt32(buf[REFERENCE_ID_INDEX + 3])}"
    }

    private func idAsString(): String {
        let id: StringBuilder = StringBuilder()
        for (i in 0..=3) {
            var c: Char = Char(buf[REFERENCE_ID_INDEX + i])
            if (c == '0') { // 0-terminated string
                break;
            }
            id.append(c);
        }
        return id.toString();
    }

    /**
     * Set the contents of this object from source datagram packet.
     *
     * @param srcDp source DatagramPacket to copy contents from, never null.
     * @throws IllegalArgumentException if srcDp is null or byte length is less than minimum length of 48 bytes
     */
    //设置和端口相关的成员变量，值更改了本类中相关成员，并未对实际打开的端口造成影响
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
     * Set integer value at index position.
     *
     * @param idx   index position
     * @param value 32-bit int value
     */
    private func setInt(idx: Int64, value: Int64): Unit {
        for (i in 3..=0 : -1) {
            buf[idx + i] = UInt8(value & 0xff)
            value >> 8 // shift right one-byte
        }
    }

    /**
     * Set leap indicator as defined in RFC-1305.
     *
     * @param li leap indicator.
     */
    public override func setLeapIndicator(li: Int32): Unit {
        buf[LI_INDEX] = UInt8((buf[LI_INDEX] & 0x3F | UInt8((li & 0x3) << LI_SHIFT)))
    }

    /**
     * Set mode as defined in RFC-1305.
     *
     * @param mode the mode to set
     */
    public override func setMode(mode: Int32): Unit {
        buf[MODE_INDEX] = UInt8(Int32(buf[MODE_INDEX]) & 0xF8 | (mode & 0x7))
    }

    /**
     * Set originate timestamp given NTP TimeStamp object. If <code>ts</code> is null then zero time is used.
     *
     * @param ts NTP timestamp
     */
    public override func setOriginateTimeStamp(ts: TimeStamp): Unit {
        setTimestamp(Int64(ORIGINATE_TIMESTAMP_INDEX), ts)
    }

    /**
     * Set poll interval as defined in RFC-1305.
     *
     * @param poll poll interval.
     */
    public override func setPoll(poll: Int32): Unit {
        buf[POLL_INDEX] = UInt8(poll & 0xFF)
    }

    /**
     * Set precision as defined in RFC-1305.
     *
     * @param precision the precision to set
     * @since 3.4
     */
    public override func setPrecision(precision: Int32): Unit {
        buf[PRECISION_INDEX] = UInt8(precision & 0xFF)
    }

    /**
     * Set receive timestamp given NTP TimeStamp object. If <code>ts</code> is null then zero time is used.
     *
     * @param ts timestamp
     */
    public override func setReceiveTimeStamp(ts: TimeStamp): Unit {
        setTimestamp(Int64(RECEIVE_TIMESTAMP_INDEX), ts)
    }

    /**
     * Set reference clock identifier field with 32-bit unsigned integer value. See RFC-1305 for description.
     *
     * @param refId reference clock identifier.
     */
    public override func setReferenceId(refId: Int64): Unit {
        setInt(REFERENCE_ID_INDEX, refId);
    }

    /**
     * Set Reference time with NTP timestamp. If <code>ts</code> is null then zero time is used.
     *
     * @param ts NTP timestamp
     */
    public override func setReferenceTime(ts: TimeStamp): Unit {
        setTimestamp(Int64(REFERENCE_TIMESTAMP_INDEX), ts)
    }

    /**
     * Set root delay as defined in RFC-1305.
     *
     * @param delay root delay
     * @since 3.4
     */
    public override func setRootDelay(delay: Int64): Unit {
        setInt(ROOT_DELAY_INDEX, delay);
    }

    /**
     * Set root dispersion as defined in RFC-1305.
     *
     * @param dispersion root dispersion
     * @since 3.4
     */
    public override func setRootDispersion(dispersion: Int64): Unit {
        setInt(ROOT_DISPERSION_INDEX, dispersion);
    }

    /**
     * Set stratum level as defined in RFC-1305.
     *
     * @param stratum stratum level.
     */
    public override func setStratum(stratum: Int64): Unit {
        buf[STRATUM_INDEX] = UInt8(stratum & 0xFF)
    }

    /**
     * Sets the NTP timestamp at the given array index.
     *
     * @param index index into the byte array.
     * @param t     TimeStamp.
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
            ntpTime >> 8; // shift to next byte
        }
        // buf[index] |= 0x80; // only set if 1900 baseline....
    }

    /**
     * Set transmit time with NTP timestamp. If <code>ts</code> is null then zero time is used.
     *
     * @param ts NTP timestamp
     */
    public override func setTransmitTime(ts: TimeStamp): Unit {
        setTimestamp(Int64(TRANSMIT_TIMESTAMP_INDEX), ts);
    }

    /**
     * Set NTP version as defined in RFC-1305.
     *
     * @param version NTP version.
     */
    public override func setVersion(version: UInt32): Unit {
        buf[VERSION_INDEX] = UInt8(UInt32(buf[VERSION_INDEX]) & 0xC7 | ((version & 0x7) << VERSION_SHIFT))
    }

    /**
     * Returns details of NTP packet as a string.
     *
     * @return details of NTP packet as a string.
     */
    public func toString(): String {
        return "[version:${getVersion()}, mode:${getMode()}, poll:${getPoll()}, precision:${getPrecision()}, delay:${getRootDelay()}, dispersion(ms):${getRootDispersionInMillisDouble()}, id:${getReferenceIdString()}, xmitTime:${getTransmitTimeStamp().toDateString()}]"
    }
}
