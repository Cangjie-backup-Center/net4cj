package hnu.commons.net.ntp

import hnu.commons.net.DatagramSocketClient
from std import io.IOException

public class NTPUDPClient <: DatagramSocketClient {

    /** The default NTP port. It is set to 123 according to RFC 1305. */
    public static let DEFAULT_PORT: Int32 = 123;

    private var version: UInt32 = NtpV3Packet.VERSION_3;

    /**
     * Retrieves the time information from the specified server on the default NTP port and returns it. The time is the number of milliseconds since 00:00
     * (midnight) 1 January 1900 UTC, as specified by RFC 1305. This method reads the raw NTP packet and constructs a <i>TimeInfo</i> object that allows access
     * to all the fields of the NTP message header.
     *
     * @param host The address of the server.
     * @return The time value retrieved from the server.
     * @throws IOException If an error occurs while retrieving the time.
     */
    public func getTime(host: String): TimeInfo {
        return getTime(host, NtpV3Packet.NTP_PORT);
    }

    /**
     * Retrieves the time information from the specified server and port and returns it. The time is the number of milliseconds since 00:00 (midnight) 1 January
     * 1900 UTC, as specified by RFC 1305. This method reads the raw NTP packet and constructs a <i>TimeInfo</i> object that allows access to all the fields of
     * the NTP message header.
     *
     * @param host The address of the server.
     * @param port The port of the service.
     * @return The time value retrieved from the server.
     * @throws IOException If an error occurs while retrieving the time or if received packet does not match the request.
     */
    public func getTime(host: String, port: UInt16): TimeInfo {
        // if not connected then open to next available UDP port
        if (!isOpen()) {
            open(NtpV3Impl.NTP_PORT);
        }

        var sendmessage: NtpV3Impl = NtpV3Impl(_socket_.getOrThrow())

        sendmessage.setMode(NtpV3Packet.MODE_CLIENT)
        sendmessage.setVersion(version);

        _socket_.getOrThrow().connect(SocketAddress(host, port))

        var recMessage: NtpV3Impl = NtpV3Impl(_socket_.getOrThrow())

        /*
         * Must minimize the time between getting the current time, timestamping the packet, and sending it out which introduces an error in the delay time. No
         * extraneous logging and initializations here !!!
         */
        let now: TimeStamp = TimeStamp.getCurrentTime();

        // Note that if you do not set the transmit time field then originating time
        // in server response is all 0's which is "Thu Feb 07 01:28:16 EST 2036".
        sendmessage.setTransmitTime(now);

        checkOpen().send(sendmessage.buf);
        checkOpen().receive(recMessage.buf);

        let returnTimeMillis: Int64 = DateTime.now().toUnixTimeStamp().toMilliseconds();

        // Prevent invalid time information if response does not match request
        if (!(now == recMessage.getOriginateTimeStamp())) {
            throw IOException("Originate time does not match the request");
        }

        // create TimeInfo message container but don't pre-compute the details yet
        return TimeInfo(recMessage, returnTimeMillis, false);
    }

    /**
     * Returns the NTP protocol version number that client sets on request packet that is sent to remote host (e.g. 3=NTP v3, 4=NTP v4, etc.)
     *
     * @return the NTP protocol version number that client sets on request packet.
     * @see #setVersion(int)
     */
    public func getVersion(): UInt32 {
        return version;
    }

    /**
     * Sets the NTP protocol version number that client sets on request packet communicate with remote host.
     *
     * @param version the NTP protocol version number
     */
    public func setVersion(version: UInt32) {
        this.version = version
    }
}
