package sftp

import std.console.*
import std.sync.*
import std.time.*
import std.unittest.*
import std.unittest.testmacro.*
import std.random.Random
import std.format.Formatter
import std.fs.Directory

@Test
class SftpTest {
    private let addrs = "192.168.108.128"
    private let username = ""
    private let password = ""
    private let path = "/tmp/sftp_test_${Random().nextInt32().format("x")}"

    @TestCase
    func testSftp() {
        let sftp = Sftp()
        sftp.connect(addrs, username, password)

        @Assert(sftp.mkDir(path))
        sftp.put("./cjpm.toml", path + "/cjpm_upload.toml")

        @Assert(sftp.ls(path).size,1)
        @Assert(sftp.lsFiles(path).size,1)
        @Assert(sftp.lsDirs(path).isEmpty())

        let entrys = sftp.lsEntries(path)
        let entry = entrys[0]
        @Assert(entry.attrs.isReg())
        @Assert(entry.attrs.isDir(), false)
        @Assert(entry.attrs.isBlk(), false)
        @Assert(entry.attrs.isFifo(), false)
        @Assert(entry.attrs.isLink(), false)
        @Assert(entry.attrs.isSock(), false)
        @Assert(entry.attrs.getPermissionsString(),"-rw-r--r--")

        sftp.mkDir(path + "/sub_dir")
        @Assert(sftp.isDir(path + "/sub_dir"))
        
        let entrys2 = sftp.lsEntries(path)
        println(entrys2)
        @Assert(entrys2.size , 2)

        sftp.recursiveDownloadFolder(path, "./sftp_test_tmp/download_dir")
        sftp.get(path + "/cjpm_upload.toml", "./sftp_test_tmp/cjpm_download.toml")

        sftp.delFile(path + "/cjpm_upload.toml")
        sftp.delDir(path)
        sftp.disconnect()
        Sftp.cleanup()

        Directory.delete("./sftp_test_tmp", recursive: true)
    }
}
