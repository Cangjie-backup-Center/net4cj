package smtp

import commonsNet.smtp.*
import commonsNet.PrintCommandListener
import net.tls.CertificateVerifyMode

let user = "user@example.com"
let password = "123"
let mailhost = "127.0.0.1"

main() {
    let client = AuthenticatingSMTPClient(true)   // true-隐式模式/false-显式模式
    client.setVerifyMode(CertificateVerifyMode.TrustAll)
    // client.addProtocolCommandListener(PrintCommandListener())

    //连接登录，身份认证
    client.connect(mailhost, 465)  
    client.elogin()
    client.auth(SMTP_AUTH_METHOD.LOGIN, user, password) // 使用用户名密码进行认证

    //设置发送者和接收者
    println(client.setSender(user))
    println(client.addRecipient(user))

    //发送信息
    let header = SimpleSMTPHeader("from","to","subject")
    try (writer = client.sendMessageData().getOrThrow()) {
        writer.write(header.toString())
        writer.write("test smtp")
    }
    println(client.completePendingCommand())   //接收来自服务器的完成回复

    client.logout()
    client.disconnect()
    return 0
}