package commonsNet.bsd

import std.unittest.*
import std.unittest.testmacro.*
import std.io.StringReader
import std.sync.sleep
import std.time.Duration

@Test
class rcmdTest {
    @TestCase
    public func testrcmd(): Unit {
        let r = RCommandClient()
        r.connect("127.0.0.1") 
        r.rcommand("zsz","zsz", "ls -l")
        let reader = StringReader(r.getInputStream().getOrThrow())
        while (let Some(line) <- reader.readln()) {
            println(line)
        }
        r.disconnect()
    }

}
