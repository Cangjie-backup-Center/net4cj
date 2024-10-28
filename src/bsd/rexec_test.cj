package commonsNet.bsd

import std.unittest.*
import std.unittest.testmacro.*
import std.io.StringReader
import std.net.IPSocketAddress

@Test
class RexecTest {
    @TestCase
    public func testRexec(): Unit {
        let r = RExecClient()
        r.connect("127.0.0.1", RExecClient.RE_DEFAULT_PORT, localAddress: IPSocketAddress("127.0.0.1", 1000))
        r.rexec("u", "telnet", "pwd", true)
        let stdout = StringReader(r.getInputStream().getOrThrow()).readToEnd()
        print(stdout)
        @Assert(!stdout.isEmpty())
        r.disconnect()
    }

    @TestCase
    public func testRexecErrorStream(): Unit {
        let r = RExecClient()
        r.connect("127.0.0.1", RExecClient.RE_DEFAULT_PORT, localAddress: IPSocketAddress("127.0.0.1", 1000))
        r.rexec("u", "telnet", "pwd >&2", true)
        let stderr = StringReader(r.getErrorStream().getOrThrow()).readToEnd()
        print(stderr)
        @Assert(!stderr.isEmpty())
        r.disconnect()
    }
}
