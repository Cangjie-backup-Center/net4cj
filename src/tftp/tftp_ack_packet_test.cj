package commonsNet.tftp

import std.unittest.*
import std.unittest.testmacro.*
import std.net.*

@Test
class TFTPAckPacketTest {
    @TestCase
    public func testAckPacket(): Unit {
        var oriackpacket: TFTPAckPacket = TFTPAckPacket("192.168.234.142", 69, 1)
        @Assert(oriackpacket.getBlockNumber(),1)
        @Assert(oriackpacket.toString(),"192.168.234.142 69 4 ACK 1")
        oriackpacket.setBlockNumber(837643339)
        @Assert(oriackpacket.getBlockNumber(),837643339)

        var data: Array<Byte> = oriackpacket.newData()
        var newIPSocketAddress: IPSocketAddress = IPSocketAddress("192.168.234.12", 69)
        var newackpacket: TFTPAckPacket = TFTPAckPacket(data, newIPSocketAddress)
        @Assert(newackpacket.getBlockNumber(),27723)
        @Assert(newackpacket.toString(),"192.168.234.12 69 4 ACK 27723")
        @Assert(newackpacket.getPacketType(),4)

        //测试是否抛出异常
        // data[1]=1
        // var throwsackpacket:TFTPAckPacket=TFTPAckPacket(data,newIPSocketAddress)
    }
}
