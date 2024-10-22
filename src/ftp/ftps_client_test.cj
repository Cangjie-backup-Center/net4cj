package commonsNet.ftp

import commonsNet.PrintCommandListener
import std.fs.*
import net.tls.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
class FTPSClientTest {
    @TestCase
    public func testftpsImplicit(): Unit {
        var ftp = FTPSClient(true)
        ftp.addProtocolCommandListener(PrintCommandListener())
        ftp.setVerifyMode(TrustAll)
        ftp.connect("127.0.0.1", 990)
        ftp.execPBSZ(0)
        ftp.execPROT(prot: "P")
        @Assert(ftp.login("anonymous", ""))
        @Assert(ftp.storeFile("/upload/license.txt",File.openRead("./LICENSE")))
        @Assert(ftp.deleteFile("/upload/license.txt"))
        ftp.disconnect()
    }

    @TestCase
    public func testftpsExplicit(): Unit {
        var ftp = FTPSClient()
        ftp.addProtocolCommandListener(PrintCommandListener())
        ftp.setVerifyMode(TrustAll)
        ftp.connect("127.0.0.1", 21)
        ftp.execPBSZ(0)
        ftp.execPROT(prot: "P")
        @Assert(ftp.login("anonymous", ""))
        @Assert( ftp.storeFile("/upload/license.txt",File.openRead("./LICENSE")))
        @Assert(ftp.deleteFile("/upload/license.txt"))
        @Assert(ftp.parseADATReply("ADAT=MQ==").getOrThrow(), "1".toArray()) // "MQ==" 的 Base64 编码是 "1" 
        ftp.parsePBSZ(0)
        var data: ?Array<Byte> = [1, 2, 3]
        ftp.execENC(data)
        ftp.execADAT(data)
        ftp.execCONF(data)
        ftp.execMIC(data)
        ftp.execCCC()
        ftp.disconnect()
    }
}
