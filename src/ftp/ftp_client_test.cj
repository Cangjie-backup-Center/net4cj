package commonsNet.ftp

import commonsNet.ProtocolCommandListener
import commonsNet.ProtocolCommandEvent
import std.unittest.*
import std.unittest.testmacro.*
import std.fs.Directory
import std.fs.File
import std.fs.Path
import std.fs.OpenOption
import std.io.*
import std.socket.SocketAddress
import std.time.Duration

let ip = "192.168.3.8"
let ipremote = "192.168.3.37"
let path = "/home/zsz/ftpcode"

@Test
class FTPClientTest {
    @TestCase
    func testclientfile() {
        let ftp = FTPClient()
        ftp.addProtocolCommandListener(MyListener())
        ftp.configure(FTPClientConfig("WINDOWS"))
        ftp.connect(ip)
        ftp.login("anonymous", "")
        ftp.sendCommand("OPTS UTF8", "ON")
        println("Remote system is " + ftp.getSystemType())
        ftp.setFileType(FTP.ASCII_FILE_TYPE)

        ftp.storeFile("/word.txt", File.openRead(path + "/123.txt")) //123.txt文件内容为123，占3个字节
        @Assert(ftp.getSize("/word.txt"), "3")
        ftp.appendFile("/wordappend.txt", File.openRead(path + "/123.txt"))
        @Assert(ftp.getSize("/wordappend.txt"), "3")

        //创建唯一文件，如果文件已经存在，或者文件名未传入，则创建一个.tmp文件
        @Assert(ftp.storeUniqueFile("/wordunique.txt", File.openRead(path + "/123.txt")))

        let files = ftp.listFiles()
        println(files.size)
        for (f in files) {
            println(f.toFormattedString())
        }

        ftp.retrieveFile("/word.txt", File("/home/zsz/ftpcode/word_download.txt", OpenOption.CreateOrTruncate(false)))

        ftp.deleteFile("/wordunique.txt")
        ftp.deleteFile("/wordappend.txt")
        ftp.deleteFile("/word.txt")
        // downloadDir("/commons-net4cj", "D:\\FTPShared\\download_test", ftp)
        ftp.disconnect()
    }

    @TestCase
    func testchangedir() {
        let ftp = FTPClient()
        ftp.connect(ip)
        ftp.login("anonymous", "")
        ftp.printWorkingDirectory()
        @Assert(ftp.makeDirectory("/ftp"))
        @Assert(ftp.changeWorkingDirectory("/ftp"))
        @Assert(ftp.changeToParentDirectory())
        @Assert(ftp.removeDirectory("/ftp"))
        ftp.disconnect()
    }

    @TestCase
    func tests() {
        let ftp = FTPClient()
        ftp.connect(ip)
        ftp.login("anonymous", "", "")

        ftp.storeFile("/word.txt", File.openRead(path + "/123.txt"))
        ftp.getStatus()
        ftp.getStatus("/word.txt")
        @Assert(ftp.doCommand("SIZE", "/word.txt"))
        ftp.doCommandAsStrings("SIZE", "/word.txt")

        ftp.setUseEPSVwithIPv4(true)
        @Assert(ftp.isUseEPSVwithIPv4())
        ftp.setReceieveDataSocketBufferSize(256)
        ftp.setSendDataSocketBufferSize(256)
        ftp.setBufferSize(256)
        @Assert(ftp.getReceiveDataSocketBufferSize(),ftp.getSendDataSocketBufferSize())
        ftp.setBufferSize(256)
        @Assert(ftp.getBufferSize(),256)

        ftp.setRestartOffset(52)
        @Assert(ftp.getRestartOffset(), 52)
        @Assert(ftp.restart(52))
        @Assert(ftp.reinitialize())

        ftp.deleteFile("/word.txt")
        @Assert(ftp.setFileStructure(FTP.FILE_STRUCTURE))
        @Assert(ftp.setFileTransferMode(FTP.STREAM_TRANSFER_MODE))

        @Assert(ftp.logout())
        ftp.disconnect()
    }

    @TestCase
    func testList() {
        let ftp = FTPClient()
        ftp.connect(ip)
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
        ftp.listHelp("LIST")

        ftp.setListHiddenFiles(true)
        @Assert(ftp.getListHiddenFiles())
        ftp.getListArguments("/")
        for (f in ftp.listFiles()) { //隐藏文件也一同输出
            // println(f.toFormattedString())
        }
        ftp.disconnect()
    }

    @TestCase
    func testmList() {
        let ftp = FTPClient()
        ftp.connect(ip)
        ftp.login("anonymous", "")
        @Assert(ftp.makeDirectory("/ftp"))
        for (f in ftp.mlistDir()) {
            // println(f.toFormattedString())
        }
        ftp.storeFile("/wordmlist.txt", File.openRead(path + "/123.txt"))
        ftp.mlistFile("/wordmlist.txt")
        @Assert(ftp.mdtmFile("wordmlist.txt").getOrThrow().toFormattedString().contains(ftp.mdtmDateTime("/wordmlist.txt").getOrThrow().toString("YYYY-MM-dd HH:mm:ss")))
        ftp.deleteFile("/wordmlist.txt")
        ftp.removeDirectory("/ftp")
        ftp.disconnect()
    }

    @TestCase
    func testactivemode() {
        let ftp = FTPClient()
        ftp.setActivePortRange(0, 50)
        ftp.connect(ip)
        ftp.login("anonymous", "")
        ftp.enterLocalActiveMode()
        ftp.storeFile("/word.txt", File.openRead(path + "/123.txt"))
        ftp.deleteFile("/word.txt")
        @Assert((ftp.getActivePort() >=0 ) && (ftp.getActivePort() <= 50))
        @Assert(ftp.getDataConnectionMode(), 0)
        ftp.setReportActiveExternalIPAddress(ipremote)
        ftp.setActiveExternalIPAddress(ipremote)
        @Assert(ftp.getReportHostAddress(), ftp.getHostAddress())
        ftp.disconnect()
    }

    @TestCase
    func testremotemode() {
        let ftp1 = FTPClient()
        let ftp2 = FTPClient()

        // ftp1.addProtocolCommandListener(MyListener("ftp1"))

        // ftp2.addProtocolCommandListener(MyListener("ftp2"))
        ftp1.connect(ip)
        ftp2.connect(ip, 3000)
        ftp1.login("anonymous", "")
        ftp2.login("anonymous", "")

        ftp1.storeFile("/word.txt", File.openRead(path + "/123.txt"))
        ftp1.storeFile("/wordunique.txt", File.openRead(path + "/123.txt"))

        @Assert(ftp1.enterRemotePassiveMode())
        @Assert(ftp2.enterRemoteActiveMode(SocketAddress(ftp1.getPassiveHost(), ftp1.getPassivePort())))
        @Assert(ftp1.remoteRetrieve("/word.txt"))
        @Assert(ftp2.remoteStore("/word.txt"))
        @Assert(ftp1.completePendingCommand())
        @Assert(ftp2.completePendingCommand())

        ftp1.enterRemotePassiveMode()
        ftp2.enterRemoteActiveMode(SocketAddress(ftp1.getPassiveHost(), ftp1.getPassivePort()))
        ftp1.remoteRetrieve("/wordunique.txt")
        @Assert(ftp2.remoteStoreUnique())
        ftp1.completePendingCommand()
        ftp2.completePendingCommand()

        ftp1.enterRemotePassiveMode()
        ftp2.enterRemoteActiveMode(SocketAddress(ftp1.getPassiveHost(), ftp1.getPassivePort()))
        ftp1.remoteRetrieve("/wordunique.txt")
        @Assert(ftp2.remoteStoreUnique("/wordunique2.txt"))
        ftp1.completePendingCommand()
        ftp2.completePendingCommand()

        ftp1.enterRemotePassiveMode()
        ftp2.enterRemoteActiveMode(SocketAddress(ftp1.getPassiveHost(), ftp1.getPassivePort()))
        ftp1.remoteRetrieve("/word.txt")
        @Assert(ftp2.remoteAppend("/word.txt"))
        ftp1.completePendingCommand()
        ftp2.completePendingCommand()

        ftp1.setRemoteVerificationEnabled(true)
        @Assert(ftp1.isRemoteVerificationEnabled())
        @Assert(ftp1.rename("/word.txt", "/word2.txt"))

        ftp1.deleteFile("/word2.txt")
        ftp1.deleteFile("/wordunique.txt")
        ftp2.deleteFile("/word.txt")
        ftp2.deleteFile("/wordunique2.txt")
        @Assert(ftp1.getDataConnectionMode(), 3)
        @Assert(ftp2.getDataConnectionMode(), 1)
        ftp1.disconnect()
        ftp2.disconnect()
    }

    @TestCase
    func testallocateandTimeout() {
        let ftp = FTPClient()
        ftp.connect(ip)
        ftp.login("anonymous", "")
        @Assert(ftp.allocate(512))
        @Assert(ftp.allocate(512,512))

        let t = Duration.second * 5
        ftp.setControlKeepAliveReplyTimeout(t)
        ftp.setControlKeepAliveTimeout(t)
        ftp.setDataTimeout(t)
        ftp.setConnectTimeout(t)

        @Assert(ftp.getControlKeepAliveReplyTimeoutDuration(),ftp.getControlKeepAliveTimeoutDuration())
        @Assert(ftp.getDataTimeout(),ftp.getConnectTimeout())

        let _csl = CSL(ftp, t, t)
        ftp.setCopyStreamListener(_csl)
        ftp.getCopyStreamListener()

        ftp.disconnect()
    }

    @TestCase
    func testpassivemode() {
        let ftp = FTPClient()
        ftp.connect(ip)
        ftp.login("anonymous", "")
        ftp.enterLocalPassiveMode()
        ftp.storeFile("/word.txt", File.openRead(path + "/123.txt"))
        ftp.deleteFile("/word.txt")
        @Assert(ftp.getDataConnectionMode(), 2)
        let _resolver = NatServerResolverImpl(ftp)
        ftp.setPassiveNatWorkaroundStrategy(_resolver)
        ftp.setPassiveLocalIPAddress(ipremote)
        ftp.setPassiveLocalIPAddress(SocketAddress(ipremote, 21))
        @Assert(ftp.getPassiveLocalIPAddress().isSome())
        ftp.disconnect()
    }

    @TestCase
    func teststream() {
        let ftp = FTPClient()
        ftp.connect(ip)
        ftp.login("anonymous", "")
        ftp.setAutodetectUTF8(true)

        if (let (Some(ostream), done) <- ftp.storeFileStream("/words.txt")) { //以覆盖方式写入words.txt，传输中断而导致words.txt删除
            ostream.write("123".toArray())
            done()
            @Assert(ftp.completePendingCommand())
        }

        if (let (Some(ostream), done) <- ftp.appendFileStream("/words.txt")) {
            ostream.write("appendFileStream".toArray())
            done()
            @Assert(ftp.completePendingCommand())
        }

        if (let (Some(istream), done) <- ftp.retrieveFileStream("/words.txt")) {
            let buff = Array<Byte>(3, item: 0)
            istream.read(buff)
            done()
            @Assert(ftp.completePendingCommand())
            @Assert(buff == "123".toArray())
        }

        if (let (Some(ostream), done) <- ftp.storeUniqueFileStream("/wordstmp.txt")) { //创建唯一的wordstmp.txt文件，以覆盖方式写入
            ostream.write("storeUniqueFileStream".toArray())
            done()
            @Assert(ftp.completePendingCommand())
        }

        if (let (Some(ostream), done) <- ftp.storeUniqueFileStream()) {
            ostream.write("storeUniqueFileStream".toArray())
            done()
            @Assert(ftp.completePendingCommand())
        }
    }

    @TestCase
    func testfeature() {
        var ftp = FTPClient()
        ftp.connect(ip)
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
        client.connect(ip)
        client.setIpAddressFromPasvResponse(true)
        @Assert(client.isIpAddressFromPasvResponse())
        client._parsePassiveModeReply("227 Entering Passive Mode (172,16,204,138,192,22).")
        @Assert(client.getPassiveHost(),"172.16.204.138")
        client._parseExtendedPassiveModeReply("Entering Extended Passive Mode (|||6446|)")
        @Assert(client.getPassivePort(), 6446)
        client.disconnect()
    }

    @TestCase
    func testParsePathName() {
        let TESTS = ["257 /path/without/quotes", "/path/without/quotes",
        "257 \"/path/with/delimiting/quotes/without/commentary\"", "/path/with/delimiting/quotes/without/commentary",
        "257 \"/path/with/quotes\"\" /inside/but/without/commentary\"",
        "/path/with/quotes\" /inside/but/without/commentary",
        "257 \"/path/with/quotes\"\" /inside/string\" and with commentary", "/path/with/quotes\" /inside/string",
        "257 \"/path/with/quotes\"\" /inside/string\" and with commentary that also \"contains quotes\"",
        "/path/with/quotes\" /inside/string", "257 \"/path/without/trailing/quote", // invalid syntax, return all after reply code prefix
            "\"/path/without/trailing/quote",
        "257 root is current directory.", // NET-442
            "root is current directory.", "257 \"/\"", // NET-502
            "/"]
        for (i in 0..16 where i % 2 == 0) {
            @Assert(TESTS[i + 1], FTPClient.parsePathname(TESTS[i]))
        }
    }

    @TestCase
    func testCreateParser() {
        let client = FTPClient()
        client.connect(ip)
        client.login("anonymous", "")
        client.initiateListParsing()
        let factory = DefaultFTPFileEntryParserFactory()
        client.setParserFactory(factory)

        let entryParser = client.getEntryParser()
        @Assert(entryParser.isSome())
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
    private let name: String

    public init() {
        this("client")
    }

    public init(name: String) {
        this.name = name
    }

    public func protocolCommandSent(event: ProtocolCommandEvent): Unit {
        print("[${name}]--->${event.message}")
    }

    public func protocolReplyReceived(event: ProtocolCommandEvent): Unit {
        print("[${name}]<---${event.message}")
    }
}
