package commonsNet.ftp

import std.unittest.*
import std.unittest.testmacro.*
import std.time.DateTime
import std.time.TimeZone
import std.collection.LinkedList
import std.io.ByteArrayStream

@Test
class UnixFTPEntryParserTest {
    private func getParser() {
        return UnixFTPEntryParser()
    }

    @TestCase
    public func testFilenamesWithEmbeddedNumbers(): Unit {
        let entry = getParser().parseFTPEntry("-rw-rw-rw-   1 user group 5840 Mar 19 09:34 123 456 abc.csv")
        @Assert(entry.isSome())
        let f = entry.getOrThrow()
        @Assert("123 456 abc.csv", f.getName())
        @Assert(5840, f.getSize())
        @Assert("user", f.getUser())
        @Assert("group", f.getGroup())
        @Assert(f.getTimestamp().isSome())
    }

    @TestCase
    public func testLeadingSpacesDefault() { // the default keep spaces
        let entry = getParser().parseFTPEntry("drwxr-xr-x   2 john smith     group         4096 Mar  2 15:13   zxbox")
        @Assert(entry.isSome())
        let f = entry.getOrThrow()
        @Assert("  zxbox", f.getName()) // leading spaces retained
    }

    @TestCase
    public func testLeadingSpaces() { // check new behavior
        let entry = UnixFTPEntryParser(None, false).parseFTPEntry(
            "drwxr-xr-x   2 john smith     group         4096 Mar  2 15:13   zxbox")
        @Assert(entry.isSome())
        let f = entry.getOrThrow()
        @Assert("  zxbox", f.getName()) // leading spaces retained
    }

    @TestCase
    public func testTrimLeadingSpaces() { // check can trim spaces
        let entry = UnixFTPEntryParser(None, true).parseFTPEntry(
            "drwxr-xr-x   2 john smith     group         4096 Mar  2 15:13   zxbox");
        @Assert(entry.isSome())
        let f = entry.getOrThrow()
        @Assert("zxbox", f.getName()) // leading spaces trimmed
    }

    @TestCase
    public func testNameWIthPunctuation() {
        let entry = getParser().parseFTPEntry("drwx------ 4 maxm Domain Users 512 Oct 2 10:59 abc(test)123.pdf")
        @Assert(entry.isSome())
        let f = entry.getOrThrow()
        @Assert("abc(test)123.pdf", f.getName())
    }

    @TestCase
    public func testNoSpacesBeforeFileSize() {
        let entry = getParser().parseFTPEntry("drwxr-x---+1464 chrism   chrism     41472 Feb 25 13:17 20090225")
        @Assert(entry.isSome())
        let f = entry.getOrThrow()
        @Assert(41472, f.getSize())
        @Assert(f.getType(), FTPFile.DIRECTORY_TYPE)
        @Assert("chrism", f.getUser())
        @Assert("chrism", f.getGroup())
        @Assert(1464, f.getHardLinkCount())
    }

    @TestCase
    public func testNumericDateFormat() {
        let testNumericDF = "-rw-r-----   1 neeme neeme   346 2005-04-08 11:22 services.vsp"
        let testNumericDF2 = "lrwxrwxrwx   1 neeme neeme    23 2005-03-02 18:06 macros -> ./../../global/macros/."

        let parser = UnixFTPEntryParser(UnixFTPEntryParser.NUMERIC_DATE_CONFIG)

        let entry = parser.parseFTPEntry(testNumericDF)
        @Assert(entry.isSome())
        let f = entry.getOrThrow()
        let time = DateTime.of(year: 2005, month: 4, dayOfMonth: 8, hour: 11, minute: 22)
        @Assert(f.getTimestamp().isSome())
        @Assert(time, f.getTimestamp().getOrThrow())

        let entry2 = parser.parseFTPEntry(testNumericDF2)
        @Assert(entry2.isSome())
        let f2 = entry2.getOrThrow()
        @Assert("./../../global/macros/.", f2.getLink())
    }

    @TestCase
    public func testOwnerAndGroupNameWithSpaces() {
        let entry = getParser().parseFTPEntry(
            "drwxr-xr-x   2 john smith     test group         4096 Mar  2 15:13 zxbox")
        @Assert(entry.isSome())
        let f = entry.getOrThrow()
        @Assert("john smith", f.getUser())
        @Assert("test group", f.getGroup())
    }

    @TestCase
    public func testGroupNameWithSpaces(): Unit {
        let entry = getParser().parseFTPEntry("drwx------ 4 maxm Domain Users 512 Oct 2 10:59 .metadata")
        @Assert(entry.isSome())
        let f = entry.getOrThrow()
        @Assert("maxm", f.getUser())
        @Assert("Domain Users", f.getGroup())
    }

    @TestCase
    public func testOwnerNameWithSpaces() {
        let entry = getParser().parseFTPEntry("drwxr-xr-x   2 john smith     group         4096 Mar  2 15:13 zxbox")
        @Assert(entry.isSome())
        let f = entry.getOrThrow()
        @Assert("john smith", f.getUser())
    }

    @TestCase
    public func testParseFieldsOnDirectory() {
        let entry = getParser().parseFTPEntry("drwxr-xr-x   2 user     group         4096 Mar  2 15:13 zxbox")
        @Assert(entry.isSome())
        let f = entry.getOrThrow()
        @Assert(f.isDirectory())

        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.EXECUTE_PERMISSION))

        @Assert(2, f.getHardLinkCount())
        @Assert("user", f.getUser())
        @Assert("group", f.getGroup())
        @Assert("zxbox", f.getName())
        @Assert(4096, f.getSize())
        @Assert( f.getTimestamp().isSome())

        let now = DateTime.now()
        var t = DateTime.of(year: now.year, month: 3, dayOfMonth: 2, hour: 15, minute: 13)
        if (t > now) {
            t = t.addYears(-1)
        }

        @Assert(t, f.getTimestamp().getOrThrow())
    }

    @TestCase
    public func testParseFieldsOnFile() {
        let entry = getParser().parseFTPEntry(
            "-rwxr-xr-x   2 user     my group 500        5000000000 Mar  2 15:13 zxbox");
        @Assert(entry.isSome())
        let f = entry.getOrThrow()
        @Assert( f.isFile())

        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.EXECUTE_PERMISSION))

        @Assert(2, f.getHardLinkCount())
        @Assert("user", f.getUser())
        @Assert("my group 500", f.getGroup())
        @Assert("zxbox", f.getName())
        @Assert(5000000000, f.getSize())
        @Assert( f.getTimestamp().isSome())

        let now = DateTime.now()
        var t = DateTime.of(year: now.year, month: 3, dayOfMonth: 2, hour: 15, minute: 13)
        if (t > now) {
            t = t.addYears(-1)
        }
        @Assert(t, f.getTimestamp().getOrThrow())
    }

    @TestCase
    public func testParseFieldsOnFileJapaneseTime() {
        let entry = getParser().parseFTPEntry("-rwxr-xr-x 2 user group 4096 3\u{6708} 2\u{65e5} 15:13 zxbox")
        @Assert(entry.isSome())
        let f = entry.getOrThrow()
        @Assert( f.isFile())
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(2, f.getHardLinkCount())
        @Assert("user", f.getUser())
        @Assert("group", f.getGroup())
        @Assert("zxbox", f.getName())
        @Assert(4096, f.getSize())
        @Assert( f.getTimestamp().isSome())

        let now = DateTime.now()
        var t = DateTime.of(year: now.year, month: 3, dayOfMonth: 2, hour: 15, minute: 13)
        if (t > now) {
            t = t.addYears(-1)
        }
        @Assert(t, f.getTimestamp().getOrThrow())
    }

    @TestCase
    public func testParseFieldsOnFileJapaneseYear() {
        let entry = getParser().parseFTPEntry(
            "-rwxr-xr-x 2 user group 4096 3\u{6708} 2\u{65e5} 2003\u{5e74} \u{8a66}\u{9a13}\u{30d5}\u{30a1}\u{30a4}\u{30eb}.csv"
        );
        @Assert(entry.isSome())
        let f = entry.getOrThrow()
        @Assert( f.isFile())
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(2, f.getHardLinkCount())
        @Assert("user", f.getUser())
        @Assert("group", f.getGroup())
        @Assert("\u{8a66}\u{9a13}\u{30d5}\u{30a1}\u{30a4}\u{30eb}.csv", f.getName())
        @Assert(4096, f.getSize())

        @Assert( f.getTimestamp().isSome())
        @Assert( DateTime.of(year: 2003, month: 3, dayOfMonth: 2), f.getTimestamp().getOrThrow())
    }

    @TestCase
    public func testBadEntries(): Unit {
        let badsamples = [
            "zrwxr-xr-x   2 root     root         4096 Mar  2 15:13 zxbox",
            "dxrwr-xr-x   2 root     root         4096 Aug 24  2001 zxjdbc",
            "drwxr-xr-x   2 root     root         4096 Jam  4 00:03 zziplib",
            "drwxr-xr-x   2 root     99           4096 Feb 23 30:01 zzplayer",
            "drwxr-xr-x   2 root     root         4096 Aug 36  2001 zztpp",
            "-rw-r--r--   1 14       staff       80284 Aug 22  zxJDBC-1.2.3.tar.gz",
            "-rw-r--r--   1 14       staff      119:26 Aug 22  2000 zxJDBC-1.2.3.zip",
            "-rw-r--r--   1ftp       nogroup    126552 Jan 22  2001 zxJDBC-1.2.4.zip",
            "-rw-r--r--   1 root     root       190144 2001-04-27 zxJDBC-2.0.1b1.zip",
            "-rw-r--r--   1 root     root       111325 Apr -7 18:79 zxJDBC-2.0.1b1.tar.gz"
        ]

        let parser = getParser()
        for (sample in badsamples) {
            let f = parser.parseFTPEntry(sample)
            @Assert(f.isNone() || f.getOrThrow().getTimestamp().isNone())
        }
    }

    @TestCase
    public func testGoodEntries(): Unit {
        let goodsamples = ["-rw-r--r--   1 500      500            21 Aug  8 14:14 JB3-TES1.gz",
            "-rwxr-xr-x   2 root     root         4096 Mar  2 15:13 zxbox",
            "drwxr-xr-x   2 root     root         4096 Aug 24  2001 zxjdbc",
            "drwxr-xr-x   2 root     root         4096 Jan  4 00:03 zziplib",
            "drwxr-xr-x   2 root     99           4096 Feb 23  2001 zzplayer",
            "drwxr-xr-x   2 root     root         4096 Aug  6  2001 zztpp",
            "drwxr-xr-x 1 usernameftp 512 Jan 29 23:32 prog",
            "lrw-r--r--   1 14       14          80284 Aug 22  2000 zxJDBC-1.2.3.tar.gz",
            "frw-r--r--   1 14       staff      119926 Aug 22  2000 zxJDBC-1.2.3.zip",
            "crw-r--r--   1 ftp      nogroup     83853 Jan 22  2001 zxJDBC-1.2.4.tar.gz",
            "brw-r--r--   1 ftp      nogroup    126552 Jan 22  2001 zxJDBC-1.2.4.zip",
            "-rw-r--r--   1 root     root       111325 Apr 27  2001 zxJDBC-2.0.1b1.tar.gz",
            "-rw-r--r--   1 root     root       190144 Apr 27  2001 zxJDBC-2.0.1b1.zip",
            "-rwxr-xr-x   2 500      500           166 Nov  2  2001 73131-testtes1.afp",
            "-rw-r--r--   1 500      500           166 Nov  9  2001 73131-testtes1.AFP",
            "-rw-r--r--   1 500      500           166 Nov 12  2001 73131-testtes2.afp",
            "-rw-r--r--   1 500      500           166 Nov 12  2001 73131-testtes2.AFP",
            "-rw-r--r--   1 500      500       2040000 Aug  5 07:35 testRemoteUPCopyNIX",
            "-rw-r--r--   1 500      500       2040000 Aug  5 07:31 testRemoteUPDCopyNIX",
            "-rw-r--r--   1 500      500       2040000 Aug  5 07:31 testRemoteUPVCopyNIX",
            "-rw-r--r-T   1 500      500             0 Mar 25 08:20 testSticky",
            "-rwxr-xr-t   1 500      500             0 Mar 25 08:21 testStickyExec",
            "-rwSr-Sr--   1 500      500             0 Mar 25 08:22 testSuid",
            "-rwsr-sr--   1 500      500             0 Mar 25 08:23 testSuidExec",
            "-rwsr-sr--   1 500      500             0 Mar 25 0:23 testSuidExec2",
            "drwxrwx---+ 23 500     500    0 Jan 10 13:09 testACL", "-rw-r--r--   1 1        3518644 May 25 12:12 std",
            "lrwxrwxrwx   1 neeme neeme             23 Mar  2 18:06 macros -> ./../../global/macros/.",
            "-rw-r--r--   1 ftp      group with spaces in it as allowed in cygwin see bug 38634" +
            "   83853 Jan 22  2001 zxJDBC-1.2.4.tar.gz",
                // Bug 38634 => NET-16
                "crw-r----- 1 root kmem 0, 27 Jan 30 11:42 kmem", // FreeBSD device
            "crw-------   1 root     sys      109,767 Jul  2  2004 pci@1c,600000:devctl", // Solaris device
            "-rwxrwx---   1 ftp      ftp-admin 816026400 Oct  5  2008 bloplab 7 cd1.img", // NET-294

            "-rw-r--r-- 1 1 3518644 May 25 12:12 std",
            "-rw-rw---- 1 ep1adm sapsys 0 6\u{6708} 3\u{65e5} 2003\u{5e74} \u{8a66}\u{9a13}\u{30d5}\u{30a1}\u{30a4}\u{30eb}.csv",
            "-rw-rw---- 1 ep1adm sapsys 0 8\u{6708} 17\u{65e5} 20:10 caerrinf",
            "erwxr-xr-x   2 root     root         4096 Aug  6  2001 zztpp"]

        let parser = getParser()
        for (sample in goodsamples) {
            let f = parser.parseFTPEntry(sample)
            if (f.isNone() || f.getOrThrow().getTimestamp().isNone()) {
                println(sample)
            }
            @Assert(f.isSome() )
            @Assert( f.getOrThrow().getTimestamp().isSome())
        }
    }

    @TestCase
    public func testPreparse(): Unit {
        let original = LinkedList<String>()
        original.append("total 120")
        getParser().preParse(original)
        @Assert(original.size,0)
    }
}

@Test
class NTFTPEntryParserTest {
    private func testParseEntry(entry: String): FTPFile {
        let f = getParser().parseFTPEntry(entry)
        @Assert(f.isSome())
        @Assert(f.getOrThrow().getTimestamp().isSome())
        return f.getOrThrow()
    }

    private func getParser() {
        return CompositeFileEntryParser([NTFTPEntryParser(), UnixFTPEntryParser()])
    }

    @TestCase
    public func testGoodEntries(): Unit {
        let goodsamples = [
            [
                // DOS-style tests
                "05-26-1995  10:57AM               143712 $LDR$", "05-20-97  03:31PM                  681 .bash_history",
                "12-05-96  05:03PM       <DIR>          absoft2", "11-14-97  04:21PM                  953 AUDITOR3.INI",
                "05-22-97  08:08AM                  828 AUTOEXEC.BAK",
                "01-22-98  01:52PM                  795 AUTOEXEC.BAT",
                "05-13-97  01:46PM                  828 AUTOEXEC.DOS",
                "12-03-96  06:38AM                  403 AUTOTOOL.LOG", "12-03-96  06:38AM       <DIR>          123xyz",
                "01-20-97  03:48PM       <DIR>          bin",
                    // 24hr clock as used on Windows_CE
                    "12-05-96  17:03         <DIR>          absoft2",
                "05-22-97  08:08                    828 AUTOEXEC.BAK", "01-01-98  05:00       <DIR>          Network",
                "01-01-98  05:00       <DIR>          StorageCard", "09-13-10  20:08       <DIR>          Recycled",
                "09-06-06  19:00                   69 desktop.ini",
                "09-13-10  13:08                   23 Control Panel.lnk",
                "09-13-10  13:08       <DIR>          My Documents",
                "09-13-10  13:08       <DIR>          Program Files", "09-13-10  13:08       <DIR>          Temp",
                "09-13-10  13:08       <DIR>          Windows"],
            [
                // Unix-style tests
                "-rw-r--r--   1 root     root       111325 Apr 27  2001 zxJDBC-2.0.1b1.tar.gz",
                "-rw-r--r--   1 root     root       190144 Apr 27  2001 zxJDBC-2.0.1b1.zip",
                "-rwxr-xr-x   2 500      500           166 Nov  2  2001 73131-testtes1.afp",
                "-rw-r--r--   1 500      500           166 Nov  9  2001 73131-testtes1.AFP",
                "drwx------ 4 maxm Domain Users 512 Oct 2 10:59 .metadata"
            ]
        ]

        for (gss in goodsamples) {
            let parser = getParser()
            for (sample in gss) {
                let f = parser.parseFTPEntry(sample)
                @Assert(f.isSome())
                @Assert(f.getOrThrow().getTimestamp().isSome())
            }
        }
    }

    @TestCase
    public func testDirectoryBeginningWithNumber() {
        let f = testParseEntry("12-03-96  06:38AM       <DIR>          123xyz")
        @Assert("123xyz", f.getName())
    }

    @TestCase
    public func testDirectoryBeginningWithNumberFollowedBySpaces() {
        var f = testParseEntry("12-03-96  06:38AM       <DIR>          123 xyz")
        @Assert("123 xyz", f.getName())
        f = testParseEntry("12-03-96  06:38AM       <DIR>          123 abc xyz")
        @Assert("123 abc xyz", f.getName())
    }

    @TestCase
    public func testGroupNameWithSpaces() {
        let f = testParseEntry("drwx------ 4 maxm Domain Users 512 Oct 2 10:59 .metadata")
        @Assert("maxm", f.getUser())
        @Assert("Domain Users", f.getGroup())
    }

    @TestCase
    public func testParseFieldsOnDirectory() {
        var dir = testParseEntry("12-05-96  05:03PM       <DIR>          absoft2")

        @Assert(DateTime.of(year: 1996, month: 12, dayOfMonth: 5, hour: 17, minute: 3), dir.getTimestamp().getOrThrow())
        @Assert(dir.isDirectory())
        @Assert("absoft2", dir.getName())
        @Assert(0, dir.getSize())

        dir = testParseEntry("12-03-96  06:38AM       <DIR>          123456")
        @Assert( dir.isDirectory())
        @Assert("123456", dir.getName())
        @Assert(0, dir.getSize())
    }

    @TestCase
    public func testParseFieldsOnFile() {
        var f = testParseEntry("05-22-97  12:08AM                  5000000000 AUTOEXEC.BAK")
        @Assert(DateTime.of(year: 1997, month: 5, dayOfMonth: 22, hour: 0, minute: 8), f.getTimestamp().getOrThrow())
        @Assert(f.isFile())
        @Assert("AUTOEXEC.BAK", f.getName())
        @Assert(5000000000, f.getSize())

        // test an NT-unix style listing that does NOT have a leading zero
        // on the hour.
        f = testParseEntry("-rw-rw-r--   1 mqm        mqm          17707 Mar 12  3:33 killmq.sh.log")
        @Assert(f.isFile())
        @Assert(17707, f.getSize())
        @Assert(3, f.getTimestamp().getOrThrow().hour)
    }

    @TestCase
    public func testParseLeadingDigits() {
        let file = testParseEntry("05-22-97  12:08AM                  5000000000 10 years and under")
        @Assert("10 years and under", file.getName())
        @Assert(5000000000, file.getSize())
        @Assert(DateTime.of(year: 1997, month: 5, dayOfMonth: 22, hour: 0, minute: 8), file.getTimestamp().getOrThrow())

        let dir = testParseEntry("12-03-96  06:38PM       <DIR>           10 years and under")
        @Assert("10 years and under", dir.getName())
        @Assert(DateTime.of(year: 1996, month: 12, dayOfMonth: 3, hour: 18, minute: 38), dir.getTimestamp().getOrThrow())
    }
}

@Test
class MacOsPeterFTPEntryParserTest {
    private func testParseEntry(entry: String): FTPFile {
        let f = getParser().parseFTPEntry(entry)
        @Assert(f.isSome())
        @Assert(f.getOrThrow().getTimestamp().isSome())
        return f.getOrThrow()
    }

    private func getParser() {
        return MacOsPeterFTPEntryParser()
    }

    @TestCase
    public func testGoodEntries(): Unit {
        let goodsamples = [
            "-rw-r--r--    54149       27826    81975 Jul 22  2010 09.jpg",
            "drwxr-xr-x               folder        0 Jan  4 14:51 Alias_to_Steak",
            "-rw-r--r--    78440       49231   127671 Jul 22  2010 Filename with whitespace.jpg",
            "-rw-r--r--    78440       49231   127671 Jul 22 14:51 Filename with whitespace.jpg",
            "-rw-r--r--        0      108767   108767 Jul 22  2010 presentation03.jpg",
            "-rw-r--r--    58679       60393   119072 Jul 22  2010 presentation04.jpg",
            "-rw-r--r--    82543       51433   133976 Jul 22  2010 presentation06.jpg",
            "-rw-r--r--    83616     1430976  1514592 Jul 22  2010 presentation10.jpg",
            "-rw-r--r--        0       66990    66990 Jul 22  2010 presentation11.jpg",
            "drwxr-xr-x               folder        0 Jan  4 14:49 Steak",
            "-rwx------        0       12713    12713 Jul  8  2009 Twitter_Avatar.png",
            "erwx------        0       12713    12713 Jul  8  2009 Twitter_Avatar.png",
            "brwx------        0       12713    12713 Jul  8  2009 Twitter_Avatar.png"
        ]

        let parser = getParser()
        for (sample in goodsamples) {
            let f = parser.parseFTPEntry(sample)
            @Assert(f.isSome())
            @Assert(f.getOrThrow().getTimestamp().isSome())
        }
    }

    @TestCase
    public func testParseFieldsOnDirectory() {
        let f = testParseEntry("drwxr-xr-x               folder        0 Mar  2 15:13 Alias_to_Steak")
        @Assert(f.isDirectory())
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(0, f.getHardLinkCount())
        @Assert("",f.getUser())
        @Assert("",f.getGroup())
        @Assert(0, f.getSize())
        @Assert("Alias_to_Steak", f.getName())
        let now = DateTime.now()
        var t = DateTime.of(year: now.year, month: 3, dayOfMonth: 2, hour: 15, minute: 13)
        if (t > now) {
            t = t.addYears(-1)
        }
        @Assert(t, f.getTimestamp().getOrThrow())
    }

    @TestCase
    public func testParseFieldsOnFile() {
        let f = testParseEntry("-rwxr-xr-x    78440       49231   127671 Jul  2 14:51 Filename with whitespace.jpg")
        @Assert(f.isFile())
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(0, f.getHardLinkCount())
        @Assert("",f.getUser())
        @Assert("",f.getGroup())
        @Assert("Filename with whitespace.jpg", f.getName())
        @Assert(127671, f.getSize())
        let now = DateTime.now()
        var t = DateTime.of(year: now.year, month: 7, dayOfMonth: 2, hour: 14, minute: 51)
        if (t > now) {
            t = t.addYears(-1)
        }
        @Assert(t, f.getTimestamp().getOrThrow())

        @Assert("steak f",
            testParseEntry("lrwxr-xr-x               folder        0 Mar  2 15:13 Alias_to_Steak -> steak f").getLink())
    }
}

@Test
class EnterpriseUnixFTPEntryParserTest {
    @TestCase
    public func testGoodEntries(): Unit {
        let goodsamples = [
            "-C--E-----FTP B QUA1I1      18128       41 Aug 12 13:56 QUADTEST",
            "-C--E-----FTP A QUA1I1      18128       41 Aug 12 13:56 QUADTEST2",
            "-C--E-----FTP A QUA1I1      18128       41 Apr 1 2014 QUADTEST3"
        ]

        let parser = EnterpriseUnixFTPEntryParser()
        for (sample in goodsamples) {
            let f = parser.parseFTPEntry(sample)
            @Assert(f.isSome())
            @Assert(f.getOrThrow().getTimestamp().isSome())
        }
    }

    @TestCase
    public func testParseFieldsOnFile() {
        let ftpFile = EnterpriseUnixFTPEntryParser().parseFTPEntry(
            "-C--E-----FTP B QUA1I1      18128       5000000000 Aug 12 13:56 QUADTEST")
        @Assert(ftpFile.isSome())
        let f = ftpFile.getOrThrow()

        @Assert(f.isFile())
        @Assert(f.getTimestamp().isSome())
        let now = DateTime.now()
        var t = DateTime.of(year: now.year, month: 7, dayOfMonth: 12, hour: 13, minute: 56)
        if (t > now) {
            t = t.addYears(-1)
        }
        @Assert(t, f.getTimestamp().getOrThrow())

        @Assert("QUADTEST", f.getName())
        @Assert(5000000000, f.getSize())
        @Assert("QUA1I1", f.getUser())
        @Assert("18128", f.getGroup())

        @Assert(!f.hasPermission(FTPFile.USER_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.USER_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.EXECUTE_PERMISSION))
    }
}

@Test
class MLSxEntryParserTest {
    @TestCase
    public func testGoodEntries(): Unit {
        let goodsamples = ["Type=cdir;Modify=20141022065102;UNIX.mode=0775; /commons/net",
            "Type=pdir;Modify=20141205180002;UNIX.mode=0775; /commons",
            "Type=file;Size=431;Modify=20130303210732;UNIX.mode=0664; HEADER.html",
            "Type=file;Size=1880;Modify=20130611172748;UNIX.mode=0664; README.html",
            "Type=file;Size=2364;Modify=20130611170131;UNIX.mode=0664; RELEASE-NOTES.txt",
            "Type=dir;Modify=20141022065102;UNIX.mode=0775; binaries",
            "Type=dir;Modify=20141022065102.999;UNIX.mode=0775; source", " /no/facts", // no facts
                "Type=; /empty/fact",
            "Size=; /empty/size", " Type=cdir;Modify=20141022065102;UNIX.mode=0775; /leading/space", // leading space before facts => it's
                // a file name!
                "  " // pathname of space
            ]

        let parser = MLSxEntryParser.getInstance()
        for (sample in goodsamples) {
            let f = parser.parseFTPEntry(sample)
            @Assert(f.isSome())
        }
    }

    @TestCase
    public func testParseFieldsOnFile() {
        let ftpFile = MLSxEntryParser.getInstance().parseFTPEntry(
            "Type=file;Size=2364;Modify=20130611170131.999;UNIX.mode=0664;UNIX.group=group;UNIX.owner=user; 123 RELEASE-NOTES.txt"
        )
        @Assert(ftpFile.isSome())
        let f = ftpFile.getOrThrow()

        @Assert(f.isFile())
        @Assert(f.getTimestamp().isSome())
        var t = DateTime.of(year: 2013, month: 6, dayOfMonth: 11, hour: 17, minute: 1, second: 31, nanosecond: 999000000,
            timeZone: TimeZone.load("GMT"))
        @Assert(t, f.getTimestamp().getOrThrow())

        @Assert("123 RELEASE-NOTES.txt", f.getName())
        @Assert(2364, f.getSize())
        @Assert("user", f.getUser())
        @Assert("group", f.getGroup())

        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.USER_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.EXECUTE_PERMISSION))
        @Assert(f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.EXECUTE_PERMISSION))

        let file = MLSxEntryParser.parseEntry("Type=dir;Modify=20141022065102;Perm=acdelmprw; binaries")
        @Assert(file.isSome())
        @Assert(file.getOrThrow().hasPermission(FTPFile.USER_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(file.getOrThrow().hasPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION))
        @Assert(file.getOrThrow().hasPermission(FTPFile.USER_ACCESS, FTPFile.EXECUTE_PERMISSION))
    }
}

@Test
class MVSFTPEntryParserTest {
    @TestCase
    public func testFileListing() {
        let goodsamples = [
            /* Note, if the string begins with SAVE, the parsed entry is stored in the List saveftpfiles */
            // "Volume Unit Referred Ext Used Recfm Lrecl BlkSz Dsorg Dsname",
            "SAVE00 3390   2004/06/23  1    1  FB     128  6144  PS    INCOMING.RPTBM023.D061704",
            "SAVE01 3390   2004/06/23  1    1  FB     128  6144  PO    INCOMING.RPTBM024.D061704",
            "SAVE02 3390   2004/06/23  1    1  FB     128  6144  PO-E  INCOMING.RPTBM025.D061704",
            "PSMLC1 3390   2005/04/04  1    1  VB   27994 27998  PS    file3.I",
            "PSMLB9 3390   2005/04/04  1    1  VB   27994 27998  PS    file4.I.BU",
            "PSMLB6 3390   2005/04/05  1    1  VB   27994 27998  PS    file3.I.BU",
            "PSMLC6 3390   2005/04/05  1    1  VB   27994 27998  PS    file6.I",
            "PSMLB7 3390   2005/04/04  1    1  VB   27994 27998  PS    file7.O",
            "PSMLC6 3390   2005/04/05  1    1  VB   27994 27998  PS    file7.O.BU",
            "FPFS49 3390   2004/06/23  1    1  FB     128  6144  PO-E  INCOMING.RPTBM026.D061704",
            "FPFS41 3390   2004/06/23  1    1  FB     128  6144  PS    INCOMING.RPTBM056.D061704",
            "FPFS25 3390   2004/06/23  1    1  FB     128  6144  PS    INCOMING.WTM204.D061704",
            "PEX26F 3390   2017/07/03  115807  FB   29600 29600  PS    INCOMING.FIN.D170630.T160630",
            "VVVVVV 3390   2020/04/18  1   60   U   32760 32760  PO    NAME",
            "TST017 3390   2023/09/08  2   59  FBA    133 32718  PO    NAME",
            "TST063 3390   2023/09/11  1    1  VBA    133 27930  PS    NAME",
            "Migrated                                                  NAME",
            "ARCIVE Not Direct Access eDvice                           NAME"
        ]
        let parser = MVSFTPEntryParser()
        parser.setType(MVSFTPEntryParser.FILE_LIST_TYPE)
        parser.setRegex(MVSFTPEntryParser.FILE_LIST_REGEX)
        for (sample in goodsamples) {
            let f = parser.parseFTPEntry(sample)
            @Assert(f.isSome())
            @Assert(!f.getOrThrow().getName().isEmpty())
        }
    }

    @TestCase
    public func testJesLevel1Listing() {
        let goodsamples = [ /* no header for JES1 (JES Interface level 1) */
            /* Note, if the string begins with SAVE, the parsed entry is stored in the List saveftpfiles */
            "IBMUSER1  JOB01906  OUTPUT    3 Spool Files"]

        let parser = MVSFTPEntryParser()
        parser.setType(MVSFTPEntryParser.JES_LEVEL_1_LIST_TYPE)
        parser.setRegex(MVSFTPEntryParser.JES_LEVEL_1_LIST_REGEX)
        for (sample in goodsamples) {
            let f = parser.parseFTPEntry(sample)
            @Assert(f.isSome())
            @Assert(!f.getOrThrow().getName().isEmpty())
        }
    }

    @TestCase
    public func testJesLevel2Listing() {
        let goodsamples = [ /* JES2 (JES Interface level 2) */
            /* Note, if the string begins with SAVE, the parsed entry is stored in the List saveftpfiles */
            // "JOBNAME JOBID OWNER STATUS CLASS",
            "IBMUSER2 JOB01906 IBMUSER  OUTPUT A        RC=0000 3 spool files",
            "IBMUSER  TSU01830 IBMUSER  OUTPUT TSU      ABEND=522 3 spool files"]
        let parser = MVSFTPEntryParser()
        parser.setType(MVSFTPEntryParser.JES_LEVEL_2_LIST_TYPE)
        parser.setRegex(MVSFTPEntryParser.JES_LEVEL_2_LIST_REGEX)
        for (sample in goodsamples) {
            let f = parser.parseFTPEntry(sample)
            @Assert(f.isSome())
            @Assert(!f.getOrThrow().getName().isEmpty())
        }
    }
    @TestCase
    public func testMemberListing() {
        let goodsamples = [
            /* Note, if the string begins with SAVE, the parsed entry is stored in the List saveftpfiles */
            "Name      VV.MM   Created       Changed      Size  Init   Mod   Id",
            "SAVE03    01.03 2002/09/12 2002/10/11 09:37    11    11     0 KIL001",
            "SAVE04                                                              ", // no statistics
            "TBSHELF1  01.03 2002/09/12 2002/10/11 09:37    11    11     0 KIL001",
            "TBSHELF2  01.03 2002/09/12 2002/10/11 09:37    11    11     0 KIL001",
            "TBSHELF3  01.03 2002/09/12 2002/10/11 09:37    11    11     0 KIL001",
            "TBSHELF4  01.03 2002/09/12 2002/10/11 09:37    11    11     0 KIL001"
        ]
        let parser = MVSFTPEntryParser()
        parser.setType(MVSFTPEntryParser.MEMBER_LIST_TYPE)
        parser.setRegex(MVSFTPEntryParser.MEMBER_LIST_REGEX)
        for (sample in goodsamples) {
            let f = parser.parseFTPEntry(sample)
            @Assert(f.isSome())
            @Assert(!f.getOrThrow().getName().isEmpty())
        }
    }

    @TestCase
    public func testParseFieldsOnDirectory() {
        let parser = MVSFTPEntryParser()
        parser.setType(MVSFTPEntryParser.FILE_LIST_TYPE);
        parser.setRegex(MVSFTPEntryParser.FILE_LIST_REGEX);

        var f = parser.parseFTPEntry(
            "SAVE01 3390   2004/06/23  1    1  FB     128  6144  PO    INCOMING.RPTBM024.D061704")
        @Assert(f.isSome())
        var file = f.getOrThrow()
        @Assert(file.isDirectory())
        @Assert("INCOMING.RPTBM024.D061704", file.getName())

        f = parser.parseFTPEntry("SAVE02 3390   2004/06/23  1    1  FB     128  6144  PO-E  INCOMING.RPTBM025.D061704")
        @Assert(f.isSome())
        file = f.getOrThrow()
        @Assert(file.isDirectory())
        @Assert("INCOMING.RPTBM025.D061704", file.getName())
    }

    @TestCase
    public func testParseFieldsOnFile() {
        let parser = MVSFTPEntryParser()
        parser.setRegex(MVSFTPEntryParser.FILE_LIST_REGEX)
        parser.setType(MVSFTPEntryParser.FILE_LIST_TYPE)

        var f = parser.parseFTPEntry(
            "SAVE00 3390   2004/06/23  1    1  FB     128  6144  PS    INCOMING.RPTBM023.D061704");
        @Assert(f.isSome())
        var file = f.getOrThrow()

        @Assert(file.isFile())
        @Assert("INCOMING.RPTBM023.D061704", file.getName())
        @Assert(file.getTimestamp().isNone())

        parser.setType(MVSFTPEntryParser.MEMBER_LIST_TYPE)
        parser.setRegex(MVSFTPEntryParser.MEMBER_LIST_REGEX)
        f = parser.parseFTPEntry("SAVE03    01.03 2002/09/12 2002/10/11 09:37    11    11     0 KIL001")
        @Assert(f.isSome())
        file = f.getOrThrow()
        @Assert(file.isFile())
        @Assert("SAVE03", file.getName())
        @Assert(file.getTimestamp().isSome())

        f = parser.parseFTPEntry("SAVE04                                                              ")
        @Assert(f.isSome())
        file = f.getOrThrow()
        @Assert(file.isFile())
        @Assert("SAVE04", file.getName())
        @Assert(file.getTimestamp().isNone())
    }

    @TestCase
    public func testUnixListings() {
        let parser = MVSFTPEntryParser()
        let list = LinkedList<String>()
        list.append("total 1234")
        list.append("-rwxr-xr-x   2 root     root         4096 Mar  2 15:13 zxbox")
        list.append("drwxr-xr-x   2 root     root         4096 Aug 24  2001 zxjdbc")
        parser.preParse(list)
        for (test in list) {
            let file = parser.parseFTPEntry(test)
            @Assert(file.isSome())
            var f = file.getOrThrow()
            @Assert(!f.getName().isEmpty())
            @Assert(!f.getGroup().isEmpty())
            @Assert(!f.getUser().isEmpty())
        }
    }

    @TestCase
    public func testPreparse() {
        let parser = MVSFTPEntryParser()
        let list = LinkedList<String>()
        list.append("Volume Unit    Referred Ext Used Recfm Lrecl BlkSz Dsorg Dsname")
        list.append("B10142 3390   2006/03/20  2   31  F       80    80  PS   MDI.OKL.WORK")
        parser.preParse(list)
        @Assert(MVSFTPEntryParser.FILE_LIST_TYPE, parser.getType())

        list.clear()
        list.append("Name      VV.MM   Created       Changed      Size  Init   Mod   Id")
        list.append("TBSHELF   01.03 2002/09/12 2002/10/11 09:37    11    11     0 KIL001")
        parser.preParse(list)
        @Assert(MVSFTPEntryParser.MEMBER_LIST_TYPE, parser.getType())

        list.clear()
        list.append("IBMUSER1  JOB01906  OUTPUT    3 Spool Files")
        parser.preParse(list)
        @Assert(MVSFTPEntryParser.JES_LEVEL_1_LIST_TYPE, parser.getType())

        list.clear()
        list.append("JOBNAME  JOBID    OWNER    STATUS CLASS")
        list.append("IBMUSER1 JOB01906 IBMUSER  OUTPUT A        RC=0000 3 spool files")
        list.append("IBMUSER  TSU01830 IBMUSER  OUTPUT TSU      ABEND=522 3 spool files")
        parser.preParse(list)
        @Assert(MVSFTPEntryParser.JES_LEVEL_2_LIST_TYPE, parser.getType())
    }
}

@Test
class NetwareFTPEntryParserTest {
    @TestCase
    public func testGoodEntries(): Unit {
        let goodsamples = [
            "d [-----F--] SCION_SYS                         512 Apr 13 23:52 SYS",
            "d [----AF--]          0                        512 Feb 22 17:32 _ADMIN",
            "d [-W---F--] SCION_VOL2                        512 Apr 13 23:12 VOL2",
            "- [RWCEAFMS] rwinston                        19968 Mar 12 15:20 Executive Summary.doc",
            "d [RWCEAFMS] rwinston                          512 Nov 24  2005 Favorites"
        ]

        let parser = NetwareFTPEntryParser()
        for (sample in goodsamples) {
            let f = parser.parseFTPEntry(sample)
            @Assert(f.isSome())
            @Assert(f.getOrThrow().getTimestamp().isSome())
        }
    }

    @TestCase
    public func testBadEntries(): Unit {
        let badsamples = [
            "a [-----F--] SCION_SYS                         512 Apr 13 23:52 SYS",
            "a [-----F--] SCION_SYS                         512 Apr 13 23:99 SYS",
            "d [----AF--]          0                        512 10-04-2001 _ADMIN"
        ]

        let parser = NetwareFTPEntryParser()
        for (sample in badsamples) {
            let f = parser.parseFTPEntry(sample)
            @Assert(f.isNone())
        }
    }

    @TestCase
    public func testParseFieldsOnDirectory() {
        let file = NetwareFTPEntryParser().parseFTPEntry(
            "d [-W---F--] testUser                        512 Apr 13 23:12 testFile")

        @Assert(file.isSome())
        let f = file.getOrThrow()
        @Assert("testFile", f.getName())
        @Assert(512, f.getSize())
        @Assert("testUser", f.getUser())
        @Assert(f.isDirectory())
        @Assert(f.getTimestamp().isSome())
        let now = DateTime.now()
        var t = DateTime.of(year: now.year, month: 4, dayOfMonth: 13, hour: 23, minute: 12)
        if (t > now) {
            t = t.addYears(-1)
        }
        @Assert(t, f.getTimestamp().getOrThrow())
    }

    @TestCase
    public func testParseFieldsOnFile() {
        let file = NetwareFTPEntryParser().parseFTPEntry(
            "- [R-CEAFMS] rwinston                        19968 Mar 12 15:20 Document name with spaces.doc")
        @Assert(file.isSome())
        let f = file.getOrThrow()
        @Assert("Document name with spaces.doc", f.getName())
        @Assert(19968, f.getSize())
        @Assert("rwinston", f.getUser())
        @Assert(f.isFile())

        @Assert(f.hasPermission(FTPFile.USER_ACCESS, FTPFile.READ_PERMISSION))
        @Assert(!f.hasPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION))

        @Assert(f.getTimestamp().isSome())
        let now = DateTime.now()
        var t = DateTime.of(year: now.year, month: 3, dayOfMonth: 12, hour: 15, minute: 20)
        if (t > now) {
            t = t.addYears(-1)
        }
        @Assert(t, f.getTimestamp().getOrThrow())
    }
}

@Test
class OS2FTPEntryParserTest {
    @TestCase
    public func testGoodEntries(): Unit {
        let goodsamples = [
            "     0           DIR   12-30-97   12:32  jbrekke",
            "     0           DIR   11-25-97   09:42  junk",
            "     0           DIR   05-12-97   16:44  LANGUAGE",
            "     0           DIR   05-19-97   12:56  local",
            "     0           DIR   05-12-97   16:52  Maintenance Desktop",
            "     0           DIR   05-13-97   10:49  MPTN",
            "587823    RSA    DIR   01-08-97   13:58  OS2KRNL",
            " 33280      A          02-09-97   13:49  OS2LDR",
            "     0           DIR   11-28-97   09:42  PC",
            "149473      A          11-17-98   16:07  POPUPLOG.OS2",
            "     0           DIR   05-12-97   16:44  PSFONTS",
            "     0           DIR   05-19-2000 12:56  local"
        ]

        let parser = OS2FTPEntryParser()
        for (sample in goodsamples) {
            let f = parser.parseFTPEntry(sample)
            @Assert(f.isSome())
            if (f.getOrThrow().getTimestamp().isNone()) {
                println(sample)
            }
            @Assert(f.getOrThrow().getTimestamp().isSome())
        }
    }

    @TestCase
    public func testBadEntries(): Unit {
        let badsamples = [
            "                 DIR   12-30-97   12:32  jbrekke",
            "     0    rsa    DIR   11-25-97   09:42  junk",
            "     0           dir   05-12-97   16:44  LANGUAGE",
            "     0           DIR   13-05-97   25:49  MPTN",
            "587823    RSA    DIR   Jan-08-97   13:58  OS2KRNL",
            " 33280      A          1997-02-03  13:49  OS2LDR",
            "12-05-96  05:03PM       <DIR>          absoft2",
            "11-14-97  04:21PM                  953 AUDITOR3.INI"
        ]

        let parser = OS2FTPEntryParser()
        for (sample in badsamples) {
            let f = parser.parseFTPEntry(sample)
            @Assert(f.isNone()||f.getOrThrow().getTimestamp().isNone())
        }
    }

    @TestCase
    public func testParseFieldsOnDirectory() {
        let f = OS2FTPEntryParser().parseFTPEntry("     0           DIR   11-28-97   09:42  PC")
        @Assert(f.isSome())
        let dir = f.getOrThrow()
        @Assert(dir.isDirectory())
        @Assert(0, dir.getSize())
        @Assert("PC", dir.getName())
        @Assert(dir.getTimestamp().isSome())
        @Assert(DateTime.of(year: 1997, month: 11, dayOfMonth: 28, hour: 9, minute: 42), dir.getTimestamp().getOrThrow())
    }

    @TestCase
    public func testParseFieldsOnFile() {
        let f = OS2FTPEntryParser().parseFTPEntry("5000000000      A          11-17-98   16:07  POPUPLOG.OS2")
        @Assert(f.isSome())
        let file = f.getOrThrow()
        @Assert( file.isFile())
        @Assert(5000000000, file.getSize())
        @Assert("POPUPLOG.OS2", file.getName())
        @Assert(file.getTimestamp().isSome())
        @Assert(DateTime.of(year: 1998, month: 11, dayOfMonth: 17, hour: 16, minute: 7), file.getTimestamp().getOrThrow())
    }
}

@Test
class OS400FTPEntryParserTest {
    private func getParser() {
        return CompositeFileEntryParser([OS400FTPEntryParser(), UnixFTPEntryParser()])
    }

    @TestCase
    public func testGoodEntries(): Unit {
        let goodsamples = [
            [
                "PEP              4019 04/03/18 18:58:16 *STMF      einladung.zip",
                "PEP               422 04/03/24 14:06:26 *STMF      readme",
                "PEP              6409 04/03/24 14:06:29 *STMF      build.xml",
                "PEP             36864 04/03/24 14:06:34 *DIR       dir1/",
                "PEP             36864 04/03/24 14:06:47 *DIR       zdir2/",
                "QPGMR                                   *MEM       RPGUNITC1.FILE/RUCALLTST.MBR",
                "QPGMR        16347136 29.06.13 15:45:09 *FILE      RPGUNIT.SAVF"
            ],
            [
                "----rwxr-x   1 PEP      0           4019 Mar 18 18:58 einladung.zip",
                "----rwxr-x   1 PEP      0            422 Mar 24 14:06 readme",
                "----rwxr-x   1 PEP      0           8492 Apr 07 07:13 build.xml",
                "d---rwxr-x   2 PEP      0          45056 Mar 24 14:06 dir1",
                "d---rwxr-x   2 PEP      0          45056 Mar 24 14:06 zdir2"
            ]
        ]

        for (gss in goodsamples) {
            let parser = getParser()
            for (sample in gss) {
                let f = parser.parseFTPEntry(sample)
                @Assert(f.isSome())
            }
        }
    }

    @TestCase
    public func testBadEntries(): Unit {
        let badsamples = [
            [
                "PEP              4019 04/03/18 18:58:16 STMF       einladung.zip",
                "PEP               422 03/24 14:06:26 *STMF      readme",
                "PEP              6409 04/03/24 30:06:29 *STMF      build.xml",
                "PEP USR         36864 04/03/24 14:06:34 *DIR       dir1/",
                "PEP             3686404/03/24 14:06:47 *DIR       zdir2/"
            ],
            [
                "----rwxr-x   1PEP       0           4019 Mar 18 18:58 einladung.zip",
                "----rwxr-x   1 PEP      0  xx        422 Mar 24 14:06 readme",
                "----rwxr-x   1 PEP      0           8492 Apr 07 30:13 build.xml",
                "d---rwxr-x   2 PEP      0          45056Mar 24 14:06 zdir2"
            ]
        ]

        for (gss in badsamples) {
            let parser = getParser()
            for (sample in gss) {
                let f = parser.parseFTPEntry(sample)
                @Assert(f.isNone()||f.getOrThrow().getTimestamp().isNone())
            }
        }
    }

    @TestCase
    public func testParseFieldsOnDirectory() {
        let file = getParser().parseFTPEntry("PEP             36864 04/03/24 14:06:34 *DIR       dir1/")
        @Assert(file.isSome())
        let f = file.getOrThrow()
        @Assert(f.isDirectory())
        @Assert("PEP", f.getUser())
        @Assert("dir1", f.getName())
        @Assert(36864, f.getSize())

        @Assert(f.getTimestamp().isSome())
        @Assert(DateTime.of(year: 2004, month: 3, dayOfMonth: 24, hour: 14, minute: 6, second: 34), f.getTimestamp().getOrThrow())
    }

    @TestCase
    public func testParseFieldsOnFile() {
        let file = getParser().parseFTPEntry("PEP              5000000000 04/03/24 14:06:29 *STMF      build.xml");
        @Assert(file.isSome())
        let f = file.getOrThrow()
        @Assert(f.isFile())
        @Assert("PEP", f.getUser())
        @Assert("build.xml", f.getName())
        @Assert(5000000000, f.getSize())
        @Assert(f.getTimestamp().isSome())
        @Assert(DateTime.of(year: 2004, month: 3, dayOfMonth: 24, hour: 14, minute: 6, second: 29), f.getTimestamp().getOrThrow())
    }

    @TestCase
    public func testParseFileNameWithSpaces() {
        let file = getParser().parseFTPEntry("MYUSER              3 06/12/21 12:00:00 *STMF      file with space.txt");
        @Assert(file.isSome())
        let f = file.getOrThrow()
        @Assert(f.isFile())
        @Assert("file with space.txt", f.getName())
    }
}

@Test
class VMSFTPEntryParserTest {
    private func getParser() {
        return VMSFTPEntryParser()
    }
    private func getVersioningParser() {
        return VMSFTPEntryParser(true)
    }

    private func checkPermisions(dir: FTPFile, octalPerm: Int64): Unit {
        var permMask = 1 << 8
        @Assert((permMask & octalPerm) != 0, dir.hasPermission(FTPFile.USER_ACCESS, FTPFile.READ_PERMISSION))
        permMask >>= 1
        @Assert((permMask & octalPerm) != 0, dir.hasPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION))
        permMask >>= 1
        @Assert((permMask & octalPerm) != 0, dir.hasPermission(FTPFile.USER_ACCESS, FTPFile.EXECUTE_PERMISSION))
        permMask >>= 1
        @Assert((permMask & octalPerm) != 0, dir.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.READ_PERMISSION))
        permMask >>= 1
        @Assert((permMask & octalPerm) != 0, dir.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.WRITE_PERMISSION))
        permMask >>= 1
        @Assert((permMask & octalPerm) != 0,dir.hasPermission(FTPFile.GROUP_ACCESS, FTPFile.EXECUTE_PERMISSION))
        permMask >>= 1
        @Assert((permMask & octalPerm) != 0, dir.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.READ_PERMISSION))
        permMask >>= 1
        @Assert((permMask & octalPerm) != 0, dir.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.WRITE_PERMISSION))
        permMask >>= 1
        @Assert((permMask & octalPerm) != 0, dir.hasPermission(FTPFile.WORLD_ACCESS, FTPFile.EXECUTE_PERMISSION))
    }

    @TestCase
    public func testParseFieldsOnDirectory() {
        var f = getParser().parseFTPEntry(
            "DATA.DIR;1               1/9           2-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,RE)")
        @Assert(f.isSome())
        var dir = f.getOrThrow()
        @Assert( dir.isDirectory())
        @Assert("DATA.DIR", dir.getName())
        @Assert(512, dir.getSize())
        @Assert(dir.getTimestamp().isSome())
        @Assert(DateTime.of(year: 1998, month: 6, dayOfMonth: 2, hour: 7, minute: 32, second: 4), dir.getTimestamp().getOrThrow())
        @Assert("GROUP", dir.getGroup())
        @Assert("OWNER", dir.getUser())
        checkPermisions(dir, 0o775)

        f = getParser().parseFTPEntry(
            "DATA.DIR;1               1/9           2-JUN-1998 07:32:04  [TRANSLATED]    (RWED,RWED,,RE)")
        @Assert(f.isSome())
        dir = f.getOrThrow()
        @Assert( dir.isDirectory())
        @Assert("DATA.DIR", dir.getName())
        @Assert(512, dir.getSize())
        @Assert(dir.getTimestamp().isSome())
        @Assert(DateTime.of(year: 1998, month: 6, dayOfMonth: 2, hour: 7, minute: 32, second: 4),  dir.getTimestamp().getOrThrow())
        @Assert("",dir.getGroup())
        @Assert("TRANSLATED", dir.getUser())
        checkPermisions(dir, 0o705)
    }

    @TestCase
    public func testParseFieldsOnFile() {
        var f = getParser().parseFTPEntry(
            "1-JUN.LIS;1              9/9           2-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RW,R)")
        @Assert(f.isSome())
        var file = f.getOrThrow()
        @Assert(file.isFile())
        @Assert("1-JUN.LIS", file.getName())
        @Assert(9 * 512, file.getSize())
        @Assert(file.getTimestamp().isSome())
        @Assert(DateTime.of(year: 1998, month: 6, dayOfMonth: 2, hour: 7, minute: 32, second: 4),  file.getTimestamp().getOrThrow())
        @Assert("GROUP", file.getGroup())
        @Assert("OWNER", file.getUser())
        checkPermisions(file, 0o764)

        f = getParser().parseFTPEntry(
            "1-JUN.LIS;1              9/9           2-JUN-1998 07:32:04  [TRANSLATED]    (RWED,RD,,)")
        file = f.getOrThrow()
        @Assert( file.isFile())
        @Assert("1-JUN.LIS", file.getName())
        @Assert(9 * 512, file.getSize())
        @Assert(file.getTimestamp().isSome())
        @Assert(DateTime.of(year: 1998, month: 6, dayOfMonth: 2, hour: 7, minute: 32, second: 4),  file.getTimestamp().getOrThrow())
        @Assert("",file.getGroup())
        @Assert("TRANSLATED", file.getUser())
        checkPermisions(file, 0o400)
    }

    private func assertFileInListing(files: Array<FTPFile>, name: String) {
        var fileInListing = false
        for (f in files) {
            if (f.getName() == name) {
                fileInListing = true
                break
            }
        }
        @Assert(fileInListing)
    }

    private func assertFileNotInListing(files: Array<FTPFile>, name: String) {
        for (f in files) {
            @Assert(f.getName() != name)
        }
    }

    @TestCase
    public func testWholeListParse() {
        let fullList = "Directory USER1:[TEMP]\r\n\r\n" +
            "1-JUN.LIS;1              9/9           2-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,RE)\r\n" +
            "2-JUN.LIS;1              9/9           2-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,)\r\n" +
            "3-JUN.LIS;1              9/9           3-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,)\r\n" +
            "3-JUN.LIS;4              9/9           7-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,)\r\n" +
            "3-JUN.LIS;2              9/9           4-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,)\r\n" +
            "3-JUN.LIS;3              9/9           6-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,)\r\n" +
            "\r\nTotal 6 files"
        let parser = VMSFTPEntryParser()
        let engine = FTPListParseEngine(parser)
        let ins = ByteArrayStream()
        ins.write(fullList.toArray())
        engine.readServerList(ins)
        let files = engine.getFiles()
        @Assert(6, files.size)
        assertFileInListing(files, "2-JUN.LIS")
        assertFileInListing(files, "3-JUN.LIS")
        assertFileInListing(files, "1-JUN.LIS")
        assertFileNotInListing(files, "1-JUN.LIS;1")
    }

    @TestCase
    public func testWholeListParseWithVersioning() {
        let fullList = "Directory USER1:[TEMP]\r\n\r\n" +
            "1-JUN.LIS;1              9/9           2-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,RE)\r\n" +
            "2-JUN.LIS;1              9/9           2-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,)\r\n" +
            "3-JUN.LIS;1              9/9           3-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,)\r\n" +
            "3-JUN.LIS;4              9/9           7-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,)\r\n" +
            "3-JUN.LIS;2              9/9           4-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,)\r\n" +
            "3-JUN.LIS;3              9/9           6-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,)\r\n" +
            "\r\nTotal 6 files"
        let parser = VMSFTPEntryParser(true)
        let engine = FTPListParseEngine(parser)
        let ins = ByteArrayStream()
        ins.write(fullList.toArray())
        engine.readServerList(ins)
        let files = engine.getFiles()

        @Assert(3, files.size)
        assertFileInListing(files, "1-JUN.LIS;1")
        assertFileInListing(files, "2-JUN.LIS;1")
        assertFileInListing(files, "3-JUN.LIS;4")
        assertFileNotInListing(files, "3-JUN.LIS;1")
        assertFileNotInListing(files, "3-JUN.LIS")
    }
}
