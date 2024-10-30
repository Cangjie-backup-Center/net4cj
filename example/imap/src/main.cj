package imap

import commonsNet.imap.*
import commonsNet.PrintCommandListener

let user = "user@example.com"
let password = "123"
let mailhost = "127.0.0.1"

main() {
    let client = IMAPClient()
    // client.addProtocolCommandListener(PrintCommandListener())

    //连接和登录
    client.connect(mailhost)
    client.login(user, password)

    // 列出邮箱（文件夹）
    client.list("", "*")
    println(client.getReplyString())

    // 查看邮箱（只读）
    client.examine("inbox")

    // 选择收件箱
    client.select("inbox")

    // 获取信息状态（信息范围）
    client.status("inbox", STATUS_DATA_ITEMS.MESSAGES)

    // 获取指定信息内容
    client.fetch("1", "(INTERNALDATE BODY.PEEK[])")
    println(client.getReplyString())

    client.disconnect()
    return 0
}