package hnu.commons.net.ntp

from std import socket.SocketAddress

/**
 * 用于处理网络时间包消息（如 NTP 等），计算相关的计时信息和统计数据。
 */
public class TimeInfo {
    /**NTP 消息包。*/
    private let message: NtpV3Packet
    /**存储处理过程中的错误/警告信息的列表。*/
    private var comments: ?ArrayList<String>
    /**延迟毫秒数。*/
    private var delayMillis: Int64
    /**偏移毫秒数。*/
    private var offsetMillis: Int64

    /**
     * 本地机器接收到时间消息包的时间。
     */
    private let returnTimeMillis: Int64

    /**
     * 标志位，表示 TimeInfo 的详细信息是否已处理并计算出延迟/偏移值
     */
    private var detailsComputed: Bool = false

    /**
     * 使用原始数据包消息和接收到的目标时间创建一个 TimeInfo 对象。
     *
     * @param message          NTP消息包
     * @param returnTimeMillis 目标接收时间
     * @throws IllegalArgumentException 传入的原始数据包消息为 None
     */
    public init(message: ?NtpV3Packet, returnTimeMillis: Int64) {
        this(message, returnTimeMillis, None, true);
    }

    /**
     * 使用原始数据包消息和接收到的目标时间创建一个 TimeInfo 对象，并对 TimeInfo 的 computeDetails 标志为进行设置，
     * 如果为 true ,则自动计算延迟/偏移值，否则需要调用computeDetails()时进行计算。
     *
     * @param msgPacket        NTP消息包
     * @param returnTimeMillis 目标接收时间
     * @param doComputeDetails 标志位，用于预先计算延迟/偏移值
     * @throws IllegalArgumentException 传入的原始数据包消息为 None
     */
    public init(message: ?NtpV3Packet, returnTimeMillis: Int64, doComputeDetails: Bool) {
        this(message, returnTimeMillis, None, doComputeDetails);
    }

    /**
     * 使用原始数据包消息和接收到的目标时间创建一个 TimeInfo 对象。
     *
     * @param message          NTP消息包
     * @param returnTimeMillis 目标接收时间
     * @param comments         处理过程中识别的错误/警告信息列表
     * @throws IllegalArgumentException 传入的原始数据包消息为 None
     */
    public init(message: ?NtpV3Packet, returnTimeMillis: Int64, comments: ArrayList<String>) {
        this(message, returnTimeMillis, comments, true);
    }

    /**
     * 使用原始数据包消息和接收到的目标时间创建一个 TimeInfo 对象，并对 TimeInfo 的 computeDetails 标志为进行设置，
     * 如果为 true ,则自动计算延迟/偏移值，否则需要调用computeDetails()时进行计算。
     *
     * @param message          NTP消息包
     * @param returnTimeMillis 目标接收时间(毫秒)
     * @param comments         处理过程中识别的错误/警告信息列表
     * @param doComputeDetails 标志位，用于预先计算延迟/偏移值
     * @throws IllegalArgumentException 传入的原始数据包消息为 None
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
     * 添加错误/警告信息到 TimeInfo 中的相关存储列表中。如果列表不存在，则创建一个。
     *
     * @param comment 要添加的信息
     */
    public func addComment(comment: String): Unit {
        if (comments.isNone()) {
            comments = ArrayList<String>()
        }
        comments.getOrThrow().append(comment);
    }

    /**
     * 计算并验证 NTP 消息包的细节。计算出偏移和延迟的时间。
     */
    public func computeDetails(): Unit {
        if (detailsComputed) {
            return; //已经计算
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
     * 将此对象与指定的对象进行比较。当比较对象为一个包含与此对象相同值的 TimeStamp 对象时返回 true ，否则返回 false 。
     * @param obj 要与之比较的对象
     * @return 如果对象相同则为 true ；否则为 false
     */
    public func equals(obj: ?Object): Bool {
        if (obj.isNone() || !(obj is TimeInfo)) {
            return false;
        }

        var other = obj as TimeInfo

        return returnTimeMillis == other.getOrThrow().returnTimeMillis;
    }

    /**
     * 从消息数据报中获取本地主机地址（如果有）
     *
     * @return 如果可用，则返回本地主机地址，否则为 None
     */
    public func getlocalAddress(): ?SocketAddress {
        let usesocket: ?UdpSocket = message.getUdpSocket()
        if (usesocket.isNone()) {
            return None
        } else {
            return usesocket.getOrThrow().localAddress
        }
    }

    /**
     * 从消息数据报中获取远程主机地址（如果有）
     *
     * @return 如果可用，则返回远程主机地址，否则为 None
     */
    public func getremoteAddress(): ?SocketAddress {
        let usesocket: ?UdpSocket = message.getUdpSocket()
        if (usesocket.isNone()) {
            return None
        } else {
            return usesocket.getOrThrow().remoteAddress
        }
    }

    /**
     * 获取存储处理过程中的错误/警告信息的列表。
     *
     * @return 相关列表或者 None
     */
    public func getComments(): ?ArrayList<String> {
        return comments;
    }

    /**
     * 获取往返网络延迟。
     *
     * @return 延迟毫秒数
     */
    public func getDelay(): Int64 {
        return delayMillis;
    }

    /**
     * 获取 NTP 消息包。
     *
     * @return NTP 消息包
     */
    public func getMessage(): NtpV3Packet {
        return message;
    }

    /**
     * 获取调整本地时钟以匹配远程时钟所需的时钟偏移量。
     *
     * @return 偏移毫秒数
     */
    public func getOffset(): Int64 {
        return offsetMillis;
    }

    /**
     * 返回本地机器接收到时间消息包的时间。
     *
     * @return 数据包返回时间
     */
    public func getReturnTime(): Int64 {
        return returnTimeMillis;
    }

    /**
     * 为此对象计算哈希码。结果是返回时间和消息哈希码的异或结果。
     *
     * @return 此对象的哈希码值。
     */
    public func hashCode(): Int32 {
        var prime: Int32 = 31
        var result: Int32 = NtpUtils.UInt32toInt32(UInt32(returnTimeMillis & 0xffffffff))
        result = prime.wrappingMul(result).wrappingAdd(Int32(message.hashCode()))
        return result;
    }
}
