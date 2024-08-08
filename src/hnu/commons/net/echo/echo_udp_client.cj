package hnu.commons.net.echo

import hnu.commons.net.discard.DiscardUDPClient
import hnu.commons.net.util.NetConstants

/**
 * EchoUDPClient 类是实现了 RFC 862 中描述的 Echo 协议的 UDP 客户端。
 * 要使用此类，只需打开本地的 UDP 端口（使用 open() 方法），
 * 然后调用 {@link #echosend()} 方法向服务器发送数据，接着调用 {@link #receive()} 方法接收回显数据。
 * 在完成回显数据操作后，请调用 close() 进行适当的清理。
 *
 * @see EchoTCPClient
 * @see DiscardUDPClient
 */
public class EchoUDPClient <: DiscardUDPClient {
    /**默认的 echo 协议端口，根据 RFC 862 设置为 7。*/
    public static let ECHO_DEFAULT_PORT: UInt16 = 7;

    /**放置接收数据的数组。*/
    private var receivedata: Array<Byte> = NetConstants.EMPTY_BTYE_ARRAY.toArray()
    //private let DatagramPacket receivePacket = new DatagramPacket(NetConstants.EMPTY_BTYE_ARRAY, 0);

    /**
     * 与 receive(data, data.length) 相同。
     *
     * @param data 接收输入的缓冲区
     * @return 接收到的字节数
     */
    public func receive(data: Array<Byte>): Int64 {
        return receive(data, data.size);
    }

    /**
     * 接收回显数据并返回其长度。数据可能分散在多个数据报中，可能需要多次调用 receive 方法。此外，UDP 数据包不一定按发送顺序到达。
     *
     * @param data   接收输入的缓冲区
     * @param length 缓冲区的长度
     * @return 实际接收到的数据长度
     */
    public func receive(data: Array<Byte>, length: Int64): Int64 {
        receivedata = data.toArray()
        receivedata = receivedata.slice(0, length)
        var (remoteAddr, reallength) = checkOpen().receiveFrom(receivedata)

        return reallength;
    }

    /**与 send(data, data.length, host) 相同。*/
    public func echosend(data: Array<Byte>, host: String): Unit {
        echosend(data, data.size, host);
    }

    /**
     * 将指定的数据发送到指定服务器的默认 echo 端口。
     *
     * @param data   要发送的 echo 数据
     * @param length 要发送的数据长度，应小于或等于数据字节数组的长度。
     * @param host   服务器的地址
     *
     */
    public func echosend(data: Array<Byte>, length: Int64, host: String): Unit {
        send(data, length, host, ECHO_DEFAULT_PORT);
    }

    /**
     * 获取接收到的数据。
     * @return 缓存的接收到的数据
     */
    public func getreceivedata(): Array<UInt8> {
        return receivedata
    }
}
