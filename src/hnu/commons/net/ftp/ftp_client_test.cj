package hnu.commons.net.ftp

import hnu.commons.net.ProtocolCommandListener
import hnu.commons.net.ProtocolCommandEvent
from std import unittest.*
from std import unittest.testmacro.*
from std import fs.Directory
from std import fs.File
from std import fs.Path
from std import fs.OpenOption
from std import io.*


@Test
class FTPClientTest {
    @TestCase
    func test() {
        let ftp = FTPClient()
        ftp.createCommandSupport()
        ftp.addProtocolCommandListener(MyListener())
        ftp.configure(FTPClientConfig("WINDOWS"))
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")
        ftp.sendCommand("OPTS UTF8", "ON")
        println("Remote system is " + ftp.getSystemType())
        ftp.setFileType(FTP.ASCII_FILE_TYPE)
        ftp.storeFile("/word.txt",File.openRead("D:\\code\\123.txt"))
        ftp.retrieveFile("/word.txt", File("D:\\code\\word_download.txt", OpenOption.CreateOrTruncate(false)))
        // var ostream= ftp.storeFileStream("/word.txt").getOrThrow()
        // var sw = StringWriter(ostream)
        // sw.write("123")
        // sw.flush()
        // (ostream as Resource)?.close()
        // var istream = ftp.retrieveFileStream("/word.txt").getOrThrow()
        // var sr = StringReader(istream)
        // var all = sr.readToEnd()
        // (istream as Resource)?.close()
        // println(all)
        
        println("-------------")
        var f = ftp.features()
        println("--------------")
        var fe = ftp.hasFeature("SIZE")
        println(fe)


        // ftp.enterLocalPassiveMode()
        // let files = ftp.listFiles()
        // println(files.size)
        // for (f in files) {
        //     println(f.toFormattedString())
        // }
        // downloadDir("/commons-net4cj", "D:\\FTPShared\\download_test", ftp)
        ftp.disconnect()
    }

    @TestCase
    func testParsePassiveModeReply() {
        var client = FTPClient()
        client._parsePassiveModeReply("227 Entering Passive Mode (172,16,204,138,192,22).")
        @Assert(client.getPassiveHost(),"172.16.204.138")
    }

    @TestCase
    func testParsePathName() {
        let  TESTS = ["257 /path/without/quotes", "/path/without/quotes",

            "257 \"/path/with/delimiting/quotes/without/commentary\"", "/path/with/delimiting/quotes/without/commentary",

            "257 \"/path/with/quotes\"\" /inside/but/without/commentary\"", "/path/with/quotes\" /inside/but/without/commentary",

            "257 \"/path/with/quotes\"\" /inside/string\" and with commentary", "/path/with/quotes\" /inside/string",

            "257 \"/path/with/quotes\"\" /inside/string\" and with commentary that also \"contains quotes\"", "/path/with/quotes\" /inside/string",

            "257 \"/path/without/trailing/quote", // invalid syntax, return all after reply code prefix
            "\"/path/without/trailing/quote",

            "257 root is current directory.", // NET-442
            "root is current directory.",

            "257 \"/\"", // NET-502
            "/" ]
        for (i in 0..16 where i % 2 == 0) {
            @Assert(TESTS[i + 1], FTPClient.parsePathname(TESTS[i]))
        }
    }

    @TestCase
    func testCreateParser() {
        let client = FTPClient()
        let entryParser = client.getEntryParser()
        @Assert(entryParser.isNone())
        client.createParser(FTPClientConfig.SYST_UNIX)
        let entryParserSYST = client.getEntryParser()
        @Assert(entryParserSYST.isSome())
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
