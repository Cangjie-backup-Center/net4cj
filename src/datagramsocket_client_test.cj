package commonsNet

import std.unittest.*
import std.unittest.testmacro.*
import std.net.IPSocketAddress

private class DatagramSocketClientImpl <: DatagramSocketClient {}

@Test
class DatagramSocketClientTest {
    @TestCase
    func test() {
        let c1 = DatagramSocketClientImpl()
        let c2 = DatagramSocketClientImpl()
        c1.setDefaultTimeout(3000)
        c2.setDefaultTimeout(c1.getDefaultTimeout())
        let port = 33312u16
        c1.open(port)
        c2.open()

        let data: Array<Byte> = [1, 2, 3]
        c2.checkOpen().sendTo(IPSocketAddress("127.0.0.1", c1.getLocalPort()), data)
        var buf: Array<Byte> = [0, 0, 0]
        c1.checkOpen().receiveFrom(buf)

        c1.close()
        c2.close()
        @Assert(buf,data)
    }
}
