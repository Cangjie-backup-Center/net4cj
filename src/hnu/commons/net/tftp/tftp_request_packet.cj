package hnu.commons.net.tftp

from std import socket.UdpSocket
/**
 * An abstract class derived from TFTPPacket definiing a TFTP Request packet type. It is subclassed by the
 * {@link org.apache.commons.net.tftp.TFTPReadRequestPacket} and {@link org.apache.commons.net.tftp.TFTPWriteRequestPacket} classes.
 * <p>
 * Details regarding the TFTP protocol and the format of TFTP packets can be found in RFC 783. But the point of these classes is to keep you from having to
 * worry about the internals. Additionally, only very few people should have to care about any of the TFTPPacket classes or derived classes. Almost all users
 * should only be concerned with the {@link org.apache.commons.net.tftp.TFTPClient} class {@link org.apache.commons.net.tftp.TFTPClient#receiveFile
 * receiveFile()} and {@link org.apache.commons.net.tftp.TFTPClient#sendFile sendFile()} methods.
 *
 *
 * @see TFTPPacket
 * @see TFTPReadRequestPacket
 * @see TFTPWriteRequestPacket
 * @see TFTPPacketException
 * @see TFTP
 */
public sealed class TFTPRequestPacket <: TFTPPacket {
    /**存储传输模式的字符串表示数组*/
    static let modeStrings: Array<String> = ["netascii", "octet"]

    /**存储传输模式的 ASCII 字节表示，用于创建 TFTP 请求数据包*/
    private static let modeBytes: Array<Array<Byte>> = [[b'n', b'e', b't', b'a', b's', b'c', b'i', b'i', 0],
    [b'o', b'c', b't', b'e', b't', 0]]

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
     * @param type 请求的类型，可以是TFTPPacket.READ_REQUEST或TFTPPacket.WRITE_REQUEST。
     * @param fileName 请求的文件名。
     * @param mode 请求的传输模式。应该对应于TFTP类中定义的常量之一，例如TFTP.NETASCII_MODE或TFTP.OCTET_MODE。
     */
    init(destination: String, port: UInt16, packettype: Int64, fileName: String, mode: Int64) {
        super(packettype, destination, port);

        this.fileName = fileName
        this.mode = mode
    }

    /**
     * Creates a request packet of a given type based on a received datagram. Assumes the datagram is at least length 4, else an ArrayIndexOutOfBoundsException
     * may be thrown.
     *
     * @param type     The type of the request (either TFTPPacket.READ_REQUEST or TFTPPacket.WRITE_REQUEST).
     * @param datagram The datagram containing the received request.
     * @throws TFTPPacketException If the datagram isn't a valid TFTP request packet of the appropriate type.
     */
    //原函数中所使用的用于赋值的数据包为远程给的
    init(packettype: Int64, data: Array<Byte>, datagram: SocketAddress) {
        super(packettype, datagram.hostAddress, datagram.port);

        if (this.packettype != Int64(data[1])) {
            throw TFTPPacketException("TFTP operator code does not match type.");
        }

        let buffer: StringBuilder = StringBuilder();

        var index = 2
        var length = data.size

        while (index < length && data[index] != 0) {
            buffer.append(data[index])
            index++
        }

        this.fileName = buffer.toString()

        if (index >= length) {
            throw TFTPPacketException("Bad file name and mode format.");
        }

        buffer.reset()
        index++ // need to advance beyond the end of string marker
        while (index < length && data[index] != 0) {
            buffer.append(data[index]);
            index++
        }

        let modeString: String = buffer.toString().toAsciiLower()
        length = modeStrings.size

        var mode = 0;
        index = 0
        for (i in 0..length) {
            if (modeString == modeStrings[index]) {
                mode = index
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
     * Returns the requested file name.
     *
     * @return The requested file name.
     */
    public func getFilename(): String {
        return fileName
    }

    /**
     * Returns the transfer mode of the request.
     *
     * @return The transfer mode of the request.
     */
    public func getMode(): Int64 {
        return mode;
    }

    /**
     * Creates a UDP datagram containing all the TFTP request packet data in the proper format. This is a method exposed to the programmer in case he wants to
     * implement his own TFTP client instead of using the {@link org.apache.commons.net.tftp.TFTPClient} class. Under normal circumstances, you should not have
     * a need to call this method.
     *
     * @return A UDP datagram containing the TFTP request packet.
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
