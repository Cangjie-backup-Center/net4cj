package commonsNet.daytime

import std.time.*
import std.socket.*
import std.unittest.*
import std.unittest.testmacro.*

//将 echo 和 discard 一起测试
@Test
class DaytimeClientTest {
    @TestCase
    public func testDaytimeTcp(): Unit {
        var testdaytimetcp: DaytimeTCPClient = DaytimeTCPClient()
        var remote = SocketAddress.resolve("time.nist.gov", 13)
        testdaytimetcp.connect(remote.getOrThrow().hostAddress)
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
        //var remote=SocketAddress.resolve("edu.ntp.org.cn", 13)
        var getdata = testudp.getTime("127.0.0.1")
        println("Udp Daytime get time:\n" + getdata)
        testudp.close()
    }
}
