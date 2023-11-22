package hnu.commons.net

from std import socket.*
import hnu.commons.net.util.SocketFactory

public class DefalutSocketFactory <: SocketFactory {
    public static let DEFAULT = DefalutSocketFactory()

    public func createSocket(address: String, port: UInt16): StreamingSocket {
        return createSocket(SocketAddress(address, port))
    }

    public func createSocket(address: SocketAddress): StreamingSocket {
        return createSocket(address, localAddress: None)
    }

    public func createSocket(address: SocketAddress, localAddress!: Option<SocketAddress>): StreamingSocket {
        return TcpSocket(address, localAddress: localAddress)
    }
}
