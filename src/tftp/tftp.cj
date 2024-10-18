package commonsNet.tftp

import std.net.SocketTimeoutException
import std.net.SocketException
import std.net.IPSocketAddress
import std.collection.ArrayList
import commonsNet.DatagramSocketClient

/**
 * TFTP 类提供了直接与 TFTP（Trivial File Transfer Protocol）协议交互的方法。它扩展了 DatagramSocketClient 。
 *
 * 大多数用户只需关注 {@link #open()}、{@link #close()} 方法以及可能的 {@link #setDefaultTimeout(Duration)} 进行性能调优。
 * TFTP 协议和数据包格式的详细信息可在 RFC 783 中找到。
 *
 * @see TFTPPacket
 * @see TFTPPacketException
 * @see TFTPClient
 */
public open class TFTP <: DatagramSocketClient {
    /**
     * ASCII 传输模式，等同于 NETASCII_MODE 。
     */
    public static let ASCII_MODE = 0;

    /**
     * NETASCII 传输模式，等同于 ASCII_MODE 。
     */
    public static let NETASCII_MODE = 0;

    /**
     * 二进制传输模式，等同于 OCTET_MODE 。
     */
    public static let BINARY_MODE = 1;

    /**
     * 图像传输模式，等同于  OCTET_MODE 。
     */
    public static let IMAGE_MODE = 1;

    /**
     * 八位字节传输模式。
     */
    public static let OCTET_MODE = 1;

    /**
     * 默认超时时间，为5秒。
     */
    public static let DEFAULT_TIMEOUT_DURATION: Duration = Duration.second * 5

    /**
     * TFTP 的默认端口号，根据 RFC 783 定义为 69。
     */
    public static let DEFAULT_PORT: UInt16 = 69;

    /**
     * TFTP 数据包缓冲区大小。数值为 TFTPPacket.SEGMENT_SIZE + 4。
     */
    static let PACKET_SIZE = TFTPPacket.SEGMENT_SIZE + 4;

    /**
     * 返回指定 TFTP 传输模式的字符串表示形式。
     *
     * @param mode TFTP 传输模式，取值为 MODE 常量之一
     * @return TFTP 传输模式的字符串表示形式
     * @throws IndexOutOfBoundsException 如果数组索引小于 0 ，或大于等于数组长度
     */
    public static func getModeName(mode: Int64): String {
        return TFTPRequestPacket.modeStrings[mode];
    }

    /**构造一个默认的 TFTP 实例。*/
    public TFTP() {
        _timeout_ = DEFAULT_TIMEOUT_DURATION.toMilliseconds()
        //receiveBuffer = ArrayList<Byte>(PACKET_SIZE)
        //sendBuffer=Array<Byte>()
        //receiveDatagram = null;
    }

    /**
     * 通过丢弃可能存在于本地套接字缓冲区中的所有数据包来同步连接。通常用于自定义TFTP客户端或服务器的实现。
     *
     * 此方法会在套接字上设置非常短的1毫秒超时，以确保快速丢弃数据包。然后，它会持续尝试从套接字接收数据包，并将每个接收到的数据包丢弃，直到没有更多数据包可用或超时发生。完成后，会恢复原始的超时设置。
     *
     * @notice 使用此方法时需谨慎，如果在TFTP通信的上下文中不恰当地使用，可能会导致丢失预期的数据包。
     */
    public func discardPackets(): Unit {
        // let DatagramPacket datagram = new DatagramPacket(new byte[PACKET_SIZE], PACKET_SIZE);
        var receivedata: Array<Byte> = Array<Byte>(PACKET_SIZE, repeat: 0)
        let to: Duration = receiveTimeout.getOrThrow();
        receiveTimeout = Duration.millisecond * 1
        try {
            while (true) {
                checkOpen().receive(receivedata);
            }
        } catch (e: SocketTimeoutException | NoneValueException | SocketException) {
            // Do nothing. We timed out, so we hope we're caught up.
        }
        receiveTimeout = to
    }

    /**
     * 接收一个 TFTPPacket 数据包。
     *
     * @return 接收到的 TFTPPacket 数据包
     * @throws NoneValueException 未打开可用的 UdpSocket
     * @throws SocketException 本机缓存过小无法读取报文
     * @throws SocketTimeoutException 读取超时
     * @throws TFTPPacketException 接收到的TFTP数据包无效
     */
    public func receive() {
        var receivedate: Array<Byte> = Array<Byte>(PACKET_SIZE, repeat: 0)
        let (remoteAddr, count) = checkOpen().receiveFrom(receivedate)
        let ipsa = IPSocketAddress.parse(remoteAddr.toString())
        let newTFTPPacket = TFTPPacket.newTFTPPacket(
            receivedate[0..count],
            ipsa.address.toString(),
            ipsa.port
        )
        trace("<", newTFTPPacket);
        return newTFTPPacket;
    }

    /**
     * 向目标发送一个 TFTP 数据包。
     *
     * @param packet 要发送的 TFTP 数据包。
     * @throws NoneValueException 未打开可用的 UdpSocket
     * @throws SocketException 当数据包的大小超出系统限制或者系统发送失败
     */
    public func send(packet: TFTPPacket): Unit {
        trace(">", packet);
        var remote: IPSocketAddress = IPSocketAddress(packet.address, packet.port)
        checkOpen().sendTo(remote, packet.newData())
    }

    /**
     * 跟踪功能，此实现不执行任何操作。
     *
     * 可以重写此方法以跟踪数据，例如：\n
     * println(direction + " " + packet.toString());
     *
     * @param direction 方向标识，">" 表示发送,  "<" 表示接收
     * @param packet    要发送或已接收的数据包
     */
    protected func trace(direction: String, packet: TFTPPacket): Unit {
        //println(direction + " " + packet.toString());
    }
}
