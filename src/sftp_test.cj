
from std import unittest.*
from std import unittest.testmacro.*

@Test
class Tests {
    @TestCase
    func testsftp() {
        var _sftp = Sftp()
        _sftp.connect("192.168.11.131", 22, "zsz", "123456")
        _sftp.mkDir("/home/zsz/sftp")
        _sftp.put("D:\\code\\word.txt", "/home/zsz/sftp/word.txt")

        var a = _sftp.ls("/home/zsz/sftp")
        println(a)
        var b = _sftp.lsDirs("/home/zsz/sftp")
        println(b)
        var c = _sftp.lsFiles("/home/zsz/sftp")
        println(c)
        var d = _sftp.lsEntries("/home/zsz/sftp")
        println(d)
        println(d[0].attrs.isReg())
        println(d[0].attrs.isDir())
        println(d[0].attrs.isBlk())
        println(d[0].attrs.isFifo())
        println(d[0].attrs.isLink())
        println(d[0].attrs.isSock())
        println(d[0].attrs.getAtime())
        println(d[0].attrs.getMtime())
        println(d[0].attrs.getPermissionsString())

        _sftp.get("/home/zsz/sftp/word.txt", "D:\\code\\word.txt")
        _sftp.delFile("/home/zsz/sftp/word.txt")
        _sftp.mkDir("/home/zsz/sftp/sftp2")
        _sftp.mkDir("/home/zsz/sftp/sftp2/sftp3")
        _sftp.recursiveDownloadFolder("/home/zsz/sftp", "D:\\code")
        _sftp.delDir("/home/zsz/sftp")

        _sftp.disconnect()
        Sftp.cleanup()

    }
}


