package commonsNet.finger

import std.unittest.*
import std.unittest.testmacro.*
import std.time.*
import std.sync.*

@Test
class fingerTest {
    @TestCase
    public func testfinger(): Unit {
        var f = FingerClient()
        f.connect("127.0.0.1") 
        @Assert(f.defaultPort,79)
        var _longOutput = true
        var s = f.query(_longOutput)
        println(s)
        @Assert(!s.isEmpty())
        f.disconnect()
    }
}
