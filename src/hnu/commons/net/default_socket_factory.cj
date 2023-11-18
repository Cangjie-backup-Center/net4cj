package hnu.commons.net

from std import socket.*
import hnu.commons.net.util.SocketFactory

public class DefalutSocketFactory <: SocketFactory {
    public func createSocket(address: String, port: UInt16): TcpSocket {
        return createSocket(SocketAddress(address, port))
    }

    public func createSocket(address: SocketAddress): TcpSocket {
        return createSocket(address, localAddress: None)
    }

    public func createSocket(address: SocketAddress, localAddress!: Option<SocketAddress>): TcpSocket {
        return TcpSocket(address, localAddress: localAddress)
    }
}
