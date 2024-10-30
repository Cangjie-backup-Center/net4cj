package ftp

import commonsNet.ftp.*
import commonsNet.PrintCommandListener
import std.fs.*

main() {
    let ftp = FTPClient()
    // ftp.addProtocolCommandListener(PrintCommandListener())
    ftp.configure(FTPClientConfig(FTPClientConfig.SYST_UNIX))

    //连接和登录
    ftp.connect("127.0.0.1")
    ftp.login("anonymous", "")

    //上传
    ftp.storeFile("/upload/license.txt", File.openRead("../LICENSE"))
    println(File.readFrom("../LICENSE").size)

    //下载
    ftp.retrieveFile("/upload/license.txt", File("./ftp_test_download", OpenOption.CreateOrTruncate(false)))
    println(File.readFrom("./ftp_test_download").size)

    //获取信息
    let files = ftp.listFiles("/upload/license.txt")
    println(files.size)
    for (f in files) {
        println(f.toFormattedString())
    }

    //删除
    File.delete("./ftp_test_download")
    ftp.deleteFile("/upload/license.txt")

    ftp.disconnect()
    return 0
}