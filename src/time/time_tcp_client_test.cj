package commonsNet.time

import std.unittest.*
import std.unittest.testmacro.*
import std.socket.SocketAddress

@Test
class TimeTcpClientTest {
    @TestCase
    public func testTimeTcp(): Unit {
        var testTimetcp: TimeTCPClient = TimeTCPClient()
        var remote = SocketAddress.resolve("time.nist.gov", 13)
        testTimetcp.connect(remote.getOrThrow().hostAddress)
        var tcpdatetime = testTimetcp.getDateTime()
        var tcptime = testTimetcp.getTime()

        println("Tcp time get time:\n" + tcptime.toString())
        println("Tcp time get DateTime:\n" + tcpdatetime.toString("www MMM dd HH:mm:ss z YYYY"))
        //@Assert(tcpdatetime.toString("www MMM dd HH:mm:ss z YYYY"),DateTime.nowUTC().inLocal().toString("www MMM dd HH:mm:ss z YYYY"))
        testTimetcp.disconnect()
    }
}
