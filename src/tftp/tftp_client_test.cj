package commonsNet.tftp

import std.unittest.*
import std.unittest.testmacro.*
import std.fs.File
import std.fs.OpenOption
import std.fs.Path
import std.random.Random

@Test
class TFTPClientTest {
    let ip = "127.0.0.1"
    let text = "./doc/user_manual.md"
    let photo = "./doc/readme-image/readme-icon-introduction.png"

    @TestCase
    public func testSendAndReceive(): Unit {
        let client = TFTPClient()
        client.open()
        client.setMaxTimeouts(6)
        @Assert(client.getMaxTimeouts(),6)

        let textName = "./tftp_test_" + Random().nextInt64().toString() + ".txt"
        let textFile = File(text, OpenOption.Open(true, false))

        client.sendFile(textName, TFTP.ASCII_MODE, textFile, ip)
        textFile.close()
        @Assert(client.getTotalBytesSent() > 0)

        let photoName = "./tftp_test_" + Random().nextInt64().toString() + ".png"
        let photoFile = File(photo, OpenOption.Open(true, false))

        client.sendFile(photoName, TFTP.BINARY_MODE, photoFile, ip)
        photoFile.close()
        @Assert(client.getTotalBytesSent() > 0)

        let textLocal = File(textName, OpenOption.Create(true))
        let receivenumber1 = client.receiveFile(textName, TFTP.ASCII_MODE, textLocal, ip)
        textLocal.close()
        @Assert(client.getTotalBytesReceived(), receivenumber1)

        let photoLocal = File(photoName, OpenOption.Create(true))
        let receivenumber2 = client.receiveFile(photoName, TFTP.BINARY_MODE, photoLocal, ip)
        photoLocal.close()
        @Assert(client.getTotalBytesReceived(), receivenumber2)
        
        File.delete(textName)
        File.delete(photoName)
        client.close()
    }
}
