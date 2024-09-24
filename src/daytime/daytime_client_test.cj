package commonsNet.daytime

import std.time.*
import std.net.*
import std.unittest.*
import std.unittest.testmacro.*

//将 echo 和 discard 一起测试
@Test
class DaytimeClientTest {
    @TestCase
    public func testDaytimeTcp(): Unit {
        var testdaytimetcp: DaytimeTCPClient = DaytimeTCPClient()
        testdaytimetcp.connect("time.nist.gov")
        var tcptime = testdaytimetcp.getTime()
        println("Tcp Daytime get time:\n" + tcptime)
        testdaytimetcp.disconnect()

        //time.nist.gov
    }

    @TestCase
    public func testDaytimeUdp(): Unit {
        var testudp: DaytimeUDPClient = DaytimeUDPClient()
        testudp.setDefaultTimeout(Duration.second * 5)
        testudp.open()
        var getdata = testudp.getTime("127.0.0.1")
        println("Udp Daytime get time:\n" + getdata)
        testudp.close()
    }
}
