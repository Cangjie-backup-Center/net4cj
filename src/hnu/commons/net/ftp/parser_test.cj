package hnu.commons.net.ftp

from std import unittest.*
from std import unittest.testmacro.*

@Test
class ParserTest {
    @TestCase
    public func mlsxTest(): Unit {
        let entry ="size=4096;modify=20100313224553;perm=;type=dir;unique=811U282598;UNIX.group=500;UNIX.mode=0700;UNIX.owner=500; subversion"
        let parser = MLSxEntryParser.getInstance()
        let file = parser.parseFTPEntry(entry)
        println(file.getOrThrow().toFormattedString())
    }
}
