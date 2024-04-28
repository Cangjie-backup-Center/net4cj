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
    func testclientfile() {
        let ftp = FTPClient()
        ftp.createCommandSupport()
        ftp.addProtocolCommandListener(MyListener())
        ftp.configure(FTPClientConfig("WINDOWS"))
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")
        ftp.sendCommand("OPTS UTF8", "ON")
        println("Remote system is " + ftp.getSystemType())
        ftp.setFileType(FTP.ASCII_FILE_TYPE)

        ftp.storeFile("/word.txt", File.openRead("D:\\codeclient\\123.txt")) //123.txt文件内容为123，占3个字节
        @Assert(ftp.getSize("/word.txt"), "3")
        ftp.appendFile("/wordappend.txt", File.openRead("D:\\codeclient\\123.txt"))
        @Assert(ftp.getSize("/wordappend.txt"), "3")
        
        //创建唯一文件，如果文件已经存在，或者文件名未传入，则创建一个.tmp文件
        @Assert(ftp.storeUniqueFile("/wordunique.txt", File.openRead("D:\\codeclient\\123.txt")))
        
        let files = ftp.listFiles()
        println(files.size)
        for (f in files) {
            println(f.toFormattedString())
        }

        ftp.retrieveFile("/word.txt", File("D:\\codeclient\\word_download.txt", OpenOption.CreateOrTruncate(false)))

        ftp.deleteFile("/wordunique.txt")
        ftp.deleteFile("/wordappend.txt")
        ftp.deleteFile("/word.txt")
        // downloadDir("/commons-net4cj", "D:\\FTPShared\\download_test", ftp)
        ftp.disconnect()
    }

    @TestCase
    func testchangedir() {
        let ftp = FTPClient()
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")
        println(ftp.printWorkingDirectory().getOrThrow())
        @Assert(ftp.makeDirectory("/ftp"))
        @Assert(ftp.changeWorkingDirectory("/ftp"))
        @Assert(ftp.changeToParentDirectory())
        @Assert(ftp.removeDirectory("/ftp"))
        ftp.disconnect()
    }

    @TestCase
    func testList() {
        let ftp = FTPClient()
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")
        for (f in ftp.listFiles()) {
            // println(f.toFormattedString())
        }
        for (f in ftp.listDirectories()) {
            // println(f.toFormattedString())
        }
        for (i in ftp.listNames().getOrThrow()) {
            // println(i)
        }
        println(ftp.listHelp("LIST").getOrThrow())

        ftp.setListHiddenFiles(true)
        @Assert(ftp.getListHiddenFiles())
        ftp.getListArguments("/")
        for (f in ftp.listFiles()) {     //隐藏文件也一同输出
            // println(f.toFormattedString())
        }
        ftp.disconnect()
    }

    @TestCase
    func testmList() {
        let ftp = FTPClient()
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")
        @Assert(ftp.makeDirectory("/ftp"))
        for (f in ftp.mlistDir()) {        //部分ftp服务不支持MLSD命令
            // println(f.toFormattedString())
        }
        ftp.storeFile("/wordmlist.txt", File.openRead("D:\\codeclient\\123.txt"))
        ftp.mlistFile("/wordmlist.txt")      //部分ftp服务不支持MLSD命令
        @Assert(ftp.mdtmFile("wordmlist.txt").getOrThrow().toFormattedString().contains(ftp.mdtmDateTime("/wordmlist.txt").getOrThrow().toString("YYYY-MM-dd HH:mm:ss")))
        ftp.deleteFile("/wordmlist.txt")
        ftp.removeDirectory("/ftp")
        ftp.disconnect()
    }

    @TestCase
    func testactivemode() {
        let ftp = FTPClient()
        ftp.setActivePortRange(0, 50)
        ftp.enterLocalActiveMode()
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")

        @Assert((ftp.getActivePort() >=0 ) && (ftp.getActivePort() <= 50))
        ftp.disconnect()
    }

    // @TestCase
    // func testpassivemode() {
    //     let ftp = FTPClient()
    //     // ftp.enterLocalPassiveMode()
    //     ftp.connect("127.0.0.1")
    //     ftp.login("anonymous", "")

    //     ftp.storeFile("/word.txt",File.openRead("D:\\code\\123.txt"))

    //     let files = ftp.listFiles()
    //     println(files.size)
    //     for (f in files) {
    //         println(f.toFormattedString())
    //     }
    //     ftp.disconnect()
    // }

    @TestCase
    func teststream() {
        var ftp = FTPClient()
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")

        ftp.storeFile("/words.txt",File.openRead("D:\\codeclient\\null.txt"))
        var ostream = ftp.appendFileStream("/words.txt").getOrThrow()
        ostream.write(b"123")
        ostream.flush()
        ftp.abor()
        ftp.getReply()
        var istream = ftp.retrieveFileStream("/words.txt").getOrThrow()
        var buff = Array<Byte>(3, item:0)
        istream.read(buff)
        ftp.abor()
        ftp.getReply()

        @Assert(buff == b"123")

        ftp.storeUniqueFileStream("/wordstmp.txt")        //创建唯一的wordstmp.txt文件，以覆盖方式写入，传输中断而导致该文件删除
        ftp.abort()
        ftp.getReply()

        ftp.storeFileStream("/words.txt").getOrThrow()  //以覆盖方式写入words.txt，传输中断而导致words.txt删除
        ftp.abort()
        ftp.getReply()
        
        ftp.disconnect()
    }

    @TestCase
    func testfeature() {
        var ftp = FTPClient()
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")
        ftp.features()
        @Assert(ftp.hasFeature("SIZE"))
        @Assert(ftp.featureValue("LANG").getOrThrow(),"EN*")
        @Assert(ftp.hasFeature("LANG", "EN*"))
        @Assert(ftp.featureValues("AUTH").isSome())
        ftp.disconnect()
    }

    @TestCase
    func testParsePassiveModeReply() {
        var client = FTPClient()
        client.connect("127.0.0.1")
        client._parsePassiveModeReply("227 Entering Passive Mode (172,16,204,138,192,22).")
        @Assert(client.getPassiveHost(),"172.16.204.138")
        client._parseExtendedPassiveModeReply("Entering Extended Passive Mode (|||6446|)")
        @Assert(client.getPassivePort(), 6446)
        client.disconnect()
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
