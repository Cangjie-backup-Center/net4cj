package commonsNet

import std.socket.UdpSocket
import std.socket.SocketAddress

public class DefaultDatagramSocketFactory <: DatagramSocketFactory {
    public static let DEFAULT = DefaultDatagramSocketFactory()

    public override func createDatagramSocket(): UdpSocket {
        return UdpSocket(bindAt: 0)
    }

    public override func createDatagramSocket(port: UInt16): UdpSocket {
        return UdpSocket(bindAt: port)
    }

    public override func createDatagramSocket(socketaddress!: SocketAddress): UdpSocket {
        return UdpSocket(bindAt: socketaddress)
    }
}
