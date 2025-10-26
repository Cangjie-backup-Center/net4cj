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
    ftp.storeFile("/upload/license.txt", File("../LICENSE",Read))
    println("upload size is "+ File.readFrom("../LICENSE").size.toString())
    ftp.storeFile("/upload/relicense.txt", File("../LICENSE",Read))

    //下载
    ftp.retrieveFile("/upload/license.txt", File("./ftp_test_download", OpenMode.Write))
    println("download size is "+File.readFrom("./ftp_test_download").size.toString())

    //获取信息
    let files = ftp.listFiles("/upload/license.txt")
    println(files.size)

    for (f in ftp.listFiles()) {
     println(f.toFormattedString())
    }

    //删除
    remove("./ftp_test_download")
    
    ftp.deleteFile("/upload/license.txt")

    println("after remove:")
    for (f in files) {
        println(f.toFormattedString())
    }

    ftp.disconnect()
    return 0
}