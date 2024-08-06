package hnu.commons.net.tftp

from std import math.min

/**
 * TFTPAckPacket 是从 TFTPPacket 派生的类，定义了 TFTP 数据数据包类型。
 */
public class TFTPDataPacket <: TFTPPacket {
    /**TFTP 数据数据包的最大长度，为512字节。*/
    public static let MAX_DATA_LENGTH: Int64 = 512

    /**TFTP 数据数据包的最小长度，为0字节。*/
    public static let MIN_DATA_LENGTH: Int64 = 0

    /**数据包的块编号。*/
    var blockNumber: Int32 = 0

    /**数据的长度。*/
    public var length: Int64 = 0

    /**数据在数组中的偏移量。*/
    public var offset: Int64 = 0

    /**存储数据的数组。*/
    private var data: Array<Byte> = Array<Byte>()

    /**
     * 根据接收到的数据创建一个 TFTPDataPacket 对象。
     *
     * @param data 接收到的数据
     * @para address 数据报文来源的远程地址
     * @throws TFTPPacketException 如果数据报文不是有效的 TFTP 数据数据包
     */
    init(data: Array<Byte>, address: SocketAddress) {
        super(TFTPPacket.DATA, address.hostAddress, address.port);

        this.data = data
        this.offset = 4

        if (getPacketType() != Int64(this.data[1])) {
            throw TFTPPacketException("TFTP operator code does not match type.");
        }

        this.blockNumber = Int32((this.data[2] & 0xff)) << 8 | Int32(this.data[3]) & 0xff

        this.length = data.size - 4

        if (this.length > MAX_DATA_LENGTH) {
            this.length = MAX_DATA_LENGTH
        }
    }

    /**
     * 创建一个 TFTPDataPacket 对象，用于向指定端口的主机发送指定数据。
     *
     * @param destination 要发送数据包的目标主机
     * @param port 发送数据包的目标端口
     * @param blockNumber 数据包的块编号
     * @param data 要发送的数据所在的数组
     */
    init(destination: String, port: UInt16, blockNumber: Int32, data: Array<Byte>) {
        this(destination, port, blockNumber, data, 0, data.size);
    }

    /**
     * 创建一个要发送到指定端口和块号的 TFTPDataPacket 对象。实际要发送的数据是通过数组、偏移量和长度传递的。如果长度大于MAX_DATA_LENGTH，则截断。
     *
     * @param destination 要发送数据包的目标主机
     * @param port        发送数据包的目标端口
     * @param blockNumber 数据包的块编号
     * @param data        要发送的数据所在的数组
     * @param offset      数据在数组中的偏移量
     * @param length      数据的长度
     */
    public init(destination: String, port: UInt16, blockNumber: Int32, data: Array<Byte>, offset: Int64, length: Int64) {
        super(TFTPPacket.DATA, destination, port);

        this.blockNumber = blockNumber
        this.data = data
        this.offset = offset
        this.length = min(length, MAX_DATA_LENGTH)
    }

    /**
     * 获取数据数据包的块编号。
     * @return 块编号
     */
    public func getBlockNumber(): Int32 {
        return blockNumber;
    }

    /**
     * 返回存储数据的数组。
     *
     * @return 返回存储数据的数组
     */
    public func getData(): Array<Byte> {
        return data;
    }

    /**
     * 获取在数组中数据的长度。
     *
     * @return 数组中数据的长度
     */
    public func getDataLength(): Int64 {
        return length;
    }

    /**
     * 获取数据在数组中的偏移量。
     *
     * @return 数据在数组中的偏移量
     */
    public func getDataOffset(): Int64 {
        return offset;
    }

    /**
     * 创建一个包含 TFTP 数据数据包所有数据的 UDP 数据报文，按照正确的格式组织。
     *
     * @return 包含 TFTP 数据数据包的 UDP 数据报文
     */
    public override func newData(): Array<Byte> {
        var data: Array<Byte> = Array<Byte>(length + 4, item: 0)

        data[0] = 0
        data[1] = UInt8(packettype)
        data[2] = UInt8((blockNumber & 0xffff) >> 8)
        data[3] = UInt8(blockNumber & 0xff)

        this.data.copyTo(data, offset, 4, length)
        return data
    }

    // /**
    //  * This is a method only available within the package for implementing efficient datagram transport by eliminating buffering. It takes a datagram as an
    //  * argument, and a byte buffer in which to store the raw datagram data. Inside the method, the data is set as the datagram's data and the datagram returned.
    //  *
    //  * @param datagram The datagram to create.
    //  * @param data     The buffer to store the packet and to use in the datagram.
    //  * @return The datagram argument.
    //  */
    // @Override
    // DatagramPacket newDatagram(final DatagramPacket datagram, final byte[] data) {
    //     data[0] = 0;
    //     data[1] = (byte) type;
    //     data[2] = (byte) ((blockNumber & 0xffff) >> 8);
    //     data[3] = (byte) (blockNumber & 0xff);

    //     // Doublecheck we're not the same
    //     if (data != this.data) {
    //         System.arraycopy(this.data, offset, data, 4, length);
    //     }

    //     datagram.setAddress(address);
    //     datagram.setPort(port);
    //     datagram.setData(data);
    //     datagram.setLength(length + 4);

    //     return datagram;
    // }

    /**
     * 设置数据数据包的块编号
     *
     * @param 要设置的块编号
     */
    public func setBlockNumber(blockNumber: Int32): Unit {
        this.blockNumber = blockNumber
    }

    /**
     * 设置数据数据包中的数据。
     *
     * @param data   数组中包含的数据
     * @param offset 数据在数组中的偏移量
     * @param length 数据的长度
     */
    public func setData(data: Array<Byte>, offset: Int64, length: Int64): Unit {
        this.data = data
        this.offset = offset
        this.length = min(length, MAX_DATA_LENGTH)
    }

    /**
     * 用于调试，返回对象的字符串表示，包括类型、块编号、数据长度。
     * @return 返回表示对象的字符串
     */
    public override func toString(): String {
        return "${super.toString()} DATA ${blockNumber} ${length}";
    }
}
