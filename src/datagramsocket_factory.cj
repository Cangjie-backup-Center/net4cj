package commonsNet

import std.net.UdpSocket
import std.net.IPSocketAddress

public interface DatagramSocketFactory {
    func createDatagramSocket(): UdpSocket

    func createDatagramSocket(port: UInt16): UdpSocket

    func createDatagramSocket(IPSocketAddress!: IPSocketAddress): UdpSocket
}
