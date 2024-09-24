package commonsNet.tftp

import std.unittest.*
import std.unittest.testmacro.*
import std.net.IPSocketAddress

@Test
class TFTPRequestPacketTest {
    @TestCase
    public func testReadRequestPacket(): Unit {
        var readrequestpacket: TFTPReadRequestPacket = TFTPReadRequestPacket(
            "192.168.234.142",
            34,
            "testReadRequestPacket.txt",
            1
        )
        @Assert(readrequestpacket.getFilename(),"testReadRequestPacket.txt")
        @Assert(readrequestpacket.getMode(),1)

        @Assert(readrequestpacket.toString(),"192.168.234.142 34 1 RRQ testReadRequestPacket.txt octet")
        @Assert(readrequestpacket.getPacketType(),1)

        var newdata: Array<Byte> = readrequestpacket.newData()
        var newsocket: IPSocketAddress = IPSocketAddress("192.168.234.142", 34)
        var newreadrequest: TFTPReadRequestPacket = TFTPReadRequestPacket(newdata, newsocket)
        @Assert(newreadrequest.getFilename(),"testReadRequestPacket.txt")
        @Assert(newreadrequest.getMode(),1)
        @Assert(newreadrequest.toString(),"192.168.234.142 34 1 RRQ testReadRequestPacket.txt octet")

        //测试正确抛出异常
        //  newdata[1] = 9
        //  var newreadrequest1: TFTPReadRequestPacket = TFTPReadRequestPacket(newdata, newsocket)
        // newdata[1] = 1
        // var newdata1: Array<Byte> = newdata.slice(0, newreadrequest.getFilename().size)
        // var newreadrequest2: TFTPReadRequestPacket = TFTPReadRequestPacket(newdata1, newsocket)

        // var newdata2: Array<Byte> = newdata.slice(0, newdata.size - 3)
        // var newreadrequest3: TFTPReadRequestPacket = TFTPReadRequestPacket(newdata2, newsocket)
    }


     @TestCase
    public func testWriteRequestPacket(): Unit {
        var writerequestpacket: TFTPWriteRequestPacket = TFTPWriteRequestPacket(
            "192.168.234.142",
            34,
            "testWriteRequestPacket.txt",
            0
        )
        @Assert(writerequestpacket.getFilename(),"testWriteRequestPacket.txt")
        @Assert(writerequestpacket.getMode(),0)

        @Assert(writerequestpacket.toString(),"192.168.234.142 34 2 WRQ testWriteRequestPacket.txt netascii")
        @Assert(writerequestpacket.getPacketType(),2)

        var newdata: Array<Byte> = writerequestpacket.newData()
        var newsocket: IPSocketAddress = IPSocketAddress("192.168.234.142", 34)
        var newreadrequest: TFTPWriteRequestPacket = TFTPWriteRequestPacket(newdata, newsocket)
        @Assert(newreadrequest.getFilename(),"testWriteRequestPacket.txt")
        @Assert(newreadrequest.getMode(),0)
        @Assert(newreadrequest.toString(),"192.168.234.142 34 2 WRQ testWriteRequestPacket.txt netascii")

    }
}
