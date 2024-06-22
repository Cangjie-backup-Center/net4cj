package hnu.commons.net.nntp

import hnu.commons.net.ProtocolCommandListener
import hnu.commons.net.ProtocolCommandEvent
from std import socket.SocketAddress
from std import unittest.*
from std import unittest.testmacro.*

@Test
class NNTPClientTest {
    @TestCase
    public func test() {
        let client = NNTPClient()
        client.createCommandSupport()
        client.addProtocolCommandListener(MyListener())
        client.connect(SocketAddress.resolve("news.eternal-september.org", 119).getOrThrow())
        let help = client.listHelp()
        println(help.getOrThrow())
        println(client.isAllowedToPost())
        client.disconnect()
    }

    @TestCase
    public func testThread() {
        let client = NNTPClient()
        client.createCommandSupport()
        client.addProtocolCommandListener(MyListener())
        client.connect(SocketAddress.resolve("news.eternal-september.org", 119).getOrThrow())

        let group = NewsgroupInfo()
        client.selectNewsgroup("eternal-september.software", group)
        let iterator = client.iterateArticleInfo(group.getFirstArticle(), group.getFirstArticle() + 5000)
        // for(a in iterator){
        //     println(a)
        // }
        let threader = Threader()
        println("-----------------")
        let root = threader.thread(iterator)
        Article.printThread(root.getOrThrow(), 0)

        client.disconnect()
    }
}

class MyListener <: ProtocolCommandListener {
    private let name: String

    public init() {
        this("client")
    }

    public init(name: String) {
        this.name = name
    }

    public func protocolCommandSent(event: ProtocolCommandEvent): Unit {
        print("[${name}]--->${event.message}")
    }

    public func protocolReplyReceived(event: ProtocolCommandEvent): Unit {
        print("[${name}]<---${event.message}")
    }
}
