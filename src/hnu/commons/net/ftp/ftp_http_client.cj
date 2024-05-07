package hnu.commons.net.ftp

from encoding import base64.*
from std import io.IOException

public class FTPHTTPClient <: FTPClient {
    private static let CRLF: Array<Byte> = b"\r\n";
    private let proxyHost: String
    private let proxyPort: UInt16
    private let proxyUsername: String
    private let proxyPassword: String
    private var tunnelHost: String // Save the host when setting up a tunnel (needed for EPSV)

    /**
     * Create an instance using the UTF-8 encoding, with no proxy credentials.
     *
     * @param proxyHost the hostname to use
     * @param proxyPort the port to use
     */
    init(proxyHost: String, proxyPort: UInt16) {
        this(proxyHost, proxyPort, String.empty, String.empty);
    }

    /**
     * Create an instance with the specified encoding
     *
     * @param proxyHost the hostname to use
     * @param proxyPort the port to use
     * @param proxyUser the user name for the proxy
     * @param proxyPass the password for the proxy
     * @param encoding  the encoding to use
     */
    init(proxyHost: String, proxyPort: UInt16, proxyUser: String, proxyPass: String) {
        this.proxyHost = proxyHost
        this.proxyPort = proxyPort
        this.proxyUsername = proxyUser
        this.proxyPassword = proxyPass
        //this.charset = encoding;
        this.tunnelHost = String.empty
    }

    /**
     * {@inheritDoc}
     *
     * @throws IllegalStateException if connection mode is not passive
     * @since 3.1
     */
    protected override func _openDataConnection_(command: String, arg: ?String): ?StreamingSocket {
        // Force local passive mode, active mode not supported by through proxy
        if (getDataConnectionMode() != PASSIVE_LOCAL_DATA_CONNECTION_MODE) {
            throw IllegalStateException("Only passive connection mode supported");
        }

        let isIPv6: Bool = super.remoteAddress.kind == SocketAddressKind.IPv6;
        var passiveHost: String

        let attemptEPSV: Bool = isUseEPSVwithIPv4() || isIPv6;
        if (attemptEPSV && epsv() == FTPReply.ENTERING_EPSV_MODE) {
            _parseExtendedPassiveModeReply(_replyLines[0]);
            passiveHost = this.tunnelHost
        } else {
            if (isIPv6) {
                return None; // Must use EPSV for IPV6
            }
            // If EPSV failed on IPV4, revert to PASV
            if (pasv() != FTPReply.ENTERING_PASSIVE_MODE) {
                return None;
            }
            _parsePassiveModeReply(_replyLines[0]);
            passiveHost = this.getPassiveHost()
        }

        let socket: StreamingSocket = _socketFactory_.createSocket(proxyHost, proxyPort);
        match (socket) {
            case s: TcpSocket => s.connect()
            case _ => ()
        }
        println(passiveHost)
        tunnelHandshake(passiveHost, this.getPassivePort(), socket);
        if (getRestartOffset() > 0 && !restart(getRestartOffset())) {
            socket.close();
            return None;
        }

        if (!FTPReply.isPositivePreliminary(sendCommand(command, arg))) {
            socket.close();
            return None;
        }

        return socket;
    }

    public override func connect(host: String, port: UInt16): Unit {
        _socket_ = _socketFactory_.createSocket(proxyHost, proxyPort)
        match (_socket_) {
            case Some(s: TcpSocket) => s.connect()
            case _ => ()
        }
        let socketIsReader: ?InputStream
        try {
            socketIsReader = tunnelHandshake(host, port, this._socket_.getOrThrow())
        } catch (e: Exception) {
            e.printStackTrace()
            let ioe: IOException = IOException("Could not connect to " + host + " using port " + port.toString());
            throw ioe;
        }
        super._connectAction_(socketIsReader);
    }

    private func tunnelHandshake(host: String, port: UInt16, socket: StreamingSocket): ?InputStream {
        let connectString: String = "CONNECT " + host + ":" + port.toString() + " HTTP/1.1";
        let hostString: String = "Host: " + host + ":" + port.toString();

        this.tunnelHost = host
        socket.write(connectString.toArray());
        socket.write(CRLF);
        socket.write(hostString.toArray());
        socket.write(CRLF);
        if (proxyUsername != String.empty && proxyPassword != String.empty) {
            let auth: String = proxyUsername + ":" + proxyPassword;
            let header: String = "Proxy-Authorization: Basic " + toBase64String((auth.toArray()));
            socket.write(header.toArray());
        }
        socket.write(CRLF);
        socket.flush()

        let response: ArrayList<String> = ArrayList<String>();
        let input = BufferedInputStream<StreamingSocket>(socket)

        while (true) {
            let sb = StringBuilder()
            let buf: Array<UInt8> = [0]
            while (input.read(buf) > 0) {
                if (buf[0] == b'\n') {
                    break
                }
                sb.append(Char(buf[0]))
            }
            let line = sb.toString().trimAsciiRight()
            if (line.isEmpty()) {
                break
            }
            response.append(line)
        }

        let size: Int64 = response.size;
        if (size == 0) {
            throw IOException("No response from proxy");
        }

        var code: String
        let resp: String = response.get(0).getOrThrow();
        if (!resp.startsWith("HTTP/") || resp.size < 12) {
            throw IOException("Invalid response from proxy: " + resp);
        }
        code = resp[9..12]

        if (!(code == "200")) {
            let msg: StringBuilder = StringBuilder();
            msg.append("HTTPTunnelConnector: connection failed\r\n");
            msg.append("Response received from the proxy:\r\n");
            for (line in response) {
                msg.append(line);
                msg.append("\r\n");
            }
            throw IOException(msg.toString());
        }
        return input
    }
}
