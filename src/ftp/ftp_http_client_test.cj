package commonsNet.ftp

import std.unittest.*
import std.unittest.testmacro.*
import std.fs.File

@Test
class FTPHTTPClientTest {
    @TestCase
    public func test() {
        let client = FTPHTTPClient("192.168.3.37", 7897)
        client.connect("192.168.3.8")
        // client.createCommandSupport()
        // client.addProtocolCommandListener(MyListener())
        client.enterLocalPassiveMode()
        client.setIpAddressFromPasvResponse(true)
        client.setPassiveNatWorkaroundStrategy(None)
        @Assert(client.login("Anonymous", ""))
        client.storeFile("/word.txt", File.openRead(path + "/123.txt"))
        @Assert(client.deleteFile("/word.txt"))
        client.disconnect()
    }
}
