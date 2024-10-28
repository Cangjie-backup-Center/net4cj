package commonsNet.chargen

import std.unittest.*
import std.unittest.testmacro.*
import std.io.StringReader
import std.net.IPSocketAddress

@Test
class CharGenClientTest {
    @TestCase
    public func testTcp(): Unit {
        let client = CharGenTCPClient()
        client.connect("127.0.0.1")
        let line = StringReader(client.getInputStream()).readln()
        @Assert(line.isSome())
        client.disconnect()
    }

    @TestCase
    public func testUdp(): Unit {
        let client = CharGenUDPClient()
        client.setDefaultTimeout(Duration.second * 5)
        client.open()
        client.send("127.0.0.1")
        let data = client.receive()
        @Assert(!data.isEmpty())
        client.close()
    }
}
