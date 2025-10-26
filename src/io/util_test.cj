package commonsNet.io

import std.unittest.*
import std.unittest.testmacro.*
import std.io.ByteBuffer

private class Listener <: CopyStreamListener {

    public func bytesTransferred(totalBytesTransferred: Int64, bytesTransferred: Int64, streamSize: Int64): Unit {
        println("${bytesTransferred}:${totalBytesTransferred}/${streamSize}")
    }
}

@Test
class UtilTest {
    @TestCase
    func testCopyStream() {
        let data = "hello, 1234567890".toArray()
        let src = ByteBuffer()
        src.write(data)
        let dest = ByteBuffer()

        copyStream(src, dest, 8, src.length, Listener(), true)

        @Assert(dest.bytes(), data)
    }
}
