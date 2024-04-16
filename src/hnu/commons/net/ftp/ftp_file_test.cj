package hnu.commons.net.ftp

from std import time.*
from std import format.*
from std import unittest.*
from std import unittest.testmacro.*

@Test
class FTPFileTest {
    @TestCase
    public func testGetTimestampInstant():Unit {
        var file = FTPFile()

        file.setType(FTPFile.FILE_TYPE);
        file.setSize(32767);
        file.setUser("Apache");
        file.setGroup("Apache Group");
        file.setName("virus.bat");

        let _timestamp = TimeZone.load("UTC")
        var t = DateTime.of(year: 1969, month: 7, dayOfMonth: 16,hour: 13, minute: 32, second: 0, timeZone: _timestamp)
        file.setTimestamp(t)
        file.setPermission(FTPFile.USER_ACCESS, FTPFile.READ_PERMISSION, true);
        file.setPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION, true);
        file.setPermission(FTPFile.USER_ACCESS, FTPFile.EXECUTE_PERMISSION, true);
        //println(file.toFormattedString())
        let formattedString = file.toFormattedString("GMT")
        println(formattedString)

        @Assert(formattedString.startsWith("-"))
        @Assert(formattedString[1..4],"rwx")
        @Assert(formattedString.contains(file.getUser()))
        @Assert(formattedString.contains(file.getGroup()))
        @Assert(formattedString.contains(file.getSize().format("8")))
        @Assert(formattedString.contains("1969-07-16 13:32:00"))
        @Assert(formattedString.contains("GMT"))
        @Assert(formattedString.contains(file.getName()))
        
    }
}