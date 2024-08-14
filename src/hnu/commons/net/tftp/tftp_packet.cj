package hnu.commons.net.tftp

/**
 * TFTPPacket 是一个抽象类，封装了五种类型的 TFTP 数据包共有的功能。它还提供了一个静态工厂方法，用于根据数据报创建正确的 TFTP 数据包实例。
 * 这样可以避免程序员自己去解析数据报中包含的 TFTP 数据包类型，并手动创建它。
 * TFTP协议的详细信息和 TFTP 数据包的格式可以在 RFC 783 中找到。
 *
 * @see TFTPPacketException
 * @see TFTP
 */
public abstract class TFTPPacket {
    /**
     * 数据包的最小大小，为4个字节。足够存储操作码和块号或其他必需的数据，具体数据包大小取决于数据包类型。
     */
    static let MIN_PACKET_SIZE = 4;

    /**
     * TFTP 规范标识符，等于1。 {@link #getType getType()} 返回的标识符，表示读请求数据包。
     */
    public static let READ_REQUEST = 1;

    /**
     * TFTP 规范标识符，等于2。 {@link #getType getType()} 返回的标识符，表示写请求数据包。
     */
    public static let WRITE_REQUEST = 2;

    /**
     * TFTP 规范标识符，等于3。 {@link #getType getType()} 返回的标识符，表示数据数据包。
     */
    public static let DATA = 3;

    /**
     * TFTP 规范标识符，等于4。 {@link #getType getType()} 返回的标识符，表示确认数据包。
     */
    public static let ACKNOWLEDGEMENT = 4;

    /**
     * TFTP 规范标识符，等于5。 {@link #getType getType()} 返回的标识符，表示错误数据包。
     */
    public static let ERROR = 5;

    /**
     * TFTP 数据包的最大段大小，为 512 字节。
     */
    public static let SEGMENT_SIZE = 512;

    /** 数据包的类型。 */
    var packettype: Int64 = 0;

    /** 数据包的目标或来源使用的端口。 */
    var port: UInt16 = 0;

    /** 数据包的目标或来源主机地址。 */
    var address: String = "";

    /**
     * 当接收到一个预期为 TFTP 数据包的数据报时，使用此工厂方法创建正确的 TFTPPacket 对象，封装在该数据报中的数据。
     *
     * @param datagram TFTP 数据包内的数据
     * @param address 数据对应的地址
     * @param port 数据对应的端口号
     * @return 对应于数据的 TFTPPacket 对象
     * @throws TFTPPacketException 如果数据报不包含有效的 TFTP 数据包
     */
    public static func newTFTPPacket(datagram: Array<Byte>, address: String, port: UInt16): TFTPPacket {
        var packet: TFTPPacket

        if (datagram.size < MIN_PACKET_SIZE) {
            throw TFTPPacketException("Bad packet. Datagram data length is too short.");
        }

        let usesocketAddress = SocketAddress(address, port)

        var temppackettype: Int64 = Int64(datagram[1])

        if (temppackettype == READ_REQUEST) {
            packet = TFTPReadRequestPacket(datagram, usesocketAddress)
        } else if (temppackettype == WRITE_REQUEST) {
            packet = TFTPWriteRequestPacket(datagram, usesocketAddress)
        } else if (temppackettype == DATA) {
            packet = TFTPDataPacket(datagram, usesocketAddress)
        } else if (temppackettype == ACKNOWLEDGEMENT) {
            packet = TFTPAckPacket(datagram, usesocketAddress)
        } else if (temppackettype == ERROR) {
            packet = TFTPErrorPacket(datagram, usesocketAddress)
        } else {
            throw TFTPPacketException("Bad packet. Invalid TFTP operator code.")
        }

        return packet;
    }

    /**
     * 构造一个 TFTPPacket 对象。
     *
     * @param type    数据包的类型
     * @param address 数据包的来源或将要发送的目标主机地址
     * @param port    数据包的来源或将要发送的目标端口
     **/
    init(packettype: Int64, address: String, port: UInt16) {
        this.packettype = packettype
        this.address = address
        this.port = port
    }

    /**
     * 获取数据包的来源或将要发送的目标主机地址。
     *
     * @return 地址对应的字符串
     */
    public func getAddress(): String {
        return address;
    }

    /**
     * 获取数据包的来源或将要发送的目标端口。
     *
     * @return 端口号
     */
    public func getPort(): UInt16 {
        return port;
    }

    /**
     * 返回数据包的类型。
     *
     * @return 数据包的类型。
     */
    public func getPacketType(): Int64 {
        return packettype;
    }

    /**
     * 创建一个正确格式的 TFTP 数据包数据。
     *
     * @return 正确格式的 TFTP 数据包数据
     */
    public func newData(): Array<Byte>

    //这个函数未翻译
    // /**
    //  * This is an abstract method only available within the package for implementing efficient datagram transport by eliminating buffering. It takes a datagram
    //  * as an argument, and a byte buffer in which to store the raw datagram data. Inside the method, the data should be set as the datagram's data and the
    //  * datagram returned.
    //  *
    //  * @param datagram The datagram to create.
    //  * @param data     The buffer to store the packet and to use in the datagram.
    //  * @return The datagram argument.
    //  */
    // func newDatagram( datagram : DatagramPacket, data : Array<Byte>): DatagramPacket

    /**
     * 设置数据包要发送到的主机地址。
     *
     * @param address 要设置的地址。
     */
    public func setAddress(address: String): Unit {
        this.address = address
    }

    /**
     * 设置数据包要发送的端口。
     *
     * @param port 要设置的端口。
     */
    public func setPort(port: UInt16): Unit {
        this.port = port
    }

    /**
     * 用于调试，返回对象的字符串表示，包括地址、端口、类型。
     * @return 返回表示对象的字符串
     */
    public open func toString(): String {
        return "${address} ${port} ${packettype}"
    }
}
