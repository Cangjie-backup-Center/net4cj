package commonsNet.pop3

import std.net.IPSocketAddress
import std.unittest.*
import std.unittest.testmacro.*
import net.tls.TlsClientConfig
import net.tls.CertificateVerifyMode 

@Test
class POP3SClientTest {
    let user = "user@example.com"
    let password = "123"
    let mailhost = "127.0.0.1"

    @TestCase
    public func testpop3sImplicit(): Unit {
        var p = POP3SClient(true)
        p.setVerifyMode(TrustAll)
        p.connect(mailhost, 995)
        p.login(user, password)
        @Assert(POP3.TRANSACTION_STATE, p.getState())
        p.listMessages()
        p.logout()
        @Assert(POP3.UPDATE_STATE, p.getState())
        p.disconnect()
    }

    @TestCase
    public func testpop3sExplicit(): Unit {
        var p = POP3SClient()
        p.setVerifyMode(TrustAll)
        p.setTlsConfig(TlsClientConfig())
        p.connect(mailhost, 110)
        p.login(user, password)
        @Assert(POP3.TRANSACTION_STATE, p.getState())
        p.execTLS()
        p.listMessages()
        p.logout()
        @Assert(POP3.UPDATE_STATE, p.getState())
        p.disconnect()
    }

    @TestCase
    public func testpop3sDefault(): Unit {
        var p = POP3SClient("TLS")
        p.setVerifyMode(TrustAll)
        p.connect(mailhost, 110)
        p.login(user, password)
        @Assert(POP3.TRANSACTION_STATE, p.getState())
        p.execTLS()
        p.listMessages()
        p.logout()
        @Assert(POP3.UPDATE_STATE, p.getState())
        p.disconnect()

        let con = TlsClientConfig()
        var p2 = POP3SClient(con)
        p2.setVerifyMode(TrustAll)
        p2.connect(mailhost, 110)
        p2.login(user, password)
        @Assert(POP3.TRANSACTION_STATE, p2.getState())
        p2.execTLS()
        p2.listMessages()
        p2.logout()
        @Assert(POP3.UPDATE_STATE, p2.getState())
        p2.disconnect()
    }
}
