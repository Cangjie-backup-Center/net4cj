package hnu.commons.net

from std import socket.*;   

public interface DatagramSocketFactory {
    func createDatagramSocket() : UdpSocket

    func createDatagramSocket(port:UInt16) : UdpSocket

    func createDatagramSocket(socketaddress!: SocketAddress) : UdpSocket
}
