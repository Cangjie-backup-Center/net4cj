package hnu.commons.net.tftp

from std import unittest.*
from std import unittest.testmacro.*
from std import fs.File
from std import fs.OpenOption
from std import fs.Path

let ip = "192.168.3.8"

@Test
class TFTPClientTest {
    @TestCase
    public func testreceive(): Unit {
        var filepath: Path = Path("./test/server1.txt")
        if (File.exists(filepath)) {
            File.delete(filepath)
        }

        var photopath: Path = Path("./test/photo1.jpg")
        if (File.exists(photopath)) {
            File.delete(photopath)
        }

        var receivefile: File = File(filepath, OpenOption.Create(true))
        var receivephpto: File = File(photopath, OpenOption.Create(true))
        var testtftp: TFTPClient = TFTPClient()
        testtftp.open()

        var receivenumber1 = testtftp.receiveFile("server1.txt", 0, receivefile, ip)
        @Assert(testtftp.getTotalBytesReceived(),receivenumber1)
        var receivenumber2 = testtftp.receiveFile("photo1.jpg", 1, receivephpto, ip)
        @Assert(testtftp.getTotalBytesReceived(),receivenumber2)
        @Assert(testtftp.getMaxTimeouts(),5)
        testtftp.close()
    }

    @TestCase
    public func testsend(): Unit {
        var testfile: File = File("./test/server1.txt", OpenOption.Open(true, true))
        var testphoto: File = File("./test/photo1.jpg", OpenOption.Open(true, true))
        var testtftp: TFTPClient = TFTPClient()
        testtftp.open()
        testtftp.setMaxTimeouts(6)
        @Assert(testtftp.getMaxTimeouts(),6)
        testtftp.sendFile("sendtest.txt", 0, testfile, ip)
        @Assert(testtftp.getTotalBytesSent()>0)
        testtftp.sendFile("sendphoto.jpg", 1, testphoto, ip)
        @Assert(testtftp.getTotalBytesSent()>0)
        testtftp.close()
    }
}
