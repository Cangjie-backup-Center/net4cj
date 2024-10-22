package commonsNet.ftp

import commonsNet.PrintCommandListener
import commonsNet.ProtocolCommandListener
import commonsNet.ProtocolCommandEvent
import std.unittest.*
import std.unittest.testmacro.*
import std.fs.Directory
import std.fs.File
import std.fs.Path
import std.fs.OpenOption
import std.io.*
import std.net.IPAddress
import std.net.IPSocketAddress

@Test
class FTPClientTest {
    @TestCase
    func testclientfile() {
        let ftp = FTPClient()
        ftp.addProtocolCommandListener(PrintCommandListener())
        ftp.configure(FTPClientConfig("WINDOWS"))
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")
        ftp.sendCommand("OPTS UTF8", "ON")
        println("Remote system is " + ftp.getSystemType())
        ftp.setFileType(FTP.ASCII_FILE_TYPE)

        ftp.storeFile("/upload/license.txt", File.openRead("./LICENSE"))
        @Assert(ftp.getSize("/upload/license.txt").isSome())
        ftp.appendFile("/upload/license.txt", File.openRead("./LICENSE"))
        @Assert(ftp.getSize("/upload/license.txt").isSome())

        //创建唯一文件，如果文件已经存在，或者文件名未传入，则创建一个.tmp文件
        @Assert(ftp.storeUniqueFile("/upload/license_unique.txt", File.openRead("./LICENSE")))

        let files = ftp.listFiles()
        println(files.size)
        for (f in files) {
            println(f.toFormattedString())
        }

        ftp.retrieveFile("/upload/license.txt", File("./ftp_test_download", OpenOption.CreateOrTruncate(false)))
        @Assert(File.readFrom("./ftp_test_download").size > 0)
        File.delete("./ftp_test_download")

        ftp.deleteFile("/upload/license.txt")
        ftp.deleteFile("/upload/license_unique.txt")

        ftp.disconnect()
    }

    @TestCase
    func testchangedir() {
        let ftp = FTPClient()
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")
        ftp.printWorkingDirectory()
        @Assert(ftp.makeDirectory("/upload/newdir"))
        @Assert(ftp.changeWorkingDirectory("/upload/newdir"))
        @Assert(ftp.changeToParentDirectory())
        @Assert(ftp.removeDirectory("/upload/newdir"))
        ftp.disconnect()
    }

    @TestCase
    func tests() {
        let ftp = FTPClient()
        ftp.addProtocolCommandListener(PrintCommandListener())
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "", "")

        ftp.storeFile("/upload/license.txt", File.openRead("./LICENSE"))
        @Assert(ftp.getStatus().isSome())
        @Assert(ftp.getStatus("/upload/license.txt").isSome())
        @Assert(ftp.doCommand("SIZE", "/upload/license.txt"))
        @Assert(ftp.doCommandAsStrings("SIZE", "/upload/license.txt").isSome())
        ftp.deleteFile("/upload/license.txt")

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
        ftp.reinitialize()

        @Assert(ftp.setFileStructure(FTP.FILE_STRUCTURE))
        @Assert(ftp.setFileTransferMode(FTP.STREAM_TRANSFER_MODE))

        @Assert(ftp.logout())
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
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")
        @Assert(ftp.makeDirectory("/upload/newdir"))
        for (f in ftp.mlistDir()) {
            // println(f.toFormattedString())
        }
        ftp.storeFile("/upload/license.txt", File.openRead("./LICENSE"))
        ftp.mlistFile("/upload/license.txt")
        @Assert(ftp.mdtmFile("/upload/license.txt").getOrThrow().toFormattedString().contains(ftp.mdtmDateTime("/upload/license.txt").getOrThrow().toString("YYYY-MM-dd HH:mm:ss")))
        ftp.deleteFile("/upload/license.txt")
        ftp.removeDirectory("/upload/newdir")
        ftp.disconnect()
    }

    @TestCase
    func testactivemode() {
        let ftp = FTPClient()
        ftp.setActivePortRange(0, 50)
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")
        ftp.enterLocalActiveMode()
        ftp.storeFile("/upload/license.txt", File.openRead("./LICENSE"))
        ftp.deleteFile("/upload/license.txt")
        @Assert((ftp.getActivePort() >=0 ) && (ftp.getActivePort() <= 50))
        @Assert(ftp.getDataConnectionMode(), 0)
        ftp.setReportActiveExternalIPAddress("127.0.0.1")
        ftp.setActiveExternalIPAddress("127.0.0.1")
        @Assert(ftp.getReportHostAddress(), ftp.getHostAddress())
        ftp.disconnect()
    }

    @TestCase
    func testremotemode() {
        let ftp1 = FTPClient()
        let ftp2 = FTPClient()

        ftp1.addProtocolCommandListener(PrintCommandListener())
        ftp2.addProtocolCommandListener(PrintCommandListener())

        ftp1.connect("127.0.0.1")
        ftp2.connect("127.0.0.1", 2121)
        ftp1.login("anonymous", "")
        ftp2.login("anonymous", "")

        ftp1.storeFile("/upload/license.txt", File.openRead("./LICENSE"))

        @Assert(ftp2.enterRemotePassiveMode())
        @Assert(ftp1.enterRemoteActiveMode(IPSocketAddress(ftp2.getPassiveHost(), ftp2.getPassivePort())))
        @Assert(ftp1.remoteRetrieve("/upload/license.txt"))
        @Assert(ftp2.remoteStore("/upload/license_2.txt"))
        @Assert(ftp1.completePendingCommand())
        @Assert(ftp2.completePendingCommand())

        ftp2.enterRemotePassiveMode()
        @Assert(ftp1.enterRemoteActiveMode(IPSocketAddress(ftp2.getPassiveHost(), ftp2.getPassivePort())))
        ftp1.remoteRetrieve("/upload/license.txt")
        @Assert(ftp2.remoteStoreUnique("/upload/license_unique.txt"))
        ftp1.completePendingCommand()
        ftp2.completePendingCommand()

        @Assert(ftp2.enterRemotePassiveMode())
        @Assert(ftp1.enterRemoteActiveMode(IPSocketAddress(ftp2.getPassiveHost(), ftp2.getPassivePort())))
        ftp1.remoteRetrieve("/upload/license.txt")
        ftp2.changeWorkingDirectory("/upload")
        @Assert(ftp2.remoteStoreUnique())
        ftp1.completePendingCommand()
        ftp2.completePendingCommand()
        ftp2.changeToParentDirectory()

        ftp2.enterRemotePassiveMode()
        @Assert(ftp1.enterRemoteActiveMode(IPSocketAddress(ftp2.getPassiveHost(), ftp2.getPassivePort())))
        ftp1.remoteRetrieve("/upload/license.txt")
        @Assert(ftp2.remoteAppend("/upload/license_2.txt"))
        ftp1.completePendingCommand()
        ftp2.completePendingCommand()

        ftp1.setRemoteVerificationEnabled(true)
        @Assert(ftp1.isRemoteVerificationEnabled())
        @Assert(ftp1.rename("/upload/license_unique.txt", "/upload/license_rename.txt"))

        ftp1.deleteFile("/upload/license.txt")
        ftp1.deleteFile("/upload/license_2.txt")
        ftp2.deleteFile("/upload/license_rename.txt")
        @Assert(ftp1.getDataConnectionMode(), FTPClient.ACTIVE_REMOTE_DATA_CONNECTION_MODE)
        @Assert(ftp2.getDataConnectionMode(), FTPClient.PASSIVE_REMOTE_DATA_CONNECTION_MODE)
        ftp1.disconnect()
        ftp2.disconnect()
    }

    @TestCase
    func testallocateandTimeout() {
        let ftp = FTPClient()
        ftp.connect("127.0.0.1")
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
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")
        ftp.enterLocalPassiveMode()
        ftp.storeFile("/upload/license.txt", File.openRead("./LICENSE"))
        ftp.deleteFile("/upload/license.txt")
        @Assert(ftp.getDataConnectionMode(), 2)
        let _resolver = NatServerResolverImpl(ftp)
        ftp.setPassiveNatWorkaroundStrategy(_resolver)
        ftp.setPassiveLocalIPAddress("127.0.0.1")
        ftp.setPassiveLocalIPAddress(IPAddress.parse("127.0.0.1"))
        @Assert(ftp.getPassiveLocalIPAddress().isSome())
        ftp.disconnect()
    }

    @TestCase
    func testStream() {
        let ftp = FTPClient()
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")
        ftp.setAutodetectUTF8(true)

        if (let (Some(ostream), done) <- ftp.storeFileStream("/upload/words.txt")) {
            ostream.write("123".toArray())
            done()
            @Assert(ftp.completePendingCommand())
        }

        if (let (Some(ostream), done) <- ftp.appendFileStream("/upload/words.txt")) {
            ostream.write("appendFileStream".toArray())
            done()
            @Assert(ftp.completePendingCommand())
        }

        if (let (Some(istream), done) <- ftp.retrieveFileStream("/upload/words.txt")) {
            let buff = Array<Byte>(3, repeat: 0)
            istream.read(buff)
            done()
            @Assert(ftp.completePendingCommand())
            @Assert(buff == "123".toArray())
        }

        if (let (Some(ostream), done) <- ftp.storeUniqueFileStream("/upload/words_temp.txt")) { //创建唯一的wordstmp.txt文件，以覆盖方式写入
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
        ftp.connect("127.0.0.1")
        ftp.login("anonymous", "")
        ftp.features()
        @Assert(ftp.hasFeature("SIZE"))
        @Assert(ftp.featureValue("SIZE").getOrThrow(),"")
        @Assert(ftp.hasFeature("SIZE", "*"), false)
        @Assert(ftp.featureValues("REST").isSome())
        ftp.disconnect()
    }

    @TestCase
    func testParsePassiveModeReply() {
        var client = FTPClient()
        client.connect("127.0.0.1")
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
            "257 \"/path/with/delimiting/quotes/without/commentary\"",
            "/path/with/delimiting/quotes/without/commentary",
            "257 \"/path/with/quotes\"\" /inside/but/without/commentary\"",
            "/path/with/quotes\" /inside/but/without/commentary",
            "257 \"/path/with/quotes\"\" /inside/string\" and with commentary", "/path/with/quotes\" /inside/string",
            "257 \"/path/with/quotes\"\" /inside/string\" and with commentary that also \"contains quotes\"",
            "/path/with/quotes\" /inside/string", "257 \"/path/without/trailing/quote", // invalid syntax, return all after reply code prefix
            "\"/path/without/trailing/quote", "257 root is current directory.", // NET-442
                "root is current directory.",
            "257 \"/\"", // NET-502
                "/"]
        for (i in 0..16 where i % 2 == 0) {
            @Assert(TESTS[i + 1], FTPClient.parsePathname(TESTS[i]))
        }
    }

    @TestCase
    func testCreateParser() {
        let client = FTPClient()
        client.connect("127.0.0.1")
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
