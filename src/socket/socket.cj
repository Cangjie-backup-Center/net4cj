package sftp.socket

import std.net.IPv4Address
import std.net.IPSocketAddress
import std.net.AddressFamily

public type SOCKET = UInt64

foreign {
    func socket(af: Int32, `type`: Int32, protocol: Int32): SOCKET

    func connect(s: SOCKET, addr: CPointer<Byte>, nameLen: Int32): Int32

    func shutdown(sock: SOCKET, how: Int32): Int32

    func htons(short: UInt16): UInt16

    @When[os == "Windows"]
    func closesocket(sock: SOCKET): Int32

    @When[os != "Windows"]
    func close(sock: SOCKET): Int32

    @When[os == "Windows"]
    func WSAStartup(wVersionRequired: UInt16, lpWSAData: CPointer<Byte>): Int32

    @When[os == "Windows"]
    func WSACleanup(): Int32
}

/**
 * windows socket 初始化
 */
@When[os == "Windows"]
public func startup(): Int32 {
    var data = VArray<Byte, $512>(repeat: 0)
    let rc = unsafe { WSAStartup(0x22, inout data) }
    return rc
}

@When[os != "Windows"]
public func startup(): Int32 {
    return 0
}

@When[os == "Windows"]
public func cleanup(): Unit {
    unsafe {
        WSACleanup()
    }
}

@When[os != "Windows"]
public func cleanup(): Unit {
}

/**
 * 连接底层socket
 * @param addr 目标地址
 * @return (socket: UInt64, retcode: Int32)，socket描述符和错误状态码
 */
public func connect(addr: IPSocketAddress): (socket: UInt64, retcode: Int32) {
    unsafe {
        let sock = socket(Int32(addr.family.value), 1, 0)
        if (sock == !0) {
            return (sock, -1)
        }
        let data = LibC.malloc<Byte>(count: addr.size)
        var ptr = CPointer<Byte>(data)
        for (b in addr.getAddressBytes()) {
            ptr.write(b)
            ptr = ptr + 1
        }
        let rc = connect(sock, data, Int32(addr.size))
        LibC.free(data)
        return (sock, rc)
    }
}

/**
 * 关闭socket读写
 * @param sock 要关闭的sock
 */
public func shutdown(sock: SOCKET): Unit {
    unsafe { shutdown(sock, 2) }
}

/**
 * 关闭socket，释放资源
 * @param sock 要关闭的sock
 */
@When[os == "Windows"]
public func closeSocket(sock: SOCKET): Unit {
    unsafe { closesocket(sock) }
}

/**
 * 关闭socket，释放资源
 * @param sock 要关闭的sock
 */
@When[os != "Windows"]
public func closeSocket(sock: SOCKET): Unit {
    unsafe { close(sock) }
}
