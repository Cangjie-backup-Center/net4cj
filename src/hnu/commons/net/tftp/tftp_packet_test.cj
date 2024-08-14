package hnu.commons.net.tftp

from std import unittest.*
from std import unittest.testmacro.*

@Test
class TFTPPacketTest {
    @TestCase
    public func newTFTPPacketTest(): Unit {
        var readrequestpacket: TFTPReadRequestPacket = TFTPReadRequestPacket(
            "192.168.234.142",
            34,
            "testReadRequestPacket.txt",
            1
        )
        var newdata_readrequestpacket: Array<Byte> = readrequestpacket.newData()
        var testread: TFTPReadRequestPacket = (TFTPPacket.newTFTPPacket(newdata_readrequestpacket, "192.168.234.142", 34
        ) as TFTPReadRequestPacket).getOrThrow()
        @Assert(testread.toString(),"192.168.234.142 34 1 RRQ testReadRequestPacket.txt octet")

        var writerequestpacket: TFTPWriteRequestPacket = TFTPWriteRequestPacket(
            "192.168.234.142",
            34,
            "testWriteRequestPacket.txt",
            0
        )
        var newdata_writerequestpacket: Array<Byte> = writerequestpacket.newData()
        var testwrite: TFTPWriteRequestPacket = (TFTPPacket.newTFTPPacket(newdata_writerequestpacket, "192.168.234.142",
            34) as TFTPWriteRequestPacket).getOrThrow()
        @Assert(testwrite.toString(),"192.168.234.142 34 2 WRQ testWriteRequestPacket.txt netascii")

        var newdata_datapacket: Array<Byte> = [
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
        var testdata: TFTPDataPacket = (TFTPPacket.newTFTPPacket(newdata_datapacket, "192.168.234.142", 69) as TFTPDataPacket).
            getOrThrow()
        @Assert(testdata.toString(),"192.168.234.142 69 3 DATA 1 15")

        var ackpacket: TFTPAckPacket = TFTPAckPacket("192.168.234.142", 34, 1)
        var newdata_ackpacket: Array<Byte> = ackpacket.newData()
        var testack: TFTPAckPacket = (TFTPPacket.newTFTPPacket(newdata_ackpacket, "192.168.234.142", 34) as TFTPAckPacket).
            getOrThrow()
        @Assert(testack.toString(),"192.168.234.142 34 4 ACK 1")

        var errorpacket: TFTPErrorPacket = TFTPErrorPacket("192.168.234.142", 32, 5, "test error message")
        var newdata_errorpacket: Array<Byte> = errorpacket.newData()
        var testerror: TFTPErrorPacket = (TFTPPacket.newTFTPPacket(newdata_errorpacket, "192.168.234.142", 34) as TFTPErrorPacket).
            getOrThrow()
        @Assert(testerror.toString(),"192.168.234.142 34 5 ERR 5 test error message")
        
    }
}
