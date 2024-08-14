package hnu.commons.net.tftp

from std import socket.SocketAddress

/**
 * TFTPAckPacket 是从 TFTPPacket 派生的类，定义了 TFTP 确认数据包类型。
 */
public class TFTPAckPacket <: TFTPPacket {
    /**ACK 包中的块编号*/
    var blockNumber: Int32 = 0;

    /**
     * 根据接收到的数据报文创建一个 TFTPAckPacket 对象。
     *
     * @param data 接收到的确认信息的数据报文
     * @para address 数据报文来源的远程地址
     * @throws TFTPPacketException 如果数据报文不是有效的TFTP确认数据包
     */
    public init(data: Array<Byte>, address: SocketAddress) {
        //原函数声明： TFTPAckPacket(final DatagramPacket datagram) throws TFTPPacketException 
        //用获取到的数组和远程地址(remoteAddress)来代替
        super(TFTPPacket.ACKNOWLEDGEMENT, address.hostAddress, address.port);

        if (getPacketType() != Int64(data[1])) {
            throw TFTPPacketException("TFTP operator code does not match type.");
        }

        this.blockNumber = Int32((data[2] & 0xff)) << 8 | Int32(data[3]) & 0xff
    }

    /**
     * 创建一个 TFTPAckPacket 对象，用于向指定端口的主机发送确认接收到的数据块。
     *
     * @param destination 要发送数据包的目标主机
     * @param port 发送数据包的目标端口
     * @param blockNumber 被确认的数据块编号
     */
    public init(destination: String, port: UInt16, blockNumber: Int32) {
        super(TFTPPacket.ACKNOWLEDGEMENT, destination, port)

        this.blockNumber = blockNumber
    }

    /**
     * 获取 ACK 包中的块编号。
     * @return ACK 包中的块编号
     */
    public func getBlockNumber(): Int32 {
        return blockNumber;
    }

    /**
     * 创建一个包含 TFTP 确认数据包所有数据的 UDP 数据报文，按照正确的格式组织。
     *
     * @return 包含 TFTP 确认数据包的 UDP 数据报文
     */
    public override func newData(): Array<Byte> {
        //原函数声明： public DatagramPacket newDatagram() {
        var data: Array<Byte> = Array<Byte>(4, item: 0);
        data[0] = 0
        data[1] = UInt8(packettype)
        data[2] = UInt8((blockNumber & 0xffff) >> 8)
        data[3] = UInt8(blockNumber & 0xff)

        return data;
    }

    /**
     * 设置 ACK 包中所确认的数据块编号
     *
     * @param blockNumber 设置的块编号
     */
    public func setBlockNumber(blockNumber: Int32): Unit {
        this.blockNumber = blockNumber
    }

    /**
     * 用于调试，返回对象的字符串表示，包括类型和块编号。
     * @return 返回表示对象的字符串
     */
    public override func toString(): String {
        return "${super.toString()} ACK ${blockNumber}"
    }
}
