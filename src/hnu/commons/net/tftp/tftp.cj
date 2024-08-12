package hnu.commons.net.tftp

from std import time.Duration
from std import socket.SocketTimeoutException
from std import socket.SocketException
from std import collection.ArrayList
import hnu.commons.net.DatagramSocketClient
/**
 * The TFTP class exposes a set of methods to allow you to deal with the TFTP protocol directly, in case you want to write your own TFTP client or server.
 * However, almost every user should only be concerend with the {@link org.apache.commons.net.DatagramSocketClient#open open() }, and
 * {@link org.apache.commons.net.DatagramSocketClient#close close() }, methods. Additionally,the a
 * {@link org.apache.commons.net.DatagramSocketClient#setDefaultTimeout setDefaultTimeout() } method may be of importance for performance tuning.
 * <p>
 * Details regarding the TFTP protocol and the format of TFTP packets can be found in RFC 783. But the point of these classes is to keep you from having to
 * worry about the internals.
 *
 *
 * @see org.apache.commons.net.DatagramSocketClient
 * @see TFTPPacket
 * @see TFTPPacketException
 * @see TFTPClient
 */

/**
 * TFTP 类提供了直接与 TFTP（Trivial File Transfer Protocol）协议交互的方法。它扩展了 {@link hnu.apache.commons.net.DatagramSocketClient DatagramSocketClient}，
 * 并包括用于高效处理数据包的缓冲操作。\n
 * 大多数用户只需关注 {@link #open()}、{@link #close()} 方法以及可能的 {@link #setDefaultTimeout(Duration)} 进行性能调优。
 * TFTP 协议和数据包格式的详细信息可在 RFC 783 中找到。
 *
 * @see hnu.apache.commons.net.DatagramSocketClient
 * @see TFTPPacket
 * @see TFTPPacketException
 * @see TFTPClient
 */
sealed class TFTP <: DatagramSocketClient {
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

    // /**
    //  * The default number of milliseconds to wait to receive a datagram before timing out. The default is 5,000 milliseconds (5 seconds).
    //  *
    //  * @deprecated Use {@link #DEFAULT_TIMEOUT_DURATION}.
    //  */
    // @Deprecated
    // public static let  DEFAULT_TIMEOUT = 5000;

    /**
     * 默认超时时间，为5秒。
     */
    public static let DEFAULT_TIMEOUT_DURATION: Duration = Duration.second * 5

    /**
     * TFTP 的默认端口号，根据 RFC 783 定义为 69。
     */
    public static let DEFAULT_PORT : UInt16= 69;

    /**
     * TFTP 数据包缓冲区大小。计算为 TFTPPacket.SEGMENT_SIZE(512) + 4。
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

    ///** A buffer used to accelerate receives in bufferedReceive() */
    //private var receiveBuffer: ArrayList<Byte>

    // /** A datagram used to minimize memory allocation in bufferedReceive() */
    // private DatagramPacket receiveDatagram;

    // /** A datagram used to minimize memory allocation in bufferedSend() */
    // private DatagramPacket sendDatagram;

    // /**
    //  * A buffer used to accelerate sends in bufferedSend(). It is left package visible so that TFTPClient may be slightly more efficient during file sends. It
    //  * saves the creation of an additional buffer and prevents a buffer copy in _newDataPcket().
    //  */
    //  var sendBuffer : Array<Byte>;

    /**构造一个默认的 TFTP 实例。*/
    public TFTP() {
        _timeout_ = DEFAULT_TIMEOUT_DURATION.toMicroseconds()
        //receiveBuffer = ArrayList<Byte>(PACKET_SIZE)
        //sendBuffer=Array<Byte>()
        //receiveDatagram = null;
    }

    // /**
    //  * 初始化内部缓冲区。缓冲区被 {@link #bufferedSend(TFTPPacket)} 和 {@link #bufferedReceive()} 方法使用。
    //  * 在调用这两个方法之前，必须调用此方法。使用完缓冲操作后，必须调用 {@link #endBufferedOps()} 方法。
    //  */
    // public func beginBufferedOps(): Unit {
    //     receiveBuffer = ArrayList<Byte>(PACKET_SIZE)
    //     //receiveDatagram = new DatagramPacket(receiveBuffer, receiveBuffer.length);
    //     //sendBuffer = Array<Byte>(PACKET_SIZE,item:0)
    //     //sendDatagram = new DatagramPacket(sendBuffer, sendBuffer.length);
    // }

    //     /**
    //      * This is a special method to perform a more efficient packet receive. It should only be used after calling {@link #beginBufferedOps beginBufferedOps() }.
    //      * beginBufferedOps() initializes a set of buffers used internally that prevent the new allocation of a DatagramPacket and byte array for each send and
    //      * receive. To use these buffers you must call the bufferedReceive() and bufferedSend() methods instead of send() and receive(). You must also be certain
    //      * that you don't manipulate the resulting packet in such a way that it interferes with future buffered operations. For example, a TFTPDataPacket received
    //      * with bufferedReceive() will have a reference to the internal byte buffer. You must finish using this data before calling bufferedReceive() again, or else
    //      * the data will be overwritten by the call.
    //      *
    //      * @return The TFTPPacket received.
    //      * @throws InterruptedIOException If a socket timeout occurs. The Java documentation claims an InterruptedIOException is thrown on a DatagramSocket timeout,
    //      *                                but in practice we find a SocketException is thrown. You should catch both to be safe.
    //      * @throws SocketException        If a socket timeout occurs. The Java documentation claims an InterruptedIOException is thrown on a DatagramSocket timeout,
    //      *                                but in practice we find a SocketException is thrown. You should catch both to be safe.
    //      * @throws IOException            If some other I/O error occurs.
    //      * @throws TFTPPacketException    If an invalid TFTP packet is received.
    //      */
    //     public func bufferedReceive() : TFTPPacket {
    //         checkOpen().receive(receiveBuffer)
    //         let newTFTPPacket : TFTPPacket= TFTPPacket.newTFTPPacket(receiveBuffer)
    //         trace("<", newTFTPPacket);
    //         return newTFTPPacket;
    //     }

    // /**
    //  * This is a special method to perform a more efficient packet send. It should only be used after calling {@link #beginBufferedOps beginBufferedOps() }.
    //  * beginBufferedOps() initializes a set of buffers used internally that prevent the new allocation of a DatagramPacket and byte array for each send and
    //  * receive. To use these buffers you must call the bufferedReceive() and bufferedSend() methods instead of send() and receive(). You must also be certain
    //  * that you don't manipulate the resulting packet in such a way that it interferes with future buffered operations. For example, a TFTPDataPacket received
    //  * with bufferedReceive() will have a reference to the internal byte buffer. You must finish using this data before calling bufferedReceive() again, or else
    //  * the data will be overwritten by the call.
    //  *
    //  * @param packet The TFTP packet to send.
    //  * @throws IOException If some I/O error occurs.
    //  */
    // public func bufferedSend(packet: TFTPPacket)  : Unit {
    //     trace(">", packet);
    //     checkOpen().send(packet.newData())
    // }

    /**
     * 通过丢弃可能存在于本地套接字缓冲区中的所有数据包来同步连接。通常用于自定义TFTP客户端或服务器的实现。\n
     * 此方法会在套接字上设置非常短的1毫秒超时，以确保快速丢弃数据包。然后，它会持续尝试从套接字接收数据包，并将每个接收到的数据包丢弃，直到没有更多数据包可用或超时发生。完成后，会恢复原始的超时设置。
     *
     * @notice 使用此方法时需谨慎，如果在TFTP通信的上下文中不恰当地使用，可能会导致丢失预期的数据包。
     */
    public func discardPackets(): Unit {
        // let DatagramPacket datagram = new DatagramPacket(new byte[PACKET_SIZE], PACKET_SIZE);
        var receivedata: Array<Byte> = Array<Byte>(PACKET_SIZE, item: 0)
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

    // /**
    //  * Releases the resources used to perform buffered sends and receives.
    //  */
    // public func endBufferedOps(): Unit {
    //     receiveBuffer.clear()
    //     //receiveDatagram = null;
    //     //sendBuffer = null;
    //     //sendDatagram = null;
    // }

    /**
     * 接收一个 TFTPPacket 数据包。
     *
     * @return 接收到的 TFTPPacket 数据包。
     * @throws NoneValueException 未打开可用的 UdpSocket
     * @throws SocketException 本机缓存过小无法读取报文
     * @throws SocketTimeoutException 读取超时
     * @throws TFTPPacketException 接收到的TFTP数据包无效
     */
    public func receive() {
        var receivedate: Array<Byte> = Array<Byte>(PACKET_SIZE, item: 0)
        checkOpen().receive(receivedate)
        let newTFTPPacket = TFTPPacket.newTFTPPacket(receivedate)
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
        checkOpen().send(packet.newData());
    }

    /**
     * 跟踪功能，此实现不执行任何操作。\n
     * 可以重写此方法以跟踪数据，例如：\n
     * System.out.println(direction + " " + packet.toString());
     *
     * @param direction 方向标识，> 表示发送,  < 表示接收
     * @param packet    要发送或已接收的数据包
     */
    protected func trace(direction: String, packet: TFTPPacket): Unit {
    }
}
