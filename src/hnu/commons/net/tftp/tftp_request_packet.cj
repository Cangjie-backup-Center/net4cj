package hnu.commons.net.tftp

from std import socket.UdpSocket
/**
 * TFTPRequestPacket 是从 TFTPPacket 派生的类，定义了 TFTP 请求数据包类型。
 */
public sealed class TFTPRequestPacket <: TFTPPacket {
    /**存储传输模式的字符串表示数组*/
    static let modeStrings: Array<String> = ["netascii", "octet"]

    /**存储传输模式的 ASCII 字节表示，用于创建 TFTP 请求数据包*/
    private static let modeBytes: Array<Array<Byte>> = [
        [b'n', b'e', b't', b'a', b's', b'c', b'i', b'i', 0],
        [b'o', b'c', b't', b'e', b't', 0]
    ]

    /**请求的传输模式*/
    private var mode: Int64 = 0;

    /**请求的文件名*/
    private var fileName: String = "";

    /**
     * 创建一个指定类型的请求数据包，用于通过TFTP（Trivial File Transfer Protocol）发送到指定主机和端口，
     * 可以指定请求的文件名和传输模式。
     *
     * @param destination 数据包所来自的主机或将要发送到的主机
     * @param port 数据包所来自的端口或将要发送到的端口
     * @param packettype 请求的类型，可以是 TFTPPacket.READ_REQUEST 或 TFTPPacket.WRITE_REQUEST
     * @param fileName 请求的文件名
     * @param mode 请求的传输模式。应该对应于 TFTP 类中定义的常量之一，例如 TFTP.NETASCII_MODE 或 TFTP.OCTET_MODE
     */
    init(destination: String, port: UInt16, packettype: Int64, fileName: String, mode: Int64) {
        super(packettype, destination, port);

        this.fileName = fileName
        this.mode = mode
    }

    /**
     * 根据接收到的数据报创建一个给定类型的请求数据包。假定数据报至少长度为4，否则可能会抛出 IndexOutOfBoundsException 。
     *
     * @param packettype     请求的类型（可以是 TFTPPacket.READ_REQUEST 或 TFTPPacket.WRITE_REQUEST ）
     * @param data 接收到的数据
     * @param remotesocket 远程套接字
     * @throws TFTPPacketException 如果数据报不是有效的TFTP请求数据包或类型不匹配。
     */
    init(packettype: Int64, data: Array<Byte>, datagram: SocketAddress) {
        super(packettype, datagram.hostAddress, datagram.port);

        if (this.packettype != Int64(data[1])) {
            throw TFTPPacketException("TFTP operator code does not match type.");
        }

        let buffer: StringBuilder = StringBuilder();

        var index = 2
        var length = data.size

        while (index < length && data[index] != 0) {
            buffer.append(Char(data[index]))
            index++
        }

        this.fileName = buffer.toString()

        if (index >= length) {
            throw TFTPPacketException("Bad file name and mode format.");
        }

        buffer.reset()
        index++ // need to advance beyond the end of string marker
        while (index < length && data[index] != 0) {
            buffer.append(Char(data[index]));
            index++
        }

        let modeString: String = buffer.toString().toAsciiLower()
        length = modeStrings.size

        var mode = 0;
        index = 0
        for (i in 0..length) {
            if (modeString == modeStrings[index]) {
                mode = index
                //println("my string ="+modeString+" comparestring ="+modeStrings[index])
                break;
            }
            index++
        }

        this.mode = mode

        if (index >= length) {
            throw TFTPPacketException("Unrecognized TFTP transfer mode: ${modeString}");

            // May just want to default to binary mode instead of throwing
            // exception.
            // _mode = TFTP.OCTET_MODE;
        }
    }

    /**
     * 返回请求的文件名。
     *
     * @return 请求的文件名。
     */
    public func getFilename(): String {
        return fileName
    }

    /**
     * 返回请求的传输模式。
     *
     * @return 请求的传输模式。
     */
    public func getMode(): Int64 {
        return mode;
    }

    /**
     * 创建一个UDP数据报，其中包含所有TFTP请求数据包数据的正确格式。
     *
     * @return 包含TFTP请求数据包的UDP数据报
     * @throws IndexOutOfBoundsException 设置的 mode 不为 TFTP 类中定义的常量之一，例如 TFTP.NETASCII_MODE 或 TFTP.OCTET_MODE
     */
    public override func newData(): Array<Byte> {
        let fileLength: Int64 = fileName.size;
        let modeLength: Int64 = modeBytes[mode].size;
        var data: Array<Byte> = Array<Byte>(fileLength + modeLength + 4, item: 0);

        data[0] = 0
        data[1] = UInt8(packettype)

        for (i in 0..fileLength) {
            data[2 + i] = fileName[i]
        }
        data[fileLength + 2] = 0
        for (i in 0..modeLength) {
            data[fileLength + 3 + i] = modeBytes[mode][i]
        }
        return data
    }

    // /**
    //  * This is a method only available within the package for implementing efficient datagram transport by elminating buffering. It takes a datagram as an
    //  * argument, and a byte buffer in which to store the raw datagram data. Inside the method, the data is set as the datagram's data and the datagram returned.
    //  *
    //  * @param datagram The datagram to create.
    //  * @param data     The buffer to store the packet and to use in the datagram.
    //  * @return The datagram argument.
    //  */
    // @Override
    // final DatagramPacket newDatagram(final DatagramPacket datagram, final byte[] data) {
    //     final int fileLength;
    //     final int modeLength;

    //     fileLength = fileName.length();
    //     modeLength = modeBytes[mode].length;

    //     data[0] = 0;
    //     data[1] = (byte) type;
    //     System.arraycopy(fileName.getBytes(), 0, data, 2, fileLength);
    //     data[fileLength + 2] = 0;
    //     System.arraycopy(modeBytes[mode], 0, data, fileLength + 3, modeLength);

    //     datagram.setAddress(address);
    //     datagram.setPort(port);
    //     datagram.setData(data);
    //     datagram.setLength(fileLength + modeLength + 3);

    //     return datagram;
    // }
}
