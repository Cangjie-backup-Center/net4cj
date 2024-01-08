package hnu.commons.net.ftp

from std import socket.StreamingSocket
from std import socket.ServerSocket
from std import socket.TcpServerSocket
from std import socket.TcpSocket
from std import regex.Regex
from std import convert.Parsable
from std import io.StringReader

public class FTPClient <: FTP {
    private static let PARMS_PAT = Regex("(\\d{1,3},\\d{1,3},\\d{1,3},\\d{1,3}),(\\d{1,3}),(\\d{1,3})")

    private var dataConnectionMode: DataConnectionMode
    private var passiveHost = ""
    private var passivePort: UInt16 = 0

    public init() {
        dataConnectionMode = PassiveLocal
    }

    public func login(username: String, password: String): Bool {
        user(username)

        if (FTPReply.isPositiveCompletion(_replyCode)) {
            return true
        }

        if (!FTPReply.isPositiveIntermediate(_replyCode)) {
            return false
        }

        return FTPReply.isPositiveCompletion(pass(password))
    }

    public func listFiles() {
        if (let Some(socket) <- _openDataConnection_(FTPCmd.LIST,"")) {
            let reader = StringReader<StreamingSocket>(socket)
            println(reader.readln().getOrDefault({=>""}))
        }
    }

    protected func _parsePassiveModeReply(reply: String) {
        let m = PARMS_PAT.matcher(reply)

        if (let Some(data) <- m.find()) {
            let h = data.matchStr(1)

            let pasvHost = if (h == "0.0.0.0") {
                _socket_.getOrThrow().remoteAddress.hostAddress
            } else {
                h.replace(",", ".")
            }

            var pasvPort: UInt16 = 0
            try {
                let oct1 = UInt16.parse(data.matchStr(2))
                let oct2 = UInt16.parse(data.matchStr(3))
                pasvPort = oct1 << 8 | oct2
            } catch (e: IllegalArgumentException) {
                throw MalformedServerReplyException("Could not parse passive host information.\nServer Reply: ${reply}")
            }

            this.passiveHost = pasvHost
            this.passivePort = pasvPort
        } else {
            throw MalformedServerReplyException("Could not parse passive host information.\nServer Reply: ${reply}")
        }
    }

    protected func _openDataConnection_(command: String, arg: String): ?StreamingSocket {
        var socket: ?StreamingSocket = None
        match (dataConnectionMode) {
            case ActiveLocal => 
                try (server = TcpServerSocket(bindAt: 0)) { // TODO 解构server socket的创建
                    if (!FTPReply.isPositivePreliminary(sendCommand(command, arg))) {
                        return None
                    }
                    // TODO 参数验证和设置
                    socket = server.accept()
                }
            case PassiveLocal =>
                if (pasv() != FTPReply.ENTERING_PASSIVE_MODE) {
                    return None
                }
                _parsePassiveModeReply(_replyLines.get(0).getOrThrow())
                socket = super._socketFactory_.createSocket(SocketAddress(passiveHost, passivePort))
                (socket.getOrThrow() as TcpSocket).getOrThrow().connect()

                if (!FTPReply.isPositivePreliminary(sendCommand(command, arg))) {
                    socket.getOrThrow().close();
                    return None
                }
            
            case _ => return None
        }

        return socket
    }
}

enum DataConnectionMode {
    | ActiveLocal
    | ActiveRemote
    | PassiveLocal
    | PassiveRemote
}
