package commonsNet

import std.net.UdpSocket
import std.net.IPSocketAddress

public class DefaultDatagramSocketFactory <: DatagramSocketFactory {
    public static let DEFAULT = DefaultDatagramSocketFactory()

    public override func createDatagramSocket(): UdpSocket {
        return UdpSocket(bindAt: 0)
    }

    public override func createDatagramSocket(port: UInt16): UdpSocket {
        return UdpSocket(bindAt: port)
    }

    public override func createDatagramSocket(IPSocketAddress!: IPSocketAddress): UdpSocket {
        return UdpSocket(bindAt: IPSocketAddress)
    }
}
