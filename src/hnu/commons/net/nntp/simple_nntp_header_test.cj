package hnu.commons.net.nntp

from std import unittest.*
from std import unittest.testmacro.*

@Test
class SimpleNNTPHeaderTest {
    @TestCase
    public func testHeader() {
        let header = SimpleNNTPHeader("foobar@foo.com", "Just testing")
        header.addNewsgroup("alt.test")
        header.addHeaderField("Organization", "Foobar, Inc.")

        let str = "From: foobar@foo.com\n" + 
                    "Newsgroups: alt.test\n" + 
                    "Subject: Just testing\n" +
                    "Organization: Foobar, Inc.\n" + 
                    "\n"

        @Assert(header.toString(), str)
    }
}
