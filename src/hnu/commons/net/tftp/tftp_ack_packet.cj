package hnu.commons.net.tftp

from std import socket.SocketAddress
/**
 * A final class derived from TFTPPacket defining the TFTP Acknowledgement packet type.
 * <p>
 * Details regarding the TFTP protocol and the format of TFTP packets can be found in RFC 783. But the point of these classes is to keep you from having to
 * worry about the internals. Additionally, only very few people should have to care about any of the TFTPPacket classes or derived classes. Almost all users
 * should only be concerned with the {@link org.apache.commons.net.tftp.TFTPClient} class {@link org.apache.commons.net.tftp.TFTPClient#receiveFile
 * receiveFile()} and {@link org.apache.commons.net.tftp.TFTPClient#sendFile sendFile()} methods.
 *
 *
 * @see TFTPPacket
 * @see TFTPPacketException
 * @see TFTP
 */
public class TFTPAckPacket <: TFTPPacket {
    /**ACK 包中的块编号*/
    var blockNumber: Int64 = 0;

    /**
     * 根据接收到的数据报文创建一个 TFTPAckPacket 对象。
     *
     * @param data 接收到的确认信息的数据报文
     * @para address 数据报文来源的远程地址
     * @throws TFTPPacketException 如果数据报文不是有效的TFTP确认数据包
     */
    //原函数声明： TFTPAckPacket(final DatagramPacket datagram) throws TFTPPacketException 
    //用获取到的数组和远程地址(remoteAddress)来代替
    public init(data: Array<Byte>, address: SocketAddress) {
        super(TFTPPacket.ACKNOWLEDGEMENT, address.hostAddress, address.port);

        if (getPacketType() != Int64(data[1])) {
            throw TFTPPacketException("TFTP operator code does not match type.");
        }

        this.blockNumber = Int64((data[2] & 0xff)) << 8 | Int64(data[3]) & 0xff
    }

    /**
     * 创建一个 TFTPAckPacket 对象，用于向指定端口的主机发送确认接收到的数据块。
     *
     * @param destination 要发送数据包的目标主机
     * @param port 发送数据包的目标端口
     * @param blockNumber 被确认的数据块编号
     */
    public init(destination: String, port: UInt16, blockNumber: Int64) {
        super(TFTPPacket.ACKNOWLEDGEMENT, destination, port)

        this.blockNumber = blockNumber
    }
    /**
     * 获取 ACK 包中的块编号。
     * @return ACK 包中的块编号
     */
    public func getBlockNumber(): Int64 {
        return blockNumber;
    }

    /**
     * 创建一个包含 TFTP 确认数据包所有数据的 UDP 数据报文，按照正确的格式组织。
     *
     * @return 包含 TFTP 确认数据包的 UDP 数据报文
     */
    //原函数声明： public DatagramPacket newDatagram() { 
    public override func newData(): Array<Byte> {
        var data: Array<Byte> = Array<Byte>(4,item:0);
        data[0] = 0
        data[1] = UInt8(packettype)
        data[2] = UInt8((blockNumber & 0xffff) >> 8)
        data[3] = UInt8(blockNumber & 0xff)

        return data;
    }

    //舍弃，对于远程连接地址的设置直接在 客户端中 udpSocket.sendto()中设置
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

    //     datagram.setAddress(address);
    //     datagram.setPort(port);
    //     datagram.setData(data);
    //     datagram.setLength(4);

    //     return datagram;
    // }

    /**
     * 设置 ACK 包中所确认的数据块编号
     *
     * @param blockNumber 设置的块编号
     */
    public func setBlockNumber(blockNumber: Int64): Unit {
        this.blockNumber = blockNumber
    }

    /**
     * 用于调试目的，返回对象的字符串表示，包括类型和块编号。
     * @return 返回表示对象的字符串
     */
    public override func toString(): String {
        return "${super.toString()} ACK ${blockNumber}"
    }
}
