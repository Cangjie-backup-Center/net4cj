package commonsNet.imap

import commonsNet.PrintCommandListener
import std.unittest.*
import std.unittest.testmacro.*
import std.net.IPSocketAddress
import std.net.TcpSocket
import std.console.Console
import net.tls.TlsClientConfig
import net.tls.CertificateVerifyMode

@Test
class IMAPClientTest {
    static const user = "user@example.com"
    static const pass = "123"
    static const server = "127.0.0.1"

    @TestCase
    public func test() {
        let client = IMAPClient()
        client.addProtocolCommandListener(PrintCommandListener())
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
        client.addProtocolCommandListener(PrintCommandListener())
        client.connect(server)
        try {
            client.login(user, pass)
            @Assert(client.select("inbox"))
            @Assert(client.check())
            @Assert(client.append("inbox", "(\\Seen)", None, """
Return-Path: <>
Delivered-To: user@example.com
Received: from mail.example.com
	by mail.example.com with LMTP
	id MGpMBclNF2dPAwAAYIgGOA
	(envelope-from <>)
	for <user@example.com>; Tue, 22 Oct 2024 15:01:29 +0800
Received: from localhost (localhost [127.0.0.1])
	by mail.example.com (Postfix) with ESMTP id 13CED14E7F
	for <user@example.com>; Tue, 22 Oct 2024 15:01:29 +0800 (CST)
Date: Tue, 22 Oct 2024 15:01:28 GMT+8
From: user@example.com
To: user@example.com
Cc: , user@example.com
Subject: test
Message-Id: <20241022070129.13CED14E7F@mail.example.com>

hello test


"""))
            @Assert(client.search(SEARCH_CRITERIA.ANSWERED))
            @Assert(client.copy("1", "inbox"))
            @Assert(client.uid("fetch", "1 (FLAGS BODY[HEADER.FIELDS (DATE FROM TO SUBJECT)])"))
            @Assert(client.fetch("1", "(FLAGS BODY[HEADER.FIELDS (DATE FROM TO SUBJECT)])"))
            @Assert(client.store("1", "-FLAGS", "(\\Seen)"))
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
        client.setTlsConfig(TlsClientConfig())
        client.setVerifyMode(CertificateVerifyMode.TrustAll)
        // client.addProtocolCommandListener(PrintCommandListener())
        try {
            client.connect(server, 143)
            client.execTLS()
            @Assert(client.capability())
        } finally {
            client.disconnect()
        }

        let client2 = IMAPSClient(TlsClientConfig())
        client2.setVerifyMode(CertificateVerifyMode.TrustAll)
        client.addProtocolCommandListener(PrintCommandListener())
        try {
            client2.connect(server, 143)
            client2.execTLS()
            @Assert(client2.capability())
        } finally {
            client2.disconnect()
        }
    }

    @TestCase
    public func testAuth() {
        let client = AuthenticatingIMAPClient(true)
        client.addProtocolCommandListener(PrintCommandListener())
        client.setVerifyMode(CertificateVerifyMode.TrustAll)
        client.connect(server)
        try {
            @Assert(client.authenticate(IMAP_AUTH_METHOD.LOGIN, user, pass))
            @Assert(client.capability())
        } finally {
            client.disconnect()
        }

        client.connect(server)
        try {
            @Assert(client.authenticate(IMAP_AUTH_METHOD.PLAIN, user, pass))
            @Assert(client.capability())
        } finally {
            client.disconnect()
        }

        client.connect(server)
        try { // server not support CRAM-MD5
            @Assert(!client.authenticate(IMAP_AUTH_METHOD.CRAM_MD5, user, pass))
            @Assert(client.capability())
        } finally {
            client.disconnect()
        }

        client.connect(server)
        try { // server not support
            @Assert(!client.authenticate(IMAP_AUTH_METHOD.XOAUTH2, user, pass))
            @Assert(client.capability())
        } finally {
            client.disconnect()
        }

        client.connect(server, 993)
        try {
            @Assert(client.authenticate(IMAP_AUTH_METHOD.LOGIN, user, pass))
            @Assert(client.capability())
        } finally {
            client.disconnect()
        }
    }
}
