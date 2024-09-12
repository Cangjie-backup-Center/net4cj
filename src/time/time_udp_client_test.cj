package commonsNet.time

import std.unittest.*
import std.unittest.testmacro.*
import std.socket.SocketAddress
import std.time.Duration

@Test
class TimeUdpClientTest {
    @TestCase
    public func testTimeUdp(): Unit {
        var testudp: TimeUDPClient = TimeUDPClient()
        testudp.setDefaultTimeout(Duration.second * 5)
        testudp.open()
        var remote = SocketAddress.resolve("time.nist.gov", 13)
        var getdata = testudp.getTime(remote.getOrThrow().hostAddress)
        var getdatetime = testudp.getDateTime(remote.getOrThrow().hostAddress)
        println("Udp time get time:\n" + getdata.toString())
        println("Udp time get DateTime:\n" + getdatetime.toString("www MMM dd HH:mm:ss z YYYY"))
        testudp.close()
    }
}
