package pop3

import commonsNet.pop3.*
import commonsNet.PrintCommandListener

let user = "user@example.com"
let password = "123"
let mailhost = "127.0.0.1"

main() {
    let client = POP3Client()
    // client.addProtocolCommandListener(PrintCommandListener())

    //连接和登录
    client.connect(mailhost)
    println(client.getState()==POP3.AUTHORIZATION_STATE)   // 获取当前POP3客户端状态
    client.login(user, password)

    // 列出所有邮件信息
    let msg = client.listMessages()
    println("邮件总数:"+ msg.getOrThrow().size.toString())

    // 查看指定邮件内容
    let reader = client.retrieveMessage(1).getOrThrow()
    while(let Some(line) <-reader.readln()){
        println(line)
    }
    reader.close()

    // 从POP3服务器删除指定邮件
    client.deleteMessage(1)

    client.disconnect()
    return 0
}