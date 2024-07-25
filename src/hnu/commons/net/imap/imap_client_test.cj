package hnu.commons.net.imap

import hnu.commons.net.PrintCommandListener
from std import console.Console
from std import unittest.*
from std import unittest.testmacro.*
from std import socket.TcpSocket
from std import socket.SocketAddress

@Test
class IMAPClientTest {
    @TestCase
    public func test() {
        let client = IMAPClient()
        // client.createCommandSupport()
        // client.addProtocolCommandListener(PrintCommandListener(Console.stdOut, true, None, true))
        client.connect(server)
        try {
            client.login(user, pass)
            client.capability()
            client.select("inbox")
            client.examine("inbox")
            // client.status("inbox",["MESSAGES"])
            // client.list("", "*")
            client.fetch("1042", "(FLAGS BODY[HEADER.FIELDS (DATE FROM TO SUBJECT)])")
            client.close()
        } finally {
            client.disconnect()
        }
    }

    @TestCase
    public func testIMAPS() {
        let client = IMAPSClient(true)
        client.setVerifyMode(CertificateVerifyMode.TrustAll)
        // client.createCommandSupport()
        // client.addProtocolCommandListener(PrintCommandListener(Console.stdOut, false, None, true))
        try {
            client.connect(server)
            client.capability()
        } finally {
            client.disconnect()
        }
    }

    @TestCase
    public func testAuth() {
        let client = AuthenticatingIMAPClient(true)
        client.setVerifyMode(CertificateVerifyMode.TrustAll)
        // client.createCommandSupport()
        // client.addProtocolCommandListener(PrintCommandListener(Console.stdOut, false, None, true))
        client.connect(server)
        try {
            client.authenticate(IMAP_AUTH_METHOD.LOGIN, user, pass)
            client.capability()
        } finally {
            client.disconnect()
        }
    }
}
