package hnu.commons.net.discard

import hnu.commons.net.DatagramSocketClient
import hnu.commons.net.util.NetConstants
from std import socket.SocketAddress

/**
 * The DiscardUDPClient class is a UDP implementation of a client for the Discard protocol described in RFC 863. To use the class, just open a local UDP port
 * with {@link org.apache.commons.net.DatagramSocketClient#open open } and call {@link #send send } to send datagrams to the server After you're done sending
 * discard data, call {@link org.apache.commons.net.DatagramSocketClient#close close() } to clean up properly.
 *
 * @see DiscardTCPClient
 */
public open class DiscardUDPClient <: DatagramSocketClient {
    /** The default discard port. It is set to 9 according to RFC 863. */
    public static let DISCARD_DEFAULT_PORT: UInt16 = 9;

    private var senddata: Array<Byte>
    //private final DatagramPacket sendPacket;

    public DiscardUDPClient() {
        senddata = NetConstants.EMPTY_BTYE_ARRAY.toArray()
    }

    /**
     * Same as <code>send(data, data.length, host. DiscardUDPClient.DEFAULT_PORT)</code>.
     *
     * @param data the buffer to send
     * @param host the target host
     * @see #send(byte[], int, InetAddress, int)
     * @throws IOException if an error occurs
     */
    public func send(data: Array<Byte>, host: String): Unit {
        send(data, data.size, host, DISCARD_DEFAULT_PORT);
    }

    /**
     * Same as <code>send(data, length, host. DiscardUDPClient.DEFAULT_PORT)</code>.
     *
     * @param data   the buffer to send
     * @param length the length of the data in the buffer
     * @param host   the target host
     * @see #send(byte[], int, InetAddress, int)
     * @throws IOException if an error occurs
     */
    public func send(data: Array<Byte>, length: Int64, host: String): Unit {
        send(data, length, host, DISCARD_DEFAULT_PORT);
    }

    /**
     * Sends the specified data to the specified server at the specified port.
     *
     * @param data   The discard data to send.
     * @param length The length of the data to send. Should be less than or equal to the length of the data byte array.
     * @param host   The address of the server.
     * @param port   The service port.
     * @throws IOException If an error occurs during the datagram send operation.
     */
    public func send(data: Array<Byte>, length: Int64, host: String, port: UInt16): Unit {
        senddata = data.toArray()
        senddata = senddata.slice(0, length)
        checkOpen().sendTo(SocketAddress(host, port), senddata)
    }
}
