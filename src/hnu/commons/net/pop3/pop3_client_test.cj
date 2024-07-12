package hnu.commons.net.pop3

from std import socket.SocketAddress
from std import unittest.*
from std import unittest.testmacro.*

@Test
class POP3ClientTest {
    @TestCase
    public func testconnectandlogin():Unit {
        var p = POP3Client()
        p.connect(mailhost)
        @Assert(p.isConnected())
        @Assert(POP3.AUTHORIZATION_STATE, p.getState())
        @Assert(p.login(user, password))
        @Assert(POP3.TRANSACTION_STATE, p.getState())

        @Assert(POP3Command.getCommand(12),"CAPA")
        @Assert(p.capa())

        p.setState(POP3.UPDATE_STATE)
        @Assert(p.logout())

        p.disconnect()
        @Assert(POP3.DISCONNECTED_STATE, p.getState())
    }  

    @TestCase
    public func testNoopCommand():Unit {
        var p = POP3Client()
        p.connect(mailhost)
        @Assert(p.isConnected())
        @Assert(POP3.AUTHORIZATION_STATE, p.getState())
        @Assert(!p.noop())

        @Assert(p.login(user, password))
        @Assert(POP3.TRANSACTION_STATE, p.getState())
        @Assert(p.noop())
        p.getReplyStrings()
        @Assert(p.sendCommand("NOOP"), POP3Reply.OK)

        p.setState(POP3.UPDATE_STATE)
        @Assert(!p.noop())

        @Assert(p.logout())
        p.disconnect()
        @Assert(POP3.DISCONNECTED_STATE, p.getState())
    } 

    @TestCase
    public func testDelete():Unit {
        var p = POP3Client()
        p.connect(mailhost)   
        @Assert(p.login(user, password))

        var msg = p.listMessages().getOrThrow()
        var numMessages = msg.size

        // Now delete some and logout
        if (numMessages > 0) {
            @Assert(p.deleteMessage(1))
            var l = p.listMessages().getOrThrow().size
            @Assert(numMessages, l + 1)
        }else {
            @Assert(0, numMessages)
        }

        @Assert(p.logout())
        p.disconnect()
        @Assert(POP3.DISCONNECTED_STATE, p.getState())
    } 


    @TestCase
    public func testListUniqueID():Unit {
        var p = POP3Client()
        p.connect(mailhost)   
        @Assert(p.login(user, password))

        var msg = p.listUniqueIdentifier(1)
        @Assert(msg.isSome())
        @Assert(1, msg.getOrThrow().number)
        @Assert(msg.getOrThrow().identifier.isSome())

        var msg2 = p.listUniqueIdentifiers().getOrThrow()
        for (i in 0..msg2.size) {
            @Assert(msg2[i].isSome())
            @Assert(i + 1, msg2[i].getOrThrow().number)
            @Assert(msg2[i].getOrThrow().identifier.isSome())
        }

        p.setState(POP3.UPDATE_STATE)
        @Assert(p.listUniqueIdentifier(1).isNone())
        @Assert(p.listUniqueIdentifiers().isNone())

        @Assert(p.logout())
        p.disconnect()
        @Assert(POP3.DISCONNECTED_STATE, p.getState())
    } 

    @TestCase
    public func testretrieveMessageTop():Unit {
        var p = POP3Client()
        p.connect(mailhost)
        @Assert(p.login(user, password))

        var r = p.retrieveMessageTop(1, 10)
        @Assert(POP3.TRANSACTION_STATE, p.getState())
        @Assert(r.isSome())
        r.getOrThrow().close()

        p.disconnect()
        @Assert(POP3.DISCONNECTED_STATE, p.getState())
    }  

    @TestCase
    public func testfalse():Unit {
        var p1 = POP3Client()
        p1.connect(mailhost)
        @Assert(!p1.login(user, "123456"))
        p1.disconnect()

        var p2 = POP3Client()
        p2.connect(mailhost)
        @Assert(!p2.login("someuser", password))
        p2.disconnect()

        var p3 = POP3Client()
        @Assert(!p3.login(user, password))

        var p4 = POP3Client()
        p4.connect(mailhost)
        p4.setState(POP3.TRANSACTION_STATE)
        @Assert(!p4.login(user, password))
        p4.disconnect()

    } 

}