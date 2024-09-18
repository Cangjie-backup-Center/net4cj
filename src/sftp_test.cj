package sftp

import std.console.*
import std.sync.*
import std.time.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
class Tests {
    @TestCase
    func testsftp() {
        var _sftp = Sftp()
        _sftp.connect("ip地址", 22, "用户名", "用户密码")
        let path = "/home/zsz/sftp"
        _sftp.mkDir(path)
        _sftp.put("./cjpm.toml", path + "/cjpm_upload.toml")

        _sftp.ls(path)
        _sftp.lsDirs(path)
        _sftp.lsFiles(path)
        var d = _sftp.lsEntries(path)

        println(d)
        @Assert(d[0].attrs.isReg())
        @Assert(d[0].attrs.isDir(), false)

        @Assert(d[0].attrs.isBlk(), false)
        @Assert(d[0].attrs.isFifo(), false)
        @Assert(d[0].attrs.isLink(), false)
        @Assert(d[0].attrs.isSock(), false)
        @Assert(d[0].attrs.getPermissionsString(),"-rw-r--r--")

        _sftp.get(path + "/cjpm_upload.toml", "./cjpm_download.toml")
        _sftp.delFile(path + "/cjpm_upload.toml")
        _sftp.mkDir(path + "/sftp2")
        d = _sftp.lsEntries(path)
        println(d)
        @Assert(d[0].attrs.isReg(), false)
        @Assert(d[0].attrs.isDir())

        _sftp.recursiveDownloadFolder(path, "./download_dir")

        _sftp.delDir(path)
        _sftp.disconnect()
        Sftp.cleanup()
    }
}
