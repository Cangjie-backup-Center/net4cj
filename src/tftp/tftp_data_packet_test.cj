package commonsNet.tftp

import std.unittest.*
import std.unittest.testmacro.*
import std.net.IPSocketAddress

@Test
class TFTPDataPacketTest {
    @TestCase
    public func testdataPacket(): Unit {
        var tftpData: Array<Byte> = [
            0x00,
            0x03,
            0x00,
            0x01,
            0x48,
            0x65,
            0x6C,
            0x6C,
            0x6F,
            0x2C,
            0x20,
            0x77,
            0x6F,
            0x72,
            0x6C,
            0x64,
            0x21,
            0x00,
            0x00
        ]

        var testdataPacket: TFTPDataPacket = TFTPDataPacket("192.168.234.142", 69, 1, tftpData)

        @Assert(testdataPacket.toString(),"192.168.234.142 69 3 DATA 1 19")
        @Assert(testdataPacket.getDataLength(),19)
        @Assert(testdataPacket.getData().toString(),"[0, 3, 0, 1, 72, 101, 108, 108, 111, 44, 32, 119, 111, 114, 108, 100, 33, 0, 0]")
        @Assert(testdataPacket.getDataOffset(),0)
        @Assert(testdataPacket.getBlockNumber(),1)
        @Assert(testdataPacket.getPacketType(),3)

        testdataPacket.setBlockNumber(-877876623)
        @Assert(testdataPacket.getBlockNumber(),-877876623)

        var byteArray: Array<Byte> = Array<Byte>(600, repeat: 0)
        for (i in 0..600) {
            byteArray[i] = UInt8(i % 256)
        }
        byteArray[0] = 0
        byteArray[1] = UInt8(testdataPacket.getPacketType())
        byteArray[2] = UInt8((testdataPacket.getBlockNumber() & 0xffff) >> 8)
        byteArray[3] = UInt8(testdataPacket.getBlockNumber() & 0xff)

        testdataPacket.setData(byteArray, 4, byteArray.size)
        @Assert(testdataPacket.getData()[516],4)

        var newdata: Array<Byte> = testdataPacket.newData()
        var datasocket: IPSocketAddress = IPSocketAddress("192.168.234.142", 69)
        var newdataPacket: TFTPDataPacket = TFTPDataPacket(newdata, datasocket)

        @Assert(newdataPacket.toString(),"192.168.234.142 69 3 DATA 43633 512")
        @Assert(newdataPacket.getDataLength(),512)
        @Assert(newdataPacket.getData(),testdataPacket.getData().slice(0,516))
        @Assert(newdataPacket.getDataOffset(),4)
        @Assert(newdataPacket.getBlockNumber(),43633)
        @Assert(newdataPacket.getPacketType(),3)
    }
}
