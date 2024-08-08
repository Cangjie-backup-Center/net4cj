package hnu.commons.net.discard

import hnu.commons.net.DatagramSocketClient
import hnu.commons.net.util.NetConstants
from std import socket.SocketAddress
from std import socket.TcpSocket

/**
 * DiscardUDPClient 类是实现了 RFC 863 中描述的 Discard 协议的 UDP 客户端。
 * 要使用此类，只需打开本地的 UDP 端口（使用 open() 方法），然后调用 {@link #send() send} 方法向服务器发送数据。
 * 在完成发送丢弃数据后，请调用 close() 方法进行适当的清理。
 *
 * @see DiscardTCPClient
 */
public open class DiscardUDPClient <: DatagramSocketClient {
    /**默认的丢弃协议端口，根据 RFC 863 设置为 9。*/
    public static let DISCARD_DEFAULT_PORT: UInt16 = 9;

    /**要发出的数据。*/
    private var senddata: Array<Byte>
    //private final DatagramPacket sendPacket;

    /**创建一个默认的 DiscardUDPClient 对象，将存储发出数据的数组初始化为空。*/
    public DiscardUDPClient() {
        senddata = NetConstants.EMPTY_BTYE_ARRAY.toArray()
    }

    /**
     * 与 send(data, data.length, host, DiscardUDPClient.DISCARD_DEFAULT_PORT) 相同。
     *
     * @param data 要发送的数据缓冲区
     * @param host 目标主机
     *
     * @throws NoneValueException 目前未创建用于连接的套接字
     * @throws SocketException：当发送数据的大小超出系统限制、系统发送失败或在Windows 平台下远端地址为全零地址
     */
    public func send(data: Array<Byte>, host: String): Unit {
        send(data, data.size, host);
    }

    /**
     * 与 send(data, length, host, DiscardUDPClient.DISCARD_DEFAULT_PORT) 相同。
     *
     * @param data   要发送的数据缓冲区
     * @param length 缓冲区中的数据长度
     * @param host   目标主机
     *
     * @throws NoneValueException 目前未创建用于连接的套接字
     * @throws SocketException：当发送数据的大小超出系统限制、系统发送失败或在Windows 平台下远端地址为全零地址
     */
    public func send(data: Array<Byte>, length: Int64, host: String): Unit {
        send(data, length, host, DISCARD_DEFAULT_PORT);
    }

    /**
     * 将指定的数据发送到指定服务器的指定端口。
     *
     * @param data   要发送的丢弃数据
     * @param length 要发送的数据长度，应小于或等于数据字节数组的长度
     * @param host   服务器的地址
     * @param port   服务端口
     *
     * @throws NoneValueException 目前未创建用于连接的套接字
     * @throws SocketException 当发送数据的大小超出系统限制、系统发送失败或在Windows 平台下远端地址为全零地址
     */
    public func send(data: Array<Byte>, length: Int64, host: String, port: UInt16): Unit {
        senddata = data.toArray()
        senddata = senddata.slice(0, length)
        checkOpen().sendTo(SocketAddress(host, port), senddata)
    }
}
