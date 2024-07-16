package hnu.commons.net.ntp

from std import socket.UdpSocket

public abstract class NtpV3Packet <: Hashable {

    /**
     * Standard NTP UDP port
     */
    static let NTP_PORT: UInt16 = 123;

    static let LI_NO_WARNING: Int32 = 0;
    static let LI_LAST_MINUTE_HAS_61_SECONDS: Int32 = 1;
    static let LI_LAST_MINUTE_HAS_59_SECONDS: Int32 = 2;
    static let LI_ALARM_CONDITION: Int32 = 3;

    // mode options
    /** Mode option {@value}. */
    static let MODE_RESERVED: Int32 = 0;

    /** Mode option {@value}. */
    static let MODE_SYMMETRIC_ACTIVE: Int32 = 1;

    /** Mode option {@value}. */
    static let MODE_SYMMETRIC_PASSIVE: Int32 = 2;

    /** Mode option {@value}. */
    static let MODE_CLIENT: Int32 = 3;

    /** Mode option {@value}. */
    static let MODE_SERVER: Int32 = 4;

    /** Mode option {@value}. */
    static let MODE_BROADCAST: Int32 = 5;

    /** Mode option {@value}. */
    static let MODE_CONTROL_MESSAGE: Int32 = 6;

    /** Mode option {@value}. */
    static let MODE_PRIVATE: Int32 = 7;

    static let NTP_MINPOLL: Int32 = 4; // 16 seconds
    static let NTP_MAXPOLL: Int32 = 14; // 16284 seconds

    static let NTP_MINCLOCK: Int32 = 1;
    static let NTP_MAXCLOCK: Int32 = 10;

    static let VERSION_3: UInt32 = 3;
    static let VERSION_4: UInt32 = 4;

    /*
     * possible getType values such that other time-related protocols can have its information represented as NTP packets
     */
    static let TYPE_NTP: String = "NTP"; // RFC-1305/2030
    static let TYPE_ICMP: String = "ICMP"; // RFC-792
    static let TYPE_TIME: String = "TIME"; // RFC-868
    static let TYPE_DAYTIME: String = "DAYTIME"; // RFC-867

    // /**
    //  * @return a datagram packet with the NTP parts already filled in
    //  */
    public func getUdpSocket(): UdpSocket

    /**
     * @return leap indicator as defined in RFC-1305
     */
    public func getLeapIndicator(): UInt32

    /**
     * @return mode as defined in RFC-1305
     */
    public func getMode(): UInt32

    /**
     * @return mode as human readable string; e.g. 3=Client
     */
    public func getModeName(): String

    /**
     * @return the {@code originate} time as defined in RFC-1305
     */
    public func getOriginateTimeStamp(): TimeStamp

    /**
     * @return poll interval as defined in RFC-1305. Field range between NTP_MINPOLL and NTP_MAXPOLL.
     */
    public func getPoll(): Int32

    /**
     * @return precision as defined in RFC-1305
     */
    public func getPrecision(): Int32

    /**
     * @return the {@code receive} time as defined in RFC-1305
     */
    public func getReceiveTimeStamp(): TimeStamp

    /**
     * @return the reference id (32-bit code) as defined in RFC-1305
     */
    public func getReferenceId(): UInt32

    /**
     * @return the reference id string
     */
    public func getReferenceIdString(): String

    /**
     * @return the reference time as defined in RFC-1305
     */
    public func getReferenceTimeStamp(): TimeStamp

    /**
     * @return root delay as defined in RFC-1305
     */
    public func getRootDelay(): UInt32

    /**
     * @return root delay in milliseconds
     */
    public func getRootDelayInMillisFloat64(): Float64

    /**
     * @return root dispersion as defined in RFC-1305
     */
    public func getRootDispersion(): UInt32

    /**
     * @return root dispersion in milliseconds
     */
    public func getRootDispersionInMillis(): Int64

    /**
     * @return root dispersion in milliseconds
     */
    public func getRootDispersionInMillisDouble(): Float64

    /**
     * @return stratum as defined in RFC-1305
     */
    public func getStratum(): UInt32

    /**
     * @return the {@code transmit} timestamp as defined in RFC-1305
     */
    public func getTransmitTimeStamp(): TimeStamp

    /**
     * Return type of time packet. The values (e.g. NTP, TIME, ICMP, ...) correspond to the protocol used to obtain the timing information.
     *
     * @return packet type string identifier
     */
    public func getType(): String

    /**
     * @return version as defined in RFC-1305
     */
    public func getVersion(): UInt32

    /**
     * Set the contents of this object from the datagram packet
     *
     * @param dp the packet
     */
    public func setSocketref(dp: ?UdpSocket): Unit

    /**
     * Set leap indicator.
     *
     * @param li - leap indicator code
     */
    public func setLeapIndicator(li: Int32): Unit

    /**
     * Set mode as defined in RFC-1305
     *
     * @param mode the mode to set
     */
    public func setMode(mode: Int32): Unit

    /**
     * Set originate timestamp given NTP TimeStamp object.
     *
     * @param ts - timestamp
     */
    public func setOriginateTimeStamp(ts: TimeStamp): Unit

    /**
     * Set poll interval as defined in RFC-1305. Field range between NTP_MINPOLL and NTP_MAXPOLL.
     *
     * @param poll the interval to set
     */
    public func setPoll(poll: Int32): Unit

    /**
     * Set precision as defined in RFC-1305
     *
     * @param precision Precision
     * @since 3.4
     */
    public func setPrecision(precision: Int32): Unit

    /**
     * Set receive timestamp given NTP TimeStamp object.
     *
     * @param ts - timestamp
     */
    public func setReceiveTimeStamp(ts: TimeStamp): Unit

    /**
     * Set reference clock identifier field.
     *
     * @param refId the clock id field to set
     */
    public func setReferenceId(refId: Int64): Unit

    /**
     * Set the reference timestamp given NTP TimeStamp object.
     *
     * @param ts - timestamp
     */
    public func setReferenceTime(ts: TimeStamp): Unit

    /**
     * Set root delay as defined in RFC-1305
     *
     * @param delay the delay to set
     * @since 3.4
     */
    public func setRootDelay(delay: Int64): Unit

    /**
     *
     * @param dispersion the value to set
     * @since 3.4
     */
    public func setRootDispersion(dispersion: Int64): Unit

    /**
     * Set stratum as defined in RFC-1305
     *
     * @param stratum the stratum to set
     */
    public func setStratum(stratum: Int64): Unit

    /**
     * Set the {@code transmit} timestamp given NTP TimeStamp object.
     *
     * @param ts - timestamp
     */
    public func setTransmitTime(ts: TimeStamp): Unit

    /**
     * Set version as defined in RFC-1305
     *
     * @param version the version to set
     */
    public func setVersion(version: UInt32): Unit
}
