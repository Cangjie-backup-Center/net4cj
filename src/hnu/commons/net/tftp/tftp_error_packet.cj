package hnu.commons.net.tftp

/**
 * TFTPErrorPacket 是从 TFTPPacket 派生的类，定义了 TFTP 错误包类型。
 */
public class TFTPErrorPacket <: TFTPPacket {
    /**根据 RFC 783，表示未定义的错误代码，值为0。 */
    public static let UNDEFINED = 0;

    /**根据 RFC 783，表示文件未找到的错误代码，值为1。*/
    public static let FILE_NOT_FOUND = 1;

    /**根据 RFC 783，表示访问违规的错误代码，值为2。*/
    public static let ACCESS_VIOLATION = 2;

    /**根据 RFC 783，表示磁盘已满的错误代码，值为3。*/
    public static let OUT_OF_SPACE = 3;

    /**根据 RFC 783，表示非法的TFTP操作的错误代码，值为4。*/
    public static let ILLEGAL_OPERATION = 4;

    /**根据 RFC 783，表示未知的传输标识的错误代码，值为5。*/
    public static let UNKNOWN_TID = 5;

    /**根据 RFC 783，表示文件已存在的错误代码，值为6。*/
    public static let FILE_EXISTS = 6;

    /**根据 RFC 783，表示无此用户的错误代码，值为7。*/
    public static let NO_SUCH_USER = 7;

    /** 此数据包的错误代码。 */
    private var error: Int64 = 0;

    /** 此数据包的错误消息。 */
    private var message: String = "";

    /**
     * 根据接收到的数据报创建一个错误数据包。假定数据报至少长度为4，否则可能会抛出 IndexOutOfBoundsException 。
     *
     * @param datagram 包含接收到的错误的数据报。
     * @throws TFTPPacketException 如果数据报不是有效的TFTP错误数据包。
     */
    init(data: Array<Byte>, address: SocketAddress) {
        super(TFTPPacket.ERROR, address.hostAddress, address.port);

        let length: Int64 = data.size;

        if (getPacketType() != Int64(data[1])) {
            throw TFTPPacketException("TFTP operator code does not match type.");
        }

        error = Int64(data[2] & 0xff) << 8 | Int64(data[3]) & 0xff

        if (length < 5) {
            throw TFTPPacketException("Bad error packet. No message.");
        }

        var index = 4;
        var buffer: StringBuilder = StringBuilder();

        while (index < length && data[index] != 0) {
            buffer.append(Char(data[index]));
            index++
        }

        message = buffer.toString()
    }

    /**
     * 创建一个要发送到指定端口的主机的错误数据包，带有错误代码和错误消息。
     *
     * @param destination 要发送数据包的主机
     * @param port        要发送数据包的端口
     * @param error       数据包的错误代码
     * @param message     数据包的错误消息
     */
    public init(destination: String, port: UInt16, error: Int64, message: String) {
        super(TFTPPacket.ERROR, destination, port);

        this.error = error
        this.message = message
    }

   /**
     * 返回数据包的错误代码。
     *
     * @return 数据包的错误代码。
     */
    public func getError(): Int64 {
        return error;
    }

     /**
     * 返回数据包的错误消息。
     *
     * @return 数据包的错误消息。
     */
    public func getMessage(): String {
        return message;
    }

    /**
     * 创建一个包含所有 TFTP 错误数据包数据的 UDP 数据报，以正确的格式显示。
     *
     * @return 包含 TFTP 错误数据包的 UDP 数据报
     */
    public override func newData(): Array<Byte> {
        var length = message.size;
        var data: Array<Byte> = Array<Byte>(length + 5, item: 0)

        data[0] = 0
        data[1] = UInt8(packettype)
        data[2] = UInt8((error & 0xffff) >> 8)
        data[3] = UInt8(error & 0xff)

        for (i in 0..length) {
            data[4 + i] = message[i]
        }

        data[length + 4] = 0

        return data;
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
    //     final int length;

    //     length = message.length();

    //     data[0] = 0;
    //     data[1] = (byte) type;
    //     data[2] = (byte) ((error & 0xffff) >> 8);
    //     data[3] = (byte) (error & 0xff);

    //     System.arraycopy(message.getBytes(), 0, data, 4, length);

    //     data[length + 4] = 0;

    //     datagram.setAddress(address);
    //     datagram.setPort(port);
    //     datagram.setData(data);
    //     datagram.setLength(length + 4);

    //     return datagram;
    // }

    /**
     * 用于调试，返回对象的字符串表示，包括类型、错误编号、错误信息。
     * @return 返回表示对象的字符串
     */
    public override func toString(): String {
        return "${super.toString()} ERR ${error} ${message}";
    }
}
