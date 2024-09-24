package commonsNet.smtp

import commonsNet.PrintCommandListener
import std.console.Console
import std.unittest.*
import std.unittest.testmacro.*
import std.net.*
import std.time.*
import std.sync.*
import net.tls.CertificateVerifyMode
import net.tls.TlsClientConfig


const user = "hnuzsz123456@sina.com"
const user2 = "hnuzsz123456@sina.com"
const pass = "c5c91031d5dafd0b"
const server = "smtp.sina.com"

@Test
class SMTPClientTest {
    @TestCase
    public func testauth() {
        let client = AuthenticatingSMTPClient(true)
        client.setVerifyMode(CertificateVerifyMode.TrustAll)
        // client.createCommandSupport()
        // client.addProtocolCommandListener(PrintCommandListener(Console.stdOut, true, None, true))
        client.connect(server, 465)
        @Assert(client.elogin("localhost"))
        @Assert(client.auth(SMTP_AUTH_METHOD.LOGIN, user, pass))

        @Assert(client.setSender(user))
        @Assert(client.addRecipient(user))
        let header = SimpleSMTPHeader(user,None,None)
        try (writer = client.sendMessageData().getOrThrow()) {
            writer.write(header.toString())
            writer.write("test smtp")
        }
        @Assert(client.completePendingCommand())
        @Assert(client.sendNoop())
        @Assert(client.logout())
        client.disconnect()
    }

    @TestCase
    public func testauthsendSimpleMessage() {
        let client = AuthenticatingSMTPClient(true)
        client.addProtocolCommandListener(PrintCommandListener(Console.stdOut, true, None, true))
        client.setVerifyMode(CertificateVerifyMode.TrustAll)
        client.connect(server, 465)
        @Assert(client.login())
        @Assert(client.auth(SMTP_AUTH_METHOD.LOGIN, user, pass))
        let header = SimpleSMTPHeader(user,user,"test")
        header.addCC(user2)
        @Assert(client.sendSimpleMessage(user,user,header.toString()+"hello test"))
        @Assert(client.sendSimpleMessage(user,[user],header.toString()+"hello test"))

        // false
        @Assert(!client.sendSimpleMessage("",user,header.toString()+"hello test"))
        @Assert(!client.sendSimpleMessage(user,"",header.toString()+"hello test"))
        @Assert(!client.sendSimpleMessage("",[user],header.toString()+"hello test"))
        @Assert(!client.sendSimpleMessage(user,[],header.toString()+"hello test"))

        client.listHelp("NOOP")
        client.disconnect()
    }

    @TestCase
    public func testauthRelayPath() {
        let client = AuthenticatingSMTPClient(true)
        client.setVerifyMode(CertificateVerifyMode.TrustAll)
        client.connect(server, 465)
        @Assert(client.elogin())
        @Assert(client.auth(SMTP_AUTH_METHOD.LOGIN, user, pass))
        var path = RelayPath(user)
        path.addRelay("163.com")
        path.addRelay("qq.com")
        @Assert(path.toString(),"<@163.com,@qq.com:"+ user +">")

        client.setSender(path)
        client.addRecipient(path)
        client.disconnect()
    }

    @TestCase
    public func testauthExplicit() {
        let client = AuthenticatingSMTPClient()
        client.setTlsConfig(TlsClientConfig())
        client.setVerifyMode(CertificateVerifyMode.TrustAll)
        client.connect(server, 25)
        // client.execTLS()
        @Assert(client.login("localhost"))
        @Assert(client.auth(SMTP_AUTH_METHOD.LOGIN, user, pass))
        client.verify(user)
        client.disconnect()

        let client2 = AuthenticatingSMTPClient(TlsClientConfig())
        client2.setVerifyMode(CertificateVerifyMode.TrustAll)
        client2.connect(server, 25)
        @Assert(client2.elogin("localhost"))
        @Assert(client2.auth(SMTP_AUTH_METHOD.LOGIN, user, pass))
        client2.listHelp()
        @Assert(client2.reset())
        client2.disconnect()

        let client3 = AuthenticatingSMTPClient()
        client3.setVerifyMode(CertificateVerifyMode.TrustAll)
        client3.connect(server, 25)
        @Assert(client3.elogin("localhost"))
        @Assert(!client3.auth(SMTP_AUTH_METHOD.CRAM_MD5, user, pass)) //smtp.qq.com 不支持CRAM_MD5
        client3.disconnect()

        let client4 = AuthenticatingSMTPClient()
        client4.setVerifyMode(CertificateVerifyMode.TrustAll)
        client4.connect(server, 25)
        client4.elogin()
        @Assert(client4.auth(SMTP_AUTH_METHOD.LOGIN, user, pass))
        client4.disconnect()
    }

    @TestCase
    public func testSMTPSClient() {
        let client = SMTPSClient()
        client.setTlsConfig(TlsClientConfig())
        client.setVerifyMode(CertificateVerifyMode.TrustAll)
        client.connect(server, 25)
        client.disconnect()

        let client2 = SMTPSClient(TlsClientConfig())
        client2.setVerifyMode(CertificateVerifyMode.TrustAll)
        client2.connect(server, 25)
        client2.disconnect()
    }

    @TestCase
    public func testreply() {
        let client = AuthenticatingSMTPClient(true)
        // client.addProtocolCommandListener(PrintCommandListener(Console.stdOut, true, None, true))
        client.setVerifyMode(CertificateVerifyMode.TrustAll)
        client.connect(server, 465)
        @Assert(client.elogin("localhost"))
        @Assert(client.auth(SMTP_AUTH_METHOD.LOGIN, user, pass))
        client.noop()
        @Assert(client.getReplyCode(),250)
        @Assert(client.getReplyStrings()[0][0..3],"250")

        @Assert(!SMTPReply.isPositivePreliminary(client.rset()))    
        @Assert(!SMTPReply.isNegativeTransient(client.noop()))      
        @Assert(!SMTPReply.isNegativePermanent(client.help()))       
        client.disconnect()
    }

    @TestCase
    public func testgetEnhancedReplyCode(){
        let client = AuthenticatingSMTPClient()
        spawn {
            let server = TcpServerSocket(bindAt:12399)
            server.bind()
            let socket = server.accept()
            socket.write("220 xxxx.qq.com XMail Esmtp QQ Mail Server.\r\n".toArray())
            socket.write("250-2.1.5 xxxxx \r\n250 xxxx\r\n".toArray())
            sleep(Duration.second * 1)
            server.close()
        }
        // client.createCommandSupport()
        // client.addProtocolCommandListener(PrintCommandListener(Console.stdOut, true, None, true))
        sleep(Duration.second * 1)
        client.connect("127.0.0.1", 12399)
        client.getReply()
        let re = client.getEnhancedReplyCode()
        @Assert(re==[2,1,5])
        sleep(Duration.second * 2)
    }
}
