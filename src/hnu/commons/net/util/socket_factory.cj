package hnu.commons.net.util

from std import socket.*

public abstract class SocketFactory {
    public func createSocket(address: String, port: UInt16): StreamingSocket

    public func createSocket(address: SocketAddress): StreamingSocket

    public func createSocket(address: SocketAddress, localAddress!: Option<SocketAddress>): StreamingSocket
}
