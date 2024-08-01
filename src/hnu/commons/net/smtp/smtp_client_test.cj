package hnu.commons.net.smtp

import hnu.commons.net.PrintCommandListener
from std import console.Console
from std import unittest.*
from std import unittest.testmacro.*

@Test
class SMTPClientTest {
    @TestCase
    public func test() {
        let client = AuthenticatingSMTPClient(true)
        client.setVerifyMode(CertificateVerifyMode.TrustAll)

        client.createCommandSupport()
        client.addProtocolCommandListener(PrintCommandListener(Console.stdOut, true, None, true))

        client.connect("smtp.qq.com", 465)

        client.elogin("localhost")

        client.auth(SMTP_AUTH_METHOD.LOGIN, "user", "pass")

        client.setSender("cyan666@qq.com")
        client.addRecipient("cyan666@qq.com")

        let header = SimpleSMTPHeader("z<cyan666@qq.com>",None,None)
        try (writer = client.sendMessageData().getOrThrow()) {
            writer.write(header.toString())
            writer.write("test smtp")
        }
        println(client.completePendingCommand())

        client.disconnect()
    }

    // @TestCase
    // public func testSMTPS() {
    // }

    // @TestCase
    // public func testAuth() {
    // }
}
