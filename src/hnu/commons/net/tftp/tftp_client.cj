package hnu.commons.net.tftp

from std import io.OutputStream
from std import io.InputStream
from std import io.IOException
from std import math.max

/**
 * TFTPClient类封装了通过 TFTP 接收和发送文件所需的所有 TFTP 协议方面的细节。
 * 大多数用户只需关注 {@link #open()}、{@link #close()} 方法 {@link #sendFile sendFile()} 和
 * {@link #receiveFile() receiveFile()}方法以及可能的{@link #setMaxTimeouts()} 、setDefaultTimeout() 进行性能调优。
 * TFTP 协议和数据包格式的详细信息可在 RFC 783 中找到。
 *
 * @see TFTP
 * @see TFTPPacket
 * @see TFTPPacketException
 */
public class TFTPClient <: TFTP {
    /**
     * 在放弃重试 receive 并失败之前，允许的 receive 尝试超时的默认最大次数。默认为5次超时。
     */
    public static let DEFAULT_MAX_TIMEOUTS: Int64 = 5;

    /** 允许失败之前的最大超时次数。 */
    private var maxTimeouts: Int64

    /**下载中接收的字节数。 */
    private var totalBytesReceived: Int64

    /**上传中发送的字节数。 */
    private var totalBytesSent: Int64

    /**
     * 创建一个 TFTPClient 实例，具有 DEFAULT_TIMEOUT 的默认超时值，DEFAULT_MAX_TIMEOUTS 的最大超时值。
     */
    TFTPClient() {
        maxTimeouts = DEFAULT_MAX_TIMEOUTS
        totalBytesReceived = 0
        totalBytesSent = 0
    }

    /**
     * 返回允许在接收文件或发送文件操作中超时之前尝试接收的最大次数。
     *
     * @return 允许的最大超时次数。
     */
    public func getMaxTimeouts(): Int64 {
        return maxTimeouts;
    }

    /**
     * @return 正在进行的下载中接收的总字节数
     */
    public func getTotalBytesReceived(): Int64 {
        return totalBytesReceived;
    }

    /**
     * @return 正在进行的上传中发送的总字节数
     */
    public func getTotalBytesSent(): Int64 {
        return totalBytesSent;
    }

    /**
     * 与调用 receiveFile(fileName, mode, output, host, TFTP.DEFAULT_PORT) 相同。
     *
     * @param fileName 要接收的文件的名称。
     * @param mode     传输的TFTP模式（MODE常量之一）
     * @param output   应写入文件的OutputStream
     * @param host     提供文件的远程主机。
     * @return 读取的字节数
     * @throws IOException 如果发生I/O错误。错误的性质将在消息中报告。
     */
    public func receiveFile(fileName: String, mode: Int64, output: OutputStream, host: String): Int64 {
        return receiveFile(fileName, mode, output, host, DEFAULT_PORT);
    }

    /**
     * 请求从远程主机获取指定的文件，将文件写入 OutputStream ，关闭连接，并返回读取的字节数。
     * 必须先使用 open() 方法创建本地 DatagramSocket ,然后调用此方法。
     * 此方法不会关闭包含文件的 OutputStream ，您必须在方法调用后关闭它。
     *
     * @param fileName 要接收的文件名
     * @param mode     传输的TFTP模式（MODE常量之一）
     * @param output   应写入文件的 OutputStream
     * @param hostname 提供文件的远程主机名
     * @param port     远程 TFTP 服务器的端口号
     * @return 读取的字节数
     * @throws IOException          如果发生I/O错误。错误的性质将在消息中报告
     */
    public func receiveFile(fileName: String, mode: Int64, output: OutputStream, host: String, port: UInt16): Int64 {
        var remotehost: String = host;
        var bytesRead: Int64 = 0;
        var lastBlock: Int32 = 0;
        var block: Int32 = 1;
        var hostPort: UInt16 = 0;
        var dataLength: Int64 = 0;

        totalBytesReceived = 0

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
                                            var actualdata: Array<Byte> = data.getData().slice(data.offset, data.length)
                                            output.write(actualdata);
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
     * 与调用 sendFile(fileName, mode, input, host, port) 相同。
     *
     * @param fileName 远程服务器在其文件系统上创建文件时应使用的名称
     * @param mode     传输的TFTP模式（MODE常量之一）
     * @param input    包含要发送的数据的输入流
     * @param host     接收文件的远程主机名
     * @throws IOException          如果发生I/O错误。错误的性质将在消息中报告。
     */
    public func sendFile(fileName: String, mode: Int64, input: InputStream, host: String): Unit {
        sendFile(fileName, mode, input, host, DEFAULT_PORT);
    }

    /**
     * 请求发送文件到远程主机，从 InputStream 读取文件，将文件发送到远程主机，并关闭连接。
     *
     * @param fileName 远程服务器在其文件系统上创建文件时应使用的名称
     * @param mode     传输的 TFTP 模式（MODE 常量之一）
     * @param input    包含要发送的数据的输入流
     * @param hostname 接收文件的远程主机的名称。
     * @param port     远程 TFTP 服务器的端口号。
     * @throws IOException 发生 I/O 错误
     */
    public func sendFile(fileName: String, mode: Int64, input: InputStream, host: String, port: UInt16) {
        var remotehost: String = host;
        var block: Int32 = 0;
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
                var databuffer: Array<Byte> = Array<Byte>(dataLength + offset, item: 0)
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
     * 设置允许超时尝试的最大次数。这是指在 receive() 方法等待数据包时允许的超时次数。
     *
     * @param numTimeouts 最大超时次数
     */
    public func setMaxTimeouts(numTimeouts: Int64): Unit {
        maxTimeouts = max(numTimeouts, 1)
    }
}
