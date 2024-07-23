package hnu.commons.net.tftp

public abstract class TFTPPacket {
    /**
     * The minimum size of a packet. This is 4 bytes. It is enough to store the opcode and blocknumber or other required data depending on the packet type.
     */
    static let MIN_PACKET_SIZE = 4;

    /**
     * This is the actual TFTP spec identifier and is equal to 1. Identifier returned by {@link #getType getType()} indicating a read request packet.
     */
    public static let READ_REQUEST = 1;

    /**
     * This is the actual TFTP spec identifier and is equal to 2. Identifier returned by {@link #getType getType()} indicating a write request packet.
     */
    public static let WRITE_REQUEST = 2;

    /**
     * This is the actual TFTP spec identifier and is equal to 3. Identifier returned by {@link #getType getType()} indicating a data packet.
     */
    public static let DATA = 3;

    /**
     * This is the actual TFTP spec identifier and is equal to 4. Identifier returned by {@link #getType getType()} indicating an acknowledgement packet.
     */
    public static let ACKNOWLEDGEMENT = 4;

    /**
     * This is the actual TFTP spec identifier and is equal to 5. Identifier returned by {@link #getType getType()} indicating an error packet.
     */
    public static let ERROR = 5;

    /**
     * The TFTP data packet maximum segment size in bytes. This is 512 and is useful for those familiar with the TFTP protocol who want to use the
     * {@link org.apache.commons.net.tftp.TFTP} class methods to implement their own TFTP servers or clients.
     */
    public static let SEGMENT_SIZE = 512;

    /** The type of packet. */
    var packettype: Int64 = 0;

    /** The port the packet came from or is going to. */
    static var port: UInt16 = 0;

    /** The host the packet is going to be sent or where it came from. */
    static var address: String = "";

    /**
     * This constructor is not visible outside the package. It is used by subclasses within the package to initialize base data.
     *
     * @param type    The type of the packet.
     * @param address The host the packet came from or is going to be sent.
     * @param port    The port the packet came from or is going to be sent.
     **/
    init(packettype: Int64, address: String, port: UInt16) {
        this.packettype = packettype
        TFTPPacket.address = address
        TFTPPacket.port = port
    }
    /**
     * When you receive a datagram that you expect to be a TFTP packet, you use this factory method to create the proper TFTPPacket object encapsulating the
     * data contained in that datagram. This method is the only way you can instantiate a TFTPPacket derived class from a datagram.
     *
     * @param datagram The datagram containing a TFTP packet.
     * @return The TFTPPacket object corresponding to the datagram.
     * @throws TFTPPacketException If the datagram does not contain a valid TFTP packet.
     */
    public static func newTFTPPacket(datagram: Array<Byte>){
        var packet: TFTPPacket

        if (datagram.size < MIN_PACKET_SIZE) {
            throw TFTPPacketException("Bad packet. Datagram data length is too short.");
        }

        let usesocketAddress = SocketAddress(address, port)

        var temppackettype: Int64 = Int64(datagram[1])

        if (temppackettype == READ_REQUEST) {
            packet = TFTPReadRequestPacket(datagram, usesocketAddress)
        } else if (temppackettype == WRITE_REQUEST) {
            packet = TFTPWriteRequestPacket(datagram, usesocketAddress)
        } else if (temppackettype == DATA) {
            packet = TFTPDataPacket(datagram, usesocketAddress)
        } else if (temppackettype == ACKNOWLEDGEMENT) {
            packet = TFTPAckPacket(datagram, usesocketAddress)
        } else if (temppackettype == ERROR) {
            packet = TFTPErrorPacket(datagram, usesocketAddress)
        } else {
            throw TFTPPacketException("Bad packet.  Invalid TFTP operator code.")
        }

        return packet;
    }

    /**
     * Returns the address of the host where the packet is going to be sent or where it came from.
     *
     * @return The type of the packet.
     */
    public func getAddress(): String {
        return address;
    }

    /**
     * Returns the port where the packet is going to be sent or where it came from.
     *
     * @return The port where the packet came from or where it is going.
     */
    public func getPort(): UInt16 {
        return port;
    }

    /**
     * Returns the type of the packet.
     *
     * @return The type of the packet.
     */
    public func getPacketType(): Int64 {
        return packettype;
    }

    /**
     * Creates a UDP datagram containing all the TFTP packet data in the proper format. This is an abstract method, exposed to the programmer in case he wants
     * to implement his own TFTP client instead of using the {@link org.apache.commons.net.tftp.TFTPClient} class. Under normal circumstances, you should not
     * have a need to call this method.
     *
     * @return A UDP datagram containing the TFTP packet.
     */
    public func newData(): Array<Byte>

    //这个函数未翻译
    // /**
    //  * This is an abstract method only available within the package for implementing efficient datagram transport by eliminating buffering. It takes a datagram
    //  * as an argument, and a byte buffer in which to store the raw datagram data. Inside the method, the data should be set as the datagram's data and the
    //  * datagram returned.
    //  *
    //  * @param datagram The datagram to create.
    //  * @param data     The buffer to store the packet and to use in the datagram.
    //  * @return The datagram argument.
    //  */
    // func newDatagram( datagram : DatagramPacket, data : Array<Byte>): DatagramPacket

    /**
     * Sets the host address where the packet is going to be sent.
     *
     * @param address the address to set
     */
    public func setAddress(address: String): Unit {
        TFTPPacket.address = address
    }

    /**
     * Sets the port where the packet is going to be sent.
     *
     * @param port the port to set
     */
    public func setPort(port: UInt16): Unit {
        TFTPPacket.port = port
    }

    /**
     * For debugging
     *
     * @since 3.6
     */
    public open func toString(): String {
        return "${address} ${port} ${packettype}"
    }
}
