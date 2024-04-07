package hnu.commons.net.ftp

import hnu.commons.net.ProtocolCommandListener
import hnu.commons.net.ProtocolCommandEvent
from std import unittest.*
from std import unittest.testmacro.*
from std import fs.Directory
from std import fs.File
from std import fs.Path
from std import fs.OpenOption

@Test
class FTPClientTest {
    @TestCase
    func test() {
        let ftp = FTPClient()
        ftp.createCommandSupport()
        ftp.addProtocolCommandListener(MyListener())
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")
        ftp.sendCommand("OPTS UTF8", "ON")
        // ftp.enterLocalPassiveMode()
        let files = ftp.listFiles("/commons-net4cj/src/hnu/commons/net/")
        println(files.size)
        for (f in files) {
            println(f.toFormattedString())
        }

        // downloadDir("/commons-net4cj", "D:\\FTPShared\\download_test", ftp)

        // ftp.storeFile("upload.txt", File.openRead("D:\\FTPShared\\text.txt"))
        ftp.disconnect()
    }
}

func downloadDir(dir: String, dest: String, ftp: FTPClient): Unit {
    if (!Directory.exists(dest)) {
        Directory.create(dest, recursive: true)
    }
    let files = ftp.listFiles(dir)
    for (f in files) {
        if (f.isDirectory()) {
            downloadDir(dir + "/" + f.getName(), dest + "/" + f.getName(), ftp)
        } else {
            let to = File(Path(dest).join(f.getName()), OpenOption.Create(false))
            ftp.retrieveFile(dir + "/" + f.getName(), to)
            println(dir + "/" + f.getName())
            to.close()
        }
    }
}

class MyListener <: ProtocolCommandListener {
    public func protocolCommandSent(event: ProtocolCommandEvent): Unit {
        print("--->${event.message}")
    }

    public func protocolReplyReceived(event: ProtocolCommandEvent): Unit {
        print("<---${event.message}")
    }
}
