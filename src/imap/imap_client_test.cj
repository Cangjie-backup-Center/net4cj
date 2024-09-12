package commonsNet.imap

import commonsNet.PrintCommandListener
import std.unittest.*
import std.unittest.testmacro.*
import std.socket.SocketAddress
import std.socket.TcpSocket
import std.console.Console
import net.tls.TlsClientConfig
import net.tls.CertificateVerifyMode

const user = "3176586291@qq.com"
const pass = "fmgyryjswfybdfhf"
const server = "imap.qq.com"

@Test
class IMAPClientTest {
    @TestCase
    public func test() {
        let client = IMAPClient()
        // client.createCommandSupport()
        // client.addProtocolCommandListener(PrintCommandListener(Console.stdOut, true, None, true))
        client.connect(server)
        try {
            @Assert(client.login(user, pass))
            @Assert(client.capability())
            @Assert(client.noop())
            @Assert(client.list("", "*"))
            @Assert(client.logout())
        } finally {
            client.disconnect()
        }
    }

    @TestCase
    public func testmailbox() {
        let client = IMAPClient()
        // client.createCommandSupport()
        // client.addProtocolCommandListener(PrintCommandListener(Console.stdOut, true, None, true))
        client.connect(server)
        try {
            client.login(user, pass)
            @Assert(client.create("hnu"))
            @Assert(client.examine("hnu"))
            @Assert(client.status("hnu",[STATUS_DATA_ITEMS.MESSAGES]))
            @Assert(client.rename("hnu", "newhnu"))
            @Assert(!client.examine("hnu"))
            @Assert(client.delete("newhnu"))
            @Assert(!client.examine("newhnu"))
        } finally {
            client.disconnect()
        }
    }

    @TestCase
    public func testsubscribe() {
        let client = IMAPClient()
        // client.createCommandSupport()
        // client.addProtocolCommandListener(PrintCommandListener(Console.stdOut, true, None, true))
        client.connect(server)
        try {
            client.login(user, pass)
            @Assert(client.create("hnu"))
            @Assert(client.lsub("", "*"))
            @Assert(client.unsubscribe("hnu"))
            @Assert(client.lsub("", "*"))
            @Assert(client.subscribe("hnu"))
            @Assert(client.lsub("", "*"))
            @Assert(client.delete("hnu"))
        } finally {
            client.disconnect()
        }
    }

    @TestCase
    public func testselected() {
        let client = IMAPClient()
        // client.createCommandSupport()
        // client.addProtocolCommandListener(PrintCommandListener(Console.stdOut, true, None, true))
        client.connect(server)
        try {
            client.login(user, pass)
            @Assert(client.select("inbox"))
            @Assert(client.check())
            @Assert(client.append("inbox", "Seen", "2024-08-02", "hello"))
            @Assert(client.search(SEARCH_CRITERIA.ANSWERED))
            @Assert(client.copy("80", "inbox"))
            @Assert(client.uid("fetch", "1042 (FLAGS BODY[HEADER.FIELDS (DATE FROM TO SUBJECT)])"))
            @Assert(client.fetch("1042", "(FLAGS BODY[HEADER.FIELDS (DATE FROM TO SUBJECT)])"))
            @Assert(client.store("80", "(FLAGS BODY[HEADER.FIELDS (DATE FROM TO SUBJECT)])", "Seen"))
            @Assert(client.search(SEARCH_CRITERIA.ANSWERED))
            @Assert(client.expunge())
            @Assert(client.close())
        } finally {
            client.disconnect()
        }
    }

    @TestCase
    public func testIMAPSImplicit() {
        let client = IMAPSClient(true)
        client.setVerifyMode(CertificateVerifyMode.TrustAll)
        client.addProtocolCommandListener(PrintCommandListener(Console.stdOut, false, None, true))
        try {
            client.connect(server)
            @Assert(client.capability())
        } finally {
            client.disconnect()
        }
    }

    @TestCase
    public func testIMAPSExplicit() {
        let client = IMAPSClient()
        client.setVerifyMode(CertificateVerifyMode.TrustAll)
        client.setTlsConfig(TlsClientConfig())
        // client.createCommandSupport()
        // client.addProtocolCommandListener(PrintCommandListener(Console.stdOut, false, None, true))
        try {
            client.connect("imap.qq.com", 143)
            // client.execTLS()
            @Assert(client.capability())
        } finally {
            client.disconnect()
        }

        let client2 = IMAPSClient(TlsClientConfig())
        client2.setVerifyMode(CertificateVerifyMode.TrustAll)
        try {
            client2.connect("imap.qq.com", 143)
            @Assert(client2.capability())
        } finally {
            client2.disconnect()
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
            @Assert(client.authenticate(IMAP_AUTH_METHOD.LOGIN, user, pass))
            @Assert(client.capability())
        } finally {
            client.disconnect()
        }

        let client2 = AuthenticatingIMAPClient(true)
        client2.setVerifyMode(CertificateVerifyMode.TrustAll)
        client2.connect(server)
        try {
            @Assert(client2.authenticate(IMAP_AUTH_METHOD.PLAIN, user, pass))
            @Assert(client2.capability())
        } finally {
            client2.disconnect()
        }

        let client3 = AuthenticatingIMAPClient(true)
        client3.setVerifyMode(CertificateVerifyMode.TrustAll)
        // client3.createCommandSupport()
        // client3.addProtocolCommandListener(PrintCommandListener(Console.stdOut, false, None, true))
        client3.connect(server)
        try { //imap.qq.com Not support CRAM-MD5
            @Assert(!client3.authenticate(IMAP_AUTH_METHOD.CRAM_MD5, user, pass))
            @Assert(client3.capability())
        } finally {
            client3.disconnect()
        }

        let client4 = AuthenticatingIMAPClient(true)
        client4.setVerifyMode(CertificateVerifyMode.TrustAll)
        // client4.createCommandSupport()
        // client4.addProtocolCommandListener(PrintCommandListener(Console.stdOut, false, None, true))
        client4.connect(server)
        try { // Error Authenticate parameters!
            @Assert(!client4.authenticate(IMAP_AUTH_METHOD.XOAUTH2, user, pass))
            @Assert(client4.capability())
        } finally {
            client4.disconnect()
        }

        let client5 = AuthenticatingIMAPClient()
        client5.setVerifyMode(CertificateVerifyMode.TrustAll)
        client5.connect(server, 143)
        try {
            @Assert(client5.authenticate(IMAP_AUTH_METHOD.LOGIN, user, pass))
            @Assert(client5.capability())
        } finally {
            client5.disconnect()
        }

        let client6 = AuthenticatingIMAPClient(TlsClientConfig())
        client6.setVerifyMode(CertificateVerifyMode.TrustAll)
        client6.connect(server, 143)
        try {
            @Assert(client6.authenticate(IMAP_AUTH_METHOD.LOGIN, user, pass))
            @Assert(client6.capability())
        } finally {
            client6.disconnect()
        }
    }
}
