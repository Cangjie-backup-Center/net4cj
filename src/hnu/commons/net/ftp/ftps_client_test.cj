package hnu.commons.net.ftp

from std import fs.*
from net import tls.*
from std import unittest.*
from std import unittest.testmacro.*

@Test
class FTPSClientTest {
    @TestCase
    public func testftpsImplicit():Unit {
        var ftp = FTPSClient(true)
        // ftp.createCommandSupport()
        // ftp.addProtocolCommandListener(MyListener())
        ftp.setVerifyMode(TrustAll)
        ftp.connect(ip, 990)
        ftp.execPBSZ(0)
        ftp.execPROT(prot: "P")
        @Assert(ftp.login("anonymous", ""))
        ftp.storeFile("/word.txt",File.openRead(path + "/123.txt"))
        @Assert(ftp.deleteFile("/word.txt"))
        ftp.disconnect()
    }

    @TestCase
    public func testftpsExplicit():Unit {
        var ftp = FTPSClient()
        // ftp.createCommandSupport()
        // ftp.addProtocolCommandListener(MyListener())
        ftp.setVerifyMode(TrustAll)
        ftp.connect(ip, 21)
        ftp.execPBSZ(0)
        ftp.execPROT(prot: "P")
        @Assert(ftp.login("anonymous", ""))
        ftp.storeFile("/word.txt",File.openRead(path + "/123.txt"))
        @Assert(ftp.deleteFile("/word.txt"))
        @Assert(ftp.parseADATReply("ADAT=MQ==").getOrThrow(), b"1")   // "MQ==" 的 Base64 编码是 "1" 
        ftp.parsePBSZ(0)
        var data: ?Array<Byte> = [1,2,3]
        ftp.execENC(data)
        ftp.execADAT(data)
        ftp.execCONF(data)
        ftp.execMIC(data)
        ftp.execCCC()
        ftp.disconnect()
    }
    
}