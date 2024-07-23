package hnu.commons.net.tftp

from std import io.OutputStream
from std import io.InputStream
from std import io.IOException
from std import math.max

/**
 * The TFTPClient class encapsulates all the aspects of the TFTP protocol necessary to receive and send files through TFTP. It is derived from the
 * {@link org.apache.commons.net.tftp.TFTP} because it is more convenient than using aggregation, and as a result exposes the same set of methods to allow you
 * to deal with the TFTP protocol directly. However, almost every user should only be concerend with the the
 * {@link org.apache.commons.net.DatagramSocketClient#open open() }, {@link org.apache.commons.net.DatagramSocketClient#close close() }, {@link #sendFile
 * sendFile() }, and {@link #receiveFile receiveFile() } methods. Additionally, the {@link #setMaxTimeouts setMaxTimeouts() } and
 * {@link org.apache.commons.net.DatagramSocketClient#setDefaultTimeout setDefaultTimeout() } methods may be of importance for performance tuning.
 * <p>
 * Details regarding the TFTP protocol and the format of TFTP packets can be found in RFC 783. But the point of these classes is to keep you from having to
 * worry about the internals.
 *
 *
 * @see TFTP
 * @see TFTPPacket
 * @see TFTPPacketException
 */
public class TFTPClient <: TFTP {
    /**
     * The default number of times a {@code receive} attempt is allowed to timeout before ending attempts to retry the {@code receive} and failing.
     * The default is 5 timeouts.
     */
    public static let DEFAULT_MAX_TIMEOUTS: Int64 = 5;

    /** The maximum number of timeouts allowed before failing. */
    private var maxTimeouts: Int64

    /** The number of bytes received in the ongoing download. */
    private var totalBytesReceived: Int64

    /** The number of bytes sent in the ongoing upload. */
    private var totalBytesSent: Int64

    /**
     * Creates a TFTPClient instance with a default timeout of DEFAULT_TIMEOUT, maximum timeouts value of DEFAULT_MAX_TIMEOUTS, a null socket, and buffered
     * operations disabled.
     */
    TFTPClient() {
        maxTimeouts = DEFAULT_MAX_TIMEOUTS
        totalBytesReceived = 0
        totalBytesSent = 0
    }

    /**
     * Returns the maximum number of times a {@code receive} attempt is allowed to timeout before ending attempts to retry the {@code receive} and failing.
     *
     * @return The maximum number of timeouts allowed.
     */
    public func getMaxTimeouts(): Int64 {
        return maxTimeouts;
    }

    /**
     * @return The number of bytes received in the ongoing download
     */
    public func getTotalBytesReceived(): Int64 {
        return totalBytesReceived;
    }

    /**
     * @return The number of bytes sent in the ongoing download
     */
    public func getTotalBytesSent(): Int64 {
        return totalBytesSent;
    }

    /**
     * Same as calling receiveFile(fileName, mode, output, host, TFTP.DEFAULT_PORT).
     *
     * @param fileName The name of the file to receive.
     * @param mode     The TFTP mode of the transfer (one of the MODE constants).
     * @param output   The OutputStream to which the file should be written.
     * @param host     The remote host serving the file.
     * @return number of bytes read
     * @throws IOException If an I/O error occurs. The nature of the error will be reported in the message.
     */
    //localfile 为要写入的本地的文件。替换掉了写入文件的输出流
    public func receiveFile(fileName: String, mode: Int64, output: OutputStream, host: String): Int64 {
        return receiveFile(fileName, mode, output, host, DEFAULT_PORT);
    }

    /**
     * Requests a named file from a remote host, writes the file to an OutputStream, closes the connection, and returns the number of bytes read. A local UDP
     * socket must first be created by {@link org.apache.commons.net.DatagramSocketClient#open open()} before invoking this method. This method will not close
     * the OutputStream containing the file; you must close it after the method invocation.
     *
     * @param fileName The name of the file to receive.
     * @param mode     The TFTP mode of the transfer (one of the MODE constants).
     * @param output   The OutputStream to which the file should be written.
     * @param host     The remote host serving the file.
     * @param port     The port number of the remote TFTP server.
     * @return number of bytes read
     * @throws IOException If an I/O error occurs. The nature of the error will be reported in the message.
     */
    public func receiveFile(fileName: String, mode: Int64, output: OutputStream, host: String, port: UInt16): Int64 {
        var remotehost: String = host;
        var bytesRead: Int64 = 0;
        var lastBlock: Int64 = 0;
        var block: Int64 = 1;
        var hostPort: UInt16 = 0;
        var dataLength: Int64 = 0;

        totalBytesReceived = 0

        //根据接收方系统的配置进行适当的转换换行符，未找到对应输出流，可能需要自己对输出内容进行更改
        // if (mode == TFTP.ASCII_MODE) {
        //     output = FromNetASCIIOutputStream(output);
        // }

        var sent: TFTPPacket = TFTPReadRequestPacket(remotehost, port, fileName, mode)
        var ack: TFTPAckPacket = TFTPAckPacket(remotehost, port, 0)

        //未使用datapacket
        //beginBufferedOps();

        var justStarted: Bool = true; //用于标记第一次接收到数据包
        try {
            do { // while more data to fetch
                send(sent); // start the fetch/send an ack
                var wantReply: Bool = true
                var timeouts: Int64 = 0;
                do { // until successful response
                    try {
                        var received: TFTPPacket = receive()
                        // The first time we receive we get the port number and
                        // answering host address (for hosts with multiple IPs)
                        let recdPort: UInt16 = received.getPort();
                        let recdAddress: String = received.getAddress();
                        if (justStarted) {
                            justStarted = false
                            if (recdPort == port) { // must not use the control port here
                                let error: TFTPErrorPacket = TFTPErrorPacket(
                                    recdAddress,
                                    recdPort,
                                    TFTPErrorPacket.UNKNOWN_TID,
                                    "INCORRECT SOURCE PORT"
                                );
                                send(error);
                                throw IOException("Incorrect source port (" + recdPort.toString() + ") in request reply."
                                );
                            }
                            hostPort = recdPort
                            ack.setPort(hostPort);
                            if (remotehost != recdAddress) {
                                remotehost = recdAddress
                                ack.setAddress(remotehost);
                                sent.setAddress(remotehost);
                            }
                        }
                        // Comply with RFC 783 indication that an error acknowledgment
                        // should be sent to originator if unexpected TID or host.
                        if (remotehost == recdAddress && recdPort == hostPort) {
                            match (received.getPacketType()) {
                                case 5 => //TFTPPacket.ERROR=5
                                    var error: TFTPErrorPacket = (received as TFTPErrorPacket).getOrThrow()
                                    throw IOException(
                                        "Error code " + error.getError().toString() + " received: " + error.getMessage()
                                    )
                                case 3 => //TFTPPacket.DATA=3
                                    var data: TFTPDataPacket = (received as TFTPDataPacket).getOrThrow()
                                    dataLength = data.getDataLength()
                                    lastBlock = data.getBlockNumber()

                                    if (lastBlock == block) { // is the next block number?
                                        try {
                                            //测试时需要检查不同系统间传ASCII文件时，换行符需不要进行转换处理！！

                                            var actualdata: Array<Byte> = data.getData().slice(data.offset, data.length)
                                            output.write(data.getData());
                                        } catch (e: IOException) {
                                            var error = TFTPErrorPacket(
                                                remotehost,
                                                hostPort,
                                                TFTPErrorPacket.OUT_OF_SPACE,
                                                "File write failed."
                                            );
                                            send(error);
                                            throw e;
                                        }
                                        block++;
                                        if (block > 65535) {
                                            // wrap the block number
                                            block = 0
                                        }
                                        wantReply = false // got the next block, drop out to ack it
                                    } else { // unexpected block number
                                        discardPackets();

                                        if (block == 0) {
                                            block = 65535
                                        } else {
                                            block = block - 1
                                        }

                                        if (lastBlock == block) {
                                            wantReply = false // Resend last acknowledgemen
                                        }
                                    }
                                    break;

                                case _ => throw IOException(
                                    "Received unexpected packet type (" + received.getPacketType().toString() + ")");
                            }
                        } else { // incorrect host or TID
                            var error = TFTPErrorPacket(
                                recdAddress,
                                recdPort,
                                TFTPErrorPacket.UNKNOWN_TID,
                                "Unexpected host or port."
                            );
                            send(error);
                        }
                    } catch (e: SocketException | NoneValueException | SocketTimeoutException) {
                        timeouts++
                        if (timeouts >= maxTimeouts) {
                            throw IOException("Connection timed out.");
                        }
                    } catch (e: TFTPPacketException) {
                        throw IOException("Bad packet: " + e.message);
                    }
                } while (wantReply) // waiting for response

                ack.setBlockNumber(lastBlock);
                sent = ack
                bytesRead += dataLength
                totalBytesReceived += dataLength
            } while (dataLength == TFTPPacket.SEGMENT_SIZE) // not eof
            send(sent); // send the final ack
        } finally {}
        return bytesRead;
    }

    // /**
    //  * Same as calling receiveFile(fileName, mode, output, hostname, TFTP.DEFAULT_PORT).
    //  *
    //  * @param fileName The name of the file to receive.
    //  * @param mode     The TFTP mode of the transfer (one of the MODE constants).
    //  * @param output   The OutputStream to which the file should be written.
    //  * @param hostname The name of the remote host serving the file.
    //  * @return number of bytes read
    //  * @throws IOException          If an I/O error occurs. The nature of the error will be reported in the message.
    //  * @throws UnknownHostException If the hostname cannot be resolved.
    //  */
    // public func receiveFile(final String fileName, final int mode, final OutputStream output, final String hostname) throws UnknownHostException, IOException {
    //     return receiveFile(fileName, mode, output, InetAddress.getByName(hostname), DEFAULT_PORT);
    // }

    // /**
    //  * Requests a named file from a remote host, writes the file to an OutputStream, closes the connection, and returns the number of bytes read. A local UDP
    //  * socket must first be created by {@link org.apache.commons.net.DatagramSocketClient#open open()} before invoking this method. This method will not close
    //  * the OutputStream containing the file; you must close it after the method invocation.
    //  *
    //  * @param fileName The name of the file to receive.
    //  * @param mode     The TFTP mode of the transfer (one of the MODE constants).
    //  * @param output   The OutputStream to which the file should be written.
    //  * @param hostname The name of the remote host serving the file.
    //  * @param port     The port number of the remote TFTP server.
    //  * @return number of bytes read
    //  * @throws IOException          If an I/O error occurs. The nature of the error will be reported in the message.
    //  * @throws UnknownHostException If the hostname cannot be resolved.
    //  */
    // public int receiveFile(final String fileName, final int mode, final OutputStream output, final String hostname, final int port)
    //         throws UnknownHostException, IOException {
    //     return receiveFile(fileName, mode, output, InetAddress.getByName(hostname), port);
    // }

    /**
     * Same as calling sendFile(fileName, mode, input, host, TFTP.DEFAULT_PORT).
     *
     * @param fileName The name the remote server should use when creating the file on its file system.
     * @param mode     The TFTP mode of the transfer (one of the MODE constants).
     * @param input    the input stream containing the data to be sent
     * @param host     The name of the remote host receiving the file.
     * @throws IOException          If an I/O error occurs. The nature of the error will be reported in the message.
     * @throws UnknownHostException If the hostname cannot be resolved.
     */
    public func sendFile(fileName: String, mode: Int64, input: InputStream, host: String): Unit {
        sendFile(fileName, mode, input, host, DEFAULT_PORT);
    }

    /**
     * Requests to send a file to a remote host, reads the file from an InputStream, sends the file to the remote host, and closes the connection. A local UDP
     * socket must first be created by {@link org.apache.commons.net.DatagramSocketClient#open open()} before invoking this method. This method will not close
     * the InputStream containing the file; you must close it after the method invocation.
     *
     * @param fileName The name the remote server should use when creating the file on its file system.
     * @param mode     The TFTP mode of the transfer (one of the MODE constants).
     * @param input    the input stream containing the data to be sent
     * @param host     The remote host receiving the file.
     * @param port     The port number of the remote TFTP server.
     * @throws IOException If an I/O error occurs. The nature of the error will be reported in the message.
     */
    public func sendFile(fileName: String, mode: Int64, input: InputStream, host: String, port: UInt16) {
        var remotehost: String = host;
        var block: Int64 = 0;
        var hostPort: UInt16 = 0;
        var justStarted: Bool = true
        var lastAckWait: Bool = false

        totalBytesSent = 0

        // if (mode == TFTP.ASCII_MODE) {
        //     input = new ToNetASCIIInputStream(input);
        // }

        var sent: TFTPPacket = TFTPWriteRequestPacket(remotehost, port, fileName, mode);
        var data: TFTPDataPacket = TFTPDataPacket(remotehost, port, 0, Array<Byte>(), 4, 0);

        try {
            do { // until eof
                // first time: block is 0, lastBlock is 0, send a request packet.
                // subsequent: block is integer starting at 1, send data packet.
                send(sent);
                var wantReply: Bool = true;
                var timeouts = 0;
                do {
                    try {
                        let received: TFTPPacket = receive();
                        let recdAddress: String = received.getAddress();
                        let recdPort: UInt16 = received.getPort();
                        // The first time we receive we get the port number and
                        // answering host address (for hosts with multiple IPs)
                        if (justStarted) {
                            justStarted = false
                            if (recdPort == port) { // must not use the control port here
                                let error: TFTPErrorPacket = TFTPErrorPacket(
                                    recdAddress,
                                    recdPort,
                                    TFTPErrorPacket.UNKNOWN_TID,
                                    "INCORRECT SOURCE PORT"
                                );
                                send(error);
                                throw IOException("Incorrect source port (" + recdPort.toString() + ") in request reply."
                                );
                            }
                            hostPort = recdPort
                            data.setPort(hostPort);
                            if (remotehost != recdAddress) {
                                remotehost = recdAddress
                                data.setAddress(remotehost);
                                sent.setAddress(remotehost);
                            }
                        }
                        // Comply with RFC 783 indication that an error acknowledgment
                        // should be sent to originator if unexpected TID or host.
                        if (remotehost == recdAddress && recdPort == hostPort) {
                            match (received.getPacketType()) {
                                case 5 => //TFTPPacket.ERROR=5
                                    let error: TFTPErrorPacket = (received as TFTPErrorPacket).getOrThrow();
                                    throw IOException(
                                        "Error code " + error.getError().toString() + " received: " + error.getMessage()
                                    );
                                case 4 => // TFTPPacket.ACKNOWLEDGEMENT = 4;

                                    let lastBlock = (received as TFTPAckPacket).getOrThrow().getBlockNumber();

                                    if (lastBlock == block) {
                                        block++;
                                        if (block > 65535) {
                                            // wrap the block number
                                            block = 0
                                        }
                                        wantReply = false // got the ack we want
                                    } else {
                                        discardPackets();
                                    }
                                    break;
                                case _ => throw IOException("Received unexpected packet type.");
                            }
                        } else { // wrong host or TID; send error
                            let error: TFTPErrorPacket = TFTPErrorPacket(
                                recdAddress,
                                recdPort,
                                TFTPErrorPacket.UNKNOWN_TID,
                                "Unexpected host or port."
                            );
                            send(error)
                        }
                    } catch (e: SocketException | NoneValueException | SocketTimeoutException) {
                        timeouts++;
                        if (timeouts >= maxTimeouts) {
                            throw IOException("Connection timed out.");
                        }
                    } catch (e: TFTPPacketException) {
                        throw IOException("Bad packet: " + e.message);
                    }
                    // retry until a good ack
                } while (wantReply)

                if (lastAckWait) {
                    break; // we were waiting for this; now all done
                }

                var dataLength = TFTPPacket.SEGMENT_SIZE;
                var offset = 4;
                var databuffer: Array<Byte> = Array<Byte>(dataLength, item: 0)
                var receivebuffer: Array<Byte> = Array<Byte>(dataLength, item: 0)
                var totalThisPacket = input.read(receivebuffer)

                for (i in 0..totalThisPacket) {
                    databuffer[4 + i] = receivebuffer[i]
                }

                if (totalThisPacket < TFTPPacket.SEGMENT_SIZE) {
                    /* this will be our last packet -- send, wait for ack, stop */
                    lastAckWait = true
                }

                data.setBlockNumber(block);
                data.setData(databuffer, 4, totalThisPacket);
                sent = data
                totalBytesSent += totalThisPacket
            } while (true); // loops until after lastAckWait is set
        } finally {}
    }

    // /**
    //  * Same as calling sendFile(fileName, mode, input, hostname, TFTP.DEFAULT_PORT).
    //  *
    //  * @param fileName The name the remote server should use when creating the file on its file system.
    //  * @param mode     The TFTP mode of the transfer (one of the MODE constants).
    //  * @param input    the input stream containing the data to be sent
    //  * @param hostname The name of the remote host receiving the file.
    //  * @throws IOException          If an I/O error occurs. The nature of the error will be reported in the message.
    //  * @throws UnknownHostException If the hostname cannot be resolved.
    //  */
    // public void sendFile(final String fileName, final int mode, final InputStream input, final String hostname) throws UnknownHostException, IOException {
    //     sendFile(fileName, mode, input, InetAddress.getByName(hostname), DEFAULT_PORT);
    // }

    // /**
    //  * Requests to send a file to a remote host, reads the file from an InputStream, sends the file to the remote host, and closes the connection. A local UDP
    //  * socket must first be created by {@link org.apache.commons.net.DatagramSocketClient#open open()} before invoking this method. This method will not close
    //  * the InputStream containing the file; you must close it after the method invocation.
    //  *
    //  * @param fileName The name the remote server should use when creating the file on its file system.
    //  * @param mode     The TFTP mode of the transfer (one of the MODE constants).
    //  * @param input    the input stream containing the data to be sent
    //  * @param hostname The name of the remote host receiving the file.
    //  * @param port     The port number of the remote TFTP server.
    //  * @throws IOException          If an I/O error occurs. The nature of the error will be reported in the message.
    //  * @throws UnknownHostException If the hostname cannot be resolved.
    //  */
    // public void sendFile(final String fileName, final int mode, final InputStream input, final String hostname, final int port)
    //         throws UnknownHostException, IOException {
    //     sendFile(fileName, mode, input, InetAddress.getByName(hostname), port);
    // }

    /**
     * Sets the maximum number of times a {@code receive} attempt is allowed to timeout during a receiveFile() or sendFile() operation before ending
     * attempts to retry the {@code receive} and failing. The default is DEFAULT_MAX_TIMEOUTS.
     *
     * @param numTimeouts The maximum number of timeouts to allow. Values less than 1 should not be used, but if they are, they are treated as 1.
     */
    public func setMaxTimeouts(numTimeouts: Int64): Unit {
        maxTimeouts = max(numTimeouts, 1)
    }
}
