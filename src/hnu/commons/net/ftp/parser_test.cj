package hnu.commons.net.ftp

from std import unittest.*
from std import unittest.testmacro.*

@Test
class ParserTest {
    @TestCase
    public func mlsxTest(): Unit {
        let entry = "size=4096;modify=20100313224553;perm=;type=dir;unique=811U282598;UNIX.group=500;UNIX.mode=0700;UNIX.owner=500; subversion"
        let parser = MLSxEntryParser.getInstance()
        let file = parser.parseFTPEntry(entry)
        @Assert(file.isSome())
    }
}

@Test
class UnixParserTest {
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
            println(sample)
            @Assert(parser.parseFTPEntry(sample).isSome())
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
