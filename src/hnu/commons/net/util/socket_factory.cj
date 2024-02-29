package hnu.commons.net.util

from std import socket.*

public abstract class SocketFactory {
    public func createSocket(address: String, port: UInt16): StreamingSocket

    public func createSocket(address: SocketAddress): StreamingSocket

    public func createSocket(address: SocketAddress, localAddress!: Option<SocketAddress>): StreamingSocket
}

public abstract class ServerSocketFactory {
    public func createServerSocket(): ServerSocket
    public func createServerSocket(port: UInt16): ServerSocket
    public func createServerSocket(address: SocketAddress): ServerSocket
}

class DefalutServerSocketFacotry <: ServerSocketFactory {
    public func createServerSocket(): ServerSocket {
        return TcpServerSocket(bindAt: 0)
    }
    public func createServerSocket(port: UInt16): ServerSocket {
        return TcpServerSocket(bindAt: port)
    }
    public func createServerSocket(address: SocketAddress): ServerSocket {
        return TcpServerSocket(bindAt: address)
    }
}

public let DEFAULT_SERVER_SOCKET_FACTORY: ServerSocketFactory = DefalutServerSocketFacotry()
