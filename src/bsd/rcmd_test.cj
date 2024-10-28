package commonsNet.bsd

import std.unittest.*
import std.unittest.testmacro.*
import std.io.StringReader
import std.net.IPSocketAddress

@Test
class RcmdTest {
    @TestCase
    public func testRcmd(): Unit {
        let r = RCommandClient()
        r.connect("127.0.0.1")
        r.rcommand("u", "telnet", "pwd")
        let stdout = StringReader(r.getInputStream().getOrThrow()).readToEnd()
        print(stdout)
        @Assert(!stdout.isEmpty())
        r.disconnect()
    }

    @TestCase
    public func testRcmdErrorStream(): Unit {
        let r = RCommandClient()
        r.connect("127.0.0.1")
        r.rcommand("u", "telnet", "pwd >&2", true)
        let stderr = StringReader(r.getErrorStream().getOrThrow()).readToEnd()
        print(stderr)
        @Assert(!stderr.isEmpty())
        r.disconnect()
    }

    @TestCase
    public func testLocalPort(): Unit {
        let r = RCommandClient()
        try {
            r.connect(IPSocketAddress("127.0.0.1", RCommandClient.RC_DEFAULT_PORT),
                localAddress: IPSocketAddress("127.0.0.1", 33333u16))
            @Assert(false)
        } catch (e: IllegalArgumentException) {
            println(e.message)
        }

        try {
            r.connect("127.0.0.1", RCommandClient.RC_DEFAULT_PORT, localAddress: IPSocketAddress("127.0.0.1", 33333u16))
            @Assert(false)
        } catch (e: IllegalArgumentException) {
            println(e.message)
        }

        @Assert(r.isConnected(), false)
    }
}
