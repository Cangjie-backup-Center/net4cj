package commonsNet.ftp

import std.unittest.*
import std.unittest.testmacro.*
import std.fs.File

@Test
class FTPHTTPClientTest {
    @TestCase
    public func test() {
        let client = FTPHTTPClient("127.0.0.1", 7897)
        client.connect("127.0.0.1")
        // client.createCommandSupport()
        // client.addProtocolCommandListener(MyListener())
        client.enterLocalPassiveMode()
        client.setIpAddressFromPasvResponse(true)
        client.setPassiveNatWorkaroundStrategy(None)
        @Assert(client.login("Anonymous", ""))
        @Assert(client.storeFile("/upload/license.txt", File.openRead("./LICENSE")))
        @Assert(client.deleteFile("/upload/license.txt"))
        client.disconnect()
    }
}
