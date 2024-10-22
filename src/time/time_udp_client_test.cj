package commonsNet.time

import std.unittest.*
import std.unittest.testmacro.*
import std.net.IPSocketAddress

@Test
class TimeUdpClientTest {
    @TestCase
    public func testTimeUdp(): Unit {
        var testudp: TimeUDPClient = TimeUDPClient()
        testudp.setDefaultTimeout(Duration.second * 5)
        testudp.open()
        var getdata = testudp.getTime("127.0.0.1")
        var getdatetime = testudp.getDateTime("127.0.0.1")
        println("Udp time get time:\n" + getdata.toString())
        println("Udp time get DateTime:\n" + getdatetime.toString("www MMM dd HH:mm:ss z YYYY"))
        testudp.close()
    }
}
