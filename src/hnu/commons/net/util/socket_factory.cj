package hnu.commons.net.util

from std import socket.*

public abstract class SocketFactory {
    public func createSocket(address: String, port: UInt16): TcpSocket

    public func createSocket(address: SocketAddress): TcpSocket

    public func createSocket(address: SocketAddress, localAddress!: Option<SocketAddress>): TcpSocket
}
