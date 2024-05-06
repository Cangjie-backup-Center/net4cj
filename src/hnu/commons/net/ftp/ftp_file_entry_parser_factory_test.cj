package hnu.commons.net.ftp

from std import unittest.*
from std import unittest.testmacro.*

@Test
class DefaultFTPFileEntryParserFactoryTest {
    @TestCase
    public func testDefaultParserFactory() {
        let factory = DefaultFTPFileEntryParserFactory()

        var parser: FTPFileEntryParser = factory.createFileEntryParser("unix")
        @Assert(parser is UnixFTPEntryParser)

        parser = factory.createFileEntryParser("UNIX")
        @Assert(parser is UnixFTPEntryParser)
        @Assert(false, ((parser as UnixFTPEntryParser).getOrThrow()).trimLeadingSpaces)

        parser = factory.createFileEntryParser("UNIX_LTRIM")
        @Assert(parser is UnixFTPEntryParser)
        @Assert(true, ((parser as UnixFTPEntryParser).getOrThrow()).trimLeadingSpaces)

        parser = factory.createFileEntryParser("Unix")
        @Assert(parser is  UnixFTPEntryParser)

        parser = factory.createFileEntryParser("EnterpriseUnix")
        @Assert(parser is UnixFTPEntryParser)
        @Assert(false, parser is EnterpriseUnixFTPEntryParser)

        // works because contains the expression "Unix"
        parser = factory.createFileEntryParser("UnixFTPEntryParser")
        @Assert(parser is UnixFTPEntryParser)

        try {
            parser = factory.createFileEntryParser("NT")
            @Assert("Exception should have been thrown. \"NT\" is not a recognized key", "")
        } catch (pie: ParserInitializationException) {
            @Assert(pie.message.contains("Unknown parser type:"))
        }

        parser = factory.createFileEntryParser("WindowsNT")
        @Assert(parser is CompositeFileEntryParser)

        parser = factory.createFileEntryParser("ThigaVMSaMaJig")
        @Assert(parser is VMSFTPEntryParser)

        parser = factory.createFileEntryParser("OS/2")
        @Assert(parser is OS2FTPEntryParser)

        parser = factory.createFileEntryParser("OS/400")
        @Assert(parser is CompositeFileEntryParser)

        parser = factory.createFileEntryParser("AS/400")
        @Assert(parser is CompositeFileEntryParser)

        // Added test to make sure it handles the Unix systems that were
        // compiled with OS as "UNKNOWN". This test validates that the
        // check is case-insensitive.
        parser = factory.createFileEntryParser("UNKNOWN Type: L8")

        try {
            parser = factory.createFileEntryParser("OS2FTPFileEntryParser")
            @Assert("Exception should have been thrown. \"OS2FTPFileEntryParser\" is not a recognized key", "")
        } catch (pie: ParserInitializationException) {
            @Assert(pie.message.contains("Unknown parser type:"))
        }
    }
}
