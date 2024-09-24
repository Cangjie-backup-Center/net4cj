package commonsNet

import std.net.ServerSocket
import std.net.StreamingSocket
import std.net.IPSocketAddress
import std.net.TcpSocket
import std.net.TcpServerSocket
import std.net.SocketAddress

public abstract class SocketFactory {
    public func createSocket(address: String, port: UInt16): StreamingSocket
    public func createSocket(address: SocketAddress): StreamingSocket
    public func createSocket(address: SocketAddress, localAddress!: Option<SocketAddress>): StreamingSocket
}

public class DefalutSocketFactory <: SocketFactory {
    public func createSocket(address: String, port: UInt16): StreamingSocket {
        return createSocket(IPSocketAddress(address, port))
    }
    public func createSocket(address: SocketAddress): StreamingSocket {
        return createSocket(address, localAddress: None)
    }
    public func createSocket(address: SocketAddress, localAddress!: Option<SocketAddress>): StreamingSocket {
        let socket = TcpSocket(address, localAddress: localAddress)
        return socket
    }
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

public let DEFAULT_SOCKET_FACTORY: SocketFactory = DefalutSocketFactory()
public let DEFAULT_SERVER_SOCKET_FACTORY: ServerSocketFactory = DefalutServerSocketFacotry()
