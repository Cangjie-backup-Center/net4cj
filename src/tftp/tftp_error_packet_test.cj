package commonsNet.tftp

import std.unittest.*
import std.unittest.testmacro.*
import std.net.IPSocketAddress

@Test
class TFTPErrorPacketTest {
    @TestCase
    public func testErrorPacket(): Unit {
        var errorpacket: TFTPErrorPacket = TFTPErrorPacket("192.168.234.142", 32, 5, "test error message")
        @Assert(errorpacket.getError(),5)
        @Assert(errorpacket.getMessage(),"test error message")
        @Assert(errorpacket.toString(),"192.168.234.142 32 5 ERR 5 test error message")
        @Assert(errorpacket.getPacketType(),5)

        var newSocket: IPSocketAddress = IPSocketAddress("192.168.234.142", 32)
        var newdata0: Array<Byte> = errorpacket.newData()
        var newpacket: TFTPErrorPacket = TFTPErrorPacket(newdata0, newSocket)
        @Assert(newpacket.getAddress(),"192.168.234.142")
        @Assert(newpacket.getPort(),32)
        @Assert(errorpacket.getError(),5)
        @Assert(errorpacket.getMessage(),"test error message")
        @Assert(errorpacket.toString(),"192.168.234.142 32 5 ERR 5 test error message")
        @Assert(errorpacket.getPacketType(),5)

        newpacket.setAddress("192.168.234.3")
        newpacket.setPort(8)
        @Assert(newpacket.getAddress(),"192.168.234.3")
        @Assert(newpacket.getPort(),8)

        // //测试是否抛出对应异常
        // newdata0[1]=7
        // var newpacket1: TFTPErrorPacket = TFTPErrorPacket(newdata0, newSocket)
        // newdata0[1]=5
        // var newdata1:Array<Byte>=newdata0.slice(0,4)
        // var newpacket2: TFTPErrorPacket = TFTPErrorPacket(newdata1, newSocket)
    }
}
