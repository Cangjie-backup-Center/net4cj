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
        @Assert(f.getDefaultPort(),79)
        var _longOutput = true
        f.getInputStream(_longOutput)
        var s = f.query(_longOutput)
        @Assert(!s.isEmpty())
        f.disconnect()
    }

}
