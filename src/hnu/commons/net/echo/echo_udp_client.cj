package hnu.commons.net.echo

import hnu.commons.net.discard.DiscardUDPClient
import hnu.commons.net.util.NetConstants

public class EchoUDPClient <: DiscardUDPClient {
    /** The default echo port. It is set to 7 according to RFC 862. */
    public static let ECHO_DEFAULT_PORT: UInt16 = 7;

    private var receivedata: Array<Byte> = NetConstants.EMPTY_BTYE_ARRAY.toArray()
    //private let DatagramPacket receivePacket = new DatagramPacket(NetConstants.EMPTY_BTYE_ARRAY, 0);

    /**
     * Same as <code> receive(data, data.length)</code>
     *
     * @param data the buffer to receive the input
     * @return the number of bytes
     * @throws IOException on error
     */
    public func receive(data: Array<Byte>): Int64 {
        return receive(data, data.size);
    }

    /**
     * Receives echoed data and returns its length. The data may be divided up among multiple datagrams, requiring multiple calls to receive. Also, the UDP
     * packets will not necessarily arrive in the same order they were sent.
     *
     * @param data   the buffer to receive the input
     * @param length of the buffer
     *
     * @return Length of actual data received.
     * @throws IOException If an error occurs while receiving the data.
     */
    public func receive(data: Array<Byte>, length: Int64): Int64 {
        receivedata = data.toArray()
        receivedata = receivedata.slice(0, length)
        var reallength: Int64 = checkOpen().receive(receivedata) //需要测试一下在原来的函数中是覆盖还是追加

        return reallength;
    }

    /** Same as <code> send(data, data.length, host) </code> */
    public func echosend(data: Array<Byte>, host: String): Unit {
        echosend(data, data.size, host, ECHO_DEFAULT_PORT);
    }

    /**
     * Sends the specified data to the specified server at the default echo port.
     *
     * @param data   The echo data to send.
     * @param length The length of the data to send. Should be less than or equal to the length of the data byte array.
     * @param host   The address of the server.
     * @throws IOException If an error occurs during the datagram send operation.
     */
    public func echosend(data: Array<Byte>, length: Int64, host: String, port: UInt16): Unit {
        send(data, length, host, ECHO_DEFAULT_PORT);
    }
}
