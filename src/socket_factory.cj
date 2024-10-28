package commonsNet

import std.net.ServerSocket
import std.net.StreamingSocket
import std.net.IPSocketAddress
import std.net.TcpSocket
import std.net.TcpServerSocket
import std.net.SocketAddress

public abstract class SocketFactory {
    public func createSocket(address: String, port: UInt16): TcpSocket
    public func createSocket(address: SocketAddress): TcpSocket
    public func createSocket(address: SocketAddress, localAddress!: Option<SocketAddress>): TcpSocket
}

public class DefalutSocketFactory <: SocketFactory {
    public func createSocket(address: String, port: UInt16): TcpSocket {
        return createSocket(IPSocketAddress(address, port))
    }
    public func createSocket(address: SocketAddress): TcpSocket {
        return createSocket(address, localAddress: None)
    }
    public func createSocket(address: SocketAddress, localAddress!: Option<SocketAddress>): TcpSocket {
        let socket = TcpSocket(address, localAddress: localAddress)
        return socket
    }
}

public abstract class ServerSocketFactory {
    public func createServerSocket(): TcpServerSocket
    public func createServerSocket(port: UInt16): TcpServerSocket
    public func createServerSocket(address: SocketAddress): TcpServerSocket
}

class DefalutServerSocketFacotry <: ServerSocketFactory {
    public func createServerSocket(): TcpServerSocket {
        return TcpServerSocket(bindAt: 0)
    }
    public func createServerSocket(port: UInt16): TcpServerSocket {
        return TcpServerSocket(bindAt: port)
    }
    public func createServerSocket(address: SocketAddress): TcpServerSocket {
        return TcpServerSocket(bindAt: address)
    }
}

public let DEFAULT_SOCKET_FACTORY: SocketFactory = DefalutSocketFactory()
public let DEFAULT_SERVER_SOCKET_FACTORY: ServerSocketFactory = DefalutServerSocketFacotry()
