package hnu.commons.net.ntp

from std import socket.SocketAddress

public class TimeInfo {
    private let message: NtpV3Packet
    private var comments: ?ArrayList<String>
    private var delayMillis: Int64
    private var offsetMillis: Int64

    /**
     * time at which time message packet was received by local machine
     */
    private let returnTimeMillis: Int64

    /**
     * flag indicating that the TimeInfo details was processed and delay/offset were computed
     */
    private var detailsComputed: Bool = false

    /**
     * Create TimeInfo object with raw packet message and destination time received.
     *
     * @param message          NTP message packet
     * @param returnTimeMillis destination receive time
     * @throws IllegalArgumentException if message is null
     */
    public init(message: ?NtpV3Packet, returnTimeMillis: Int64) {
        this(message, returnTimeMillis, None, true);
    }

    /**
     * Create TimeInfo object with raw packet message and destination time received. Auto-computes details if computeDetails flag set otherwise this is delayed
     * until computeDetails() is called. Delayed computation is for fast initialization when sub-millisecond timing is needed.
     *
     * @param msgPacket        NTP message packet
     * @param returnTimeMillis destination receive time
     * @param doComputeDetails flag to pre-compute delay/offset values
     * @throws IllegalArgumentException if message is null
     */
    public init(message: ?NtpV3Packet, returnTimeMillis: Int64, doComputeDetails: Bool) {
        this(message, returnTimeMillis, None, doComputeDetails);
    }

    /**
     * Create TimeInfo object with raw packet message and destination time received.
     *
     * @param message          NTP message packet
     * @param returnTimeMillis destination receive time
     * @param comments         List of errors/warnings identified during processing
     * @throws IllegalArgumentException if message is null
     */
    public init(message: ?NtpV3Packet, returnTimeMillis: Int64, comments: ArrayList<String>) {
        this(message, returnTimeMillis, comments, true);
    }

    /**
     * Create TimeInfo object with raw packet message and destination time received. Auto-computes details if computeDetails flag set otherwise this is delayed
     * until computeDetails() is called. Delayed computation is for fast initialization when sub-millisecond timing is needed.
     *
     * @param message          NTP message packet
     * @param returnTimeMillis destination receive time
     * @param comments         list of comments used to store errors/warnings with message
     * @param doComputeDetails flag to pre-compute delay/offset values
     * @throws IllegalArgumentException if message is null
     */
    public init(message: ?NtpV3Packet, returnTimeMillis: Int64, comments: ?ArrayList<String>, doComputeDetails: Bool) {
        if (message.isNone()) {
            throw IllegalArgumentException("message cannot be null");
        }
        this.returnTimeMillis = returnTimeMillis
        this.message = message.getOrThrow()
        this.comments = comments
        this.delayMillis = 0
        this.offsetMillis = 0
        if (doComputeDetails) {
            computeDetails();
        }
    }

    /**
     * Add comment (error/warning) to list of comments associated with processing of NTP parameters. If comment list not create then one will be created.
     *
     * @param comment the comment
     */
    public func addComment(comment: String): Unit {
        if (comments.isNone()) {
            comments = ArrayList<String>()
        }
        comments.getOrThrow().append(comment);
    }

    /**
     * Compute and validate details of the NTP message packet. Computed fields include the offset and delay.
     */
    public func computeDetails(): Unit {
        if (detailsComputed) {
            return; // details already computed - do nothing
        }
        detailsComputed = true
        if (comments.isNone()) {
            comments = ArrayList<String>()
        }

        let origNtpTime: TimeStamp = message.getOriginateTimeStamp();
        let origTimeMillis: Int64 = origNtpTime.getTime();

        // Receive Time is time request received by server (t2)
        let rcvNtpTime: TimeStamp = message.getReceiveTimeStamp();
        let rcvTimeMillis: Int64 = rcvNtpTime.getTime();

        // Transmit time is time reply sent by server (t3)
        let xmitNtpTime: TimeStamp = message.getTransmitTimeStamp();
        let xmitTimeMillis: Int64 = xmitNtpTime.getTime();

        /*
         * Round-trip network delay and local clock offset (or time drift) is calculated according to this standard NTP equation:
         *
         * LocalClockOffset = ((ReceiveTimestamp - OriginateTimestamp) + (TransmitTimestamp - DestinationTimestamp)) / 2
         *
         * equations from RFC-1305 (NTPv3) roundtrip delay = (t4 - t1) - (t3 - t2) local clock offset = ((t2 - t1) + (t3 - t4)) / 2
         *
         * It takes into account network delays and assumes that they are symmetrical.
         *
         * Note the typo in SNTP RFCs 1769/2030 which state that the delay is (T4 - T1) - (T2 - T3) with the "T2" and "T3" switched.
         */
        if (origNtpTime.ntpValue() == 0) {
            // without originate time cannot determine when packet went out
            // might be via a broadcast NTP packet...
            if (xmitNtpTime.ntpValue() != 0) {
                offsetMillis = xmitTimeMillis - returnTimeMillis
                comments.getOrThrow().append("Error: zero orig time -- cannot compute delay");
            } else {
                comments.getOrThrow().append("Error: zero orig time -- cannot compute delay/offset");
            }
        } else if (rcvNtpTime.ntpValue() == 0 || xmitNtpTime.ntpValue() == 0) {
            comments.getOrThrow().append("Warning: zero rcvNtpTime or xmitNtpTime");
            // assert destTime >= origTime since network delay cannot be negative
            if (origTimeMillis > returnTimeMillis) {
                comments.getOrThrow().append("Error: OrigTime > DestRcvTime");
            } else {
                // without receive or xmit time cannot figure out processing time
                // so delay is simply the network travel time
                delayMillis = returnTimeMillis - origTimeMillis
            }
            // TODO: is offset still valid if rcvNtpTime=0 || xmitNtpTime=0 ???
            // Could always hash origNtpTime (sendTime) but if host doesn't set it
            // then it's an malformed ntp host anyway and we don't care?
            // If server is in broadcast mode then we never send out a query in first place...
            if (rcvNtpTime.ntpValue() != 0) {
                // xmitTime is 0 just use rcv time
                offsetMillis = rcvTimeMillis - origTimeMillis
            } else if (xmitNtpTime.ntpValue() != 0) {
                // rcvTime is 0 just use xmitTime time
                offsetMillis = xmitTimeMillis - returnTimeMillis
            }
        } else {
            var delayValueMillis = returnTimeMillis - origTimeMillis;
            // assert xmitTime >= rcvTime: difference typically < 1ms
            if (xmitTimeMillis < rcvTimeMillis) {
                // server cannot send out a packet before receiving it...
                comments.getOrThrow().append("Error: xmitTime < rcvTime"); // time-travel not allowed
            } else {
                // subtract processing time from round-trip network delay
                let deltaMillis = xmitTimeMillis - rcvTimeMillis;
                // in normal cases the processing delta is less than
                // the total roundtrip network travel time.
                if (deltaMillis <= delayValueMillis) {
                    delayValueMillis -= deltaMillis // delay = (t4 - t1) - (t3 - t2)
                } else // if delta - delayValue == 1 ms then it's a round-off error
                        // e.g. delay=3ms, processing=4ms
                        if (deltaMillis - delayValueMillis == 1) {
                    // delayValue == 0 -> local clock saw no tick change but destination clock did
                    if (delayValueMillis != 0) {
                        comments.getOrThrow().append(
                            "Info: processing time > total network time by 1 ms -> assume zero delay");
                        delayValueMillis = 0
                    }
                } else {
                    comments.getOrThrow().append("Warning: processing time > total network time");
                }
            }
            delayMillis = delayValueMillis
            if (origTimeMillis > returnTimeMillis) {
                comments.getOrThrow().append("Error: OrigTime > DestRcvTime");
            }

            offsetMillis = (rcvTimeMillis - origTimeMillis + xmitTimeMillis - returnTimeMillis) / 2
        }
    }

    /**
     * Compares this object against the specified object. The result is {@code true} if and only if the argument is not <code>null</code> and is a
     * <code>TimeStamp</code> object that contains the same values as this object.
     *
     * @param obj the object to compare with.
     * @return {@code true} if the objects are the same; {@code false} otherwise.
     * @since 3.4
     */
    public func equals(obj: ?Object): Bool {
        if (obj.isNone() || !(obj is TimeInfo)) {
            return false;
        }

        var other = obj as TimeInfo

        return returnTimeMillis == other.getOrThrow().returnTimeMillis;
    }

    /**
     * Get host address from message datagram if available
     *
     * @return host address of available otherwise null
     * @since 3.4
     */
    public func getlocalAddress(): ?SocketAddress {
        let usesocket: ?UdpSocket = message.getUdpSocket()
        if (usesocket.isNone()) {
            return None
        } else {
            return usesocket.getOrThrow().localAddress
        }
    }

    public func getremoteAddress(): ?SocketAddress {
        let usesocket: ?UdpSocket = message.getUdpSocket()
        if (usesocket.isNone()) {
            return None
        } else {
            return usesocket.getOrThrow().remoteAddress
        }
    }

    /**
     * Return list of comments (if any) during processing of NTP packet.
     *
     * @return List or null if not yet computed
     */
    public func getComments(): ?ArrayList<String> {
        return comments;
    }

    /**
     * Get round-trip network delay. If null then could not compute the delay.
     *
     * @return Long or null if delay not available.
     */
    public func getDelay(): Int64 {
        return delayMillis;
    }

    /**
     * Returns NTP message packet.
     *
     * @return NTP message packet.
     */
    public func getMessage(): NtpV3Packet {
        return message;
    }

    /**
     * Get clock offset needed to adjust local clock to match remote clock. If null then could not compute the offset.
     *
     * @return Long or null if offset not available.
     */
    public func getOffset(): Int64 {
        return offsetMillis;
    }

    /**
     * Returns time at which time message packet was received by local machine.
     *
     * @return packet return time.
     */
    public func getReturnTime(): Int64 {
        return returnTimeMillis;
    }

    /**
     * Computes a hash code for this object. The result is the exclusive OR of the return time and the message hash code.
     *
     * @return a hash code value for this object.
     * @since 3.4
     */
    public func hashCode(): Int64 {
        var prime: Int64 = 31
        var result: Int64 = returnTimeMillis
        result = prime * result + message.hashCode()
        return result;
    }
}
