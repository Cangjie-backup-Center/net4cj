package commonsNet.discard

import std.unittest.*
import std.unittest.testmacro.*

@Test
class DiscardClientTest {
    @TestCase
    public func testdiscardUdpsend(): Unit {
        var testdiscard: DiscardUDPClient = DiscardUDPClient()
        testdiscard.setDefaultTimeout(Duration.second * 5)
        testdiscard.open()
        var senddata: Array<Byte> = "test udp discard send".toArray()
        testdiscard.send(senddata, "127.0.0.1")
        //查看服务器端接受数据
        testdiscard.close()
    }

    
    @TestCase
    public func testDiscardTcp(): Unit {
        let client = DiscardTCPClient()
        client.connect("127.0.0.1")
        client.getOutputStream().write("discard test".toArray())
        //查看服务器端接受数据
        client.disconnect()
    }
}
