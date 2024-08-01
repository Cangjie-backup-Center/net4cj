package hnu.commons.net.ntp

from std import unittest.*
from std import unittest.testmacro.*

@Test
class NTPUDPClientTest {
    @TestCase
    public func testgetTime(): Unit {
        var ntpclient:NTPUDPClient=NTPUDPClient()
        var time:TimeInfo=ntpclient.getTime("192.168.3.122")
        var returntime:String=(DateTime.fromUnixTimeStamp(Duration.millisecond * time.getReturnTime())+(DateTime.now()-DateTime.nowUTC())).toString("www, MMM dd YYYY HH:mm:ss.S")
        println("ReturnTime="+returntime)
        @Assert(time.getlocalAddress().getOrThrow().hostAddress,"192.168.234.142")
        println("real localAddress="+ntpclient.getLocalAddress().toString())
        @Assert(time.getremoteAddress().getOrThrow().hostAddress,"192.168.3.122")
    }
}
