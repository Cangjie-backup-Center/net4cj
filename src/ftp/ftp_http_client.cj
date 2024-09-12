package commonsNet.ftp

import encoding.base64.*
import std.io.IOException
import std.collection.ArrayList
import std.socket.StreamingSocket
import std.socket.TcpSocket
import std.socket.SocketAddress
import std.socket.SocketAddressKind
import std.io.StringReader

/**
 * 通过HTTP代理连接进行隧道传输实现FTP客户端。
 */
public class FTPHTTPClient <: FTPClient {
    /**使用的换行符。*/
    private static let CRLF: Array<Byte> = "\r\n".toArray();
    /**HTTP代理主机名。*/
    private let proxyHost: String
    /**HTTP代理端口号。*/
    private let proxyPort: UInt16
    /**HTTP代理用户名。*/
    private let proxyUsername: String
    /**HTTP代理密码。*/
    private let proxyPassword: String
    /**在建立隧道时保存的主机名（用于 EPSV ）。*/
    private var tunnelHost: String // Save the host when setting up a tunnel (needed for EPSV)

    /**
     * 构造一个 FTPHTTPClient 对象的实例。
     *
     * @param proxyHost 要使用的代理主机名
     * @param proxyPort 要使用的代理端口
     */
    init(proxyHost: String, proxyPort: UInt16) {
        this(proxyHost, proxyPort, String.empty, String.empty);
    }

    /**
     * 构造一个 FTPHTTPClient 对象的实例。
     *
     * @param proxyHost 要使用的代理主机名
     * @param proxyPort 要使用的代理端口
     * @param proxyUser 要使用的代理用户名
     * @param proxyPass 要使用的代理密码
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
     * 与FTP服务器建立数据连接，如果成功则返回一个用于连接的 Socket 。
     *
     * @param command 要发送的 FTP 命令的文本表示形式
     * @param arg     FTP 命令的参数。如果此参数设置为 None ，则命令不带参数发送。
     *
     * @return 对应于建立的数据连接的 Socket 。如果在建立和初始化连接的过程中报告了 FTP 协议错误，则返回 None 。
     *
     * @throws IllegalStateException 使用的模式不是被动模式
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     * @throws IOException  如果在向服务器发送命令或从服务器接收回复时发生 I/O 错误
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

    /**
     * 使用代理与 FTP 服务器创建控制连接。
     *
     * @param host 目标主机名
     * @param port 目标端口
     *
     * @throws IOException 隧道建立失败或代理响应无效
     */
    public override func connect(host: String, port: UInt16): Unit {
        _socket_ = _socketFactory_.createSocket(proxyHost, proxyPort)
        match (_socket_) {
            case Some(s: TcpSocket) => s.connect()
            case _ => ()
        }

        if (let Some(socketIsReader) <- tunnelHandshake(host, port, this._socket_.getOrThrow())) {
            super._connectAction_(socketIsReader)
        } else {
            throw IOException("Could not connect to " + host + " using port " + port.toString())
        }
    }

    /**
     * 执行与代理的隧道握手过程。
     *
     * @param host 目标主机名
     * @param port 目标端口
     *
     * @return 从代理读取的数据流
     *
     * @throws IOException 隧道建立失败或代理响应无效
     */
    private func tunnelHandshake(host: String, port: UInt16, socket: StreamingSocket): ?StringReader<StreamingSocket> {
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
        let input = StringReader(socket)

        while (true) {
            if (let Some(line) <- input.readln()) {
                let ln = line.trimAsciiRight()
                if (ln.isEmpty()) {
                    break
                }
                response.append(ln)
            }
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
