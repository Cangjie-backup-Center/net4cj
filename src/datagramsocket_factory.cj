package commonsNet

import std.socket.UdpSocket
import std.socket.SocketAddress

public interface DatagramSocketFactory {
    func createDatagramSocket(): UdpSocket

    func createDatagramSocket(port: UInt16): UdpSocket

    func createDatagramSocket(socketaddress!: SocketAddress): UdpSocket
}
