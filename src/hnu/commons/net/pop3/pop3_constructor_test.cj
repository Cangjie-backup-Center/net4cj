package hnu.commons.net.pop3

from std import socket.SocketAddress

from std import unittest.*
from std import unittest.testmacro.*

let user = "3176586291@qq.com"
let password = "fmgyryjswfybdfhf"
let mailhost = SocketAddress.resolve("pop.qq.com", 110).getOrThrow()

@Test
class POP3constructorTest {
    @TestCase
    public func testDefaultConstructor():Unit {
        var pop = POP3()
        @Assert(110, pop.getDefaultPort())
        @Assert(POP3.DISCONNECTED_STATE, pop.getState())
        @Assert(pop.reader.isNone())
        @Assert(pop.replyLines.isEmpty())
    }  

    @TestCase
    public func testPOP3MessageInfo():Unit {
        var m = POP3MessageInfo(1,"uid123")
        @Assert(m.toString(),"Number: 1. Size: -1. Id: uid123")
    } 

    @TestCase
    public func testPOP3Clientconstructor():Unit {
        var pop = POP3Client()
        @Assert(110, pop.getDefaultPort())
        @Assert(POP3.DISCONNECTED_STATE, pop.getState())
        @Assert(pop.reader.isNone())
        @Assert(pop.replyLines.isEmpty())

        // Now connect
        pop.connect(mailhost)
        @Assert(POP3.AUTHORIZATION_STATE, pop.getState())

        // Now authenticate
        pop.login(user, password)
        @Assert(POP3.TRANSACTION_STATE, pop.getState())

        // Now do a series of commands and make sure the state stays as it should
        pop.noop()
        @Assert(POP3.TRANSACTION_STATE, pop.getState())

        var ms = pop.status()
        @Assert(POP3.TRANSACTION_STATE, pop.getState())

        // Make sure we have at least one message to test
        var msg = pop.listMessages()
        println("邮件总数:"+ msg.getOrThrow().size.toString())
        if (msg.getOrThrow().size > 0) {
            pop.reset()
            @Assert(POP3.TRANSACTION_STATE, pop.getState())

            let m = pop.listMessage(1)
            @Assert(POP3.TRANSACTION_STATE, pop.getState())

            pop.listMessages()
            @Assert(POP3.TRANSACTION_STATE, pop.getState())

            pop.listUniqueIdentifier(1)
            @Assert(POP3.TRANSACTION_STATE, pop.getState())

            pop.listUniqueIdentifiers()
            @Assert(POP3.TRANSACTION_STATE, pop.getState())

            var r = pop.retrieveMessage(1)
            @Assert(POP3.TRANSACTION_STATE, pop.getState())
            @Assert(r.isSome())
            r.getOrThrow().close()
        }

        // Now logout
        pop.logout()
        @Assert(POP3.UPDATE_STATE, pop.getState())
        pop.disconnect()
    }  
 

}