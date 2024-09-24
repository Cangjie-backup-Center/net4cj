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
        var getdata = testudp.getTime("time.nist.gov")
        var getdatetime = testudp.getDateTime("time.nist.gov")
        println("Udp time get time:\n" + getdata.toString())
        println("Udp time get DateTime:\n" + getdatetime.toString("www MMM dd HH:mm:ss z YYYY"))
        testudp.close()
    }
}
