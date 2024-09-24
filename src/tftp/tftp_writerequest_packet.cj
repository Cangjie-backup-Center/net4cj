package commonsNet.tftp

import std.net.IPSocketAddress

/**
 * TFTPWriteRequestPacket 是从 TFTPPacket 派生的类，定义了 TFTP 写请求数据包类型。
 */
public class TFTPWriteRequestPacket <: TFTPRequestPacket {

    /**
     * 根据接收到的数据报创建一个写请求数据包，假定数据报已经被标识为写请求。假定数据报至少长度为4，否则可能会抛出 IndexOutOfBoundsException 。
     *
     * @param datagram 包含接收到的请求的数据报。
     * @throws TFTPPacketException 如果数据报不是有效的TFTP请求数据包。
     */
    init(data: Array<Byte>, datagram: IPSocketAddress) {
        super(TFTPPacket.WRITE_REQUEST, data, datagram)
    }

    /**
     * 创建一个写请求数据包，将其发送到指定端口的主机，并带有文件名和传输模式请求。
     *
     * @param destination 要发送数据包的主机。
     * @param port        要发送数据包的端口。
     * @param fileName    请求的文件名。
     * @param mode        请求的传输模式。这应该是TFTP类的MODE常量之一（例如，TFTP.NETASCII_MODE）。
     */
    init(destination: String, port: UInt16, fileName: String, mode: Int64) {
        super(destination, port, TFTPPacket.WRITE_REQUEST, fileName, mode);
    }

    /**
     * 用于调试，返回对象的字符串表示，包括类型、请求文件名、 TFTP 传输模式。
     * @return 返回表示对象的字符串
     */
    public override func toString(): String {
        return super.toString() + " WRQ " + getFilename() + " " + TFTP.getModeName(getMode());
    }
}
