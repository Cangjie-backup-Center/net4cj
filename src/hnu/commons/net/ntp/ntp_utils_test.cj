package hnu.commons.net.ntp

from std import unittest.*
from std import unittest.testmacro.*

@Test
class NtpUtilsTest {
    @TestCase
    public func testgetHostAddress(): Unit {
        @Assert(NtpUtils.getHostAddress(1147483647),"68.101.53.255")
    }

    @TestCase
    public func testgetModeName(): Unit {
        var testArray: Array<String> = [
            "Reserved",
            "Symmetric Active",
            "Symmetric Passive",
            "Client",
            "Server",
            "Broadcast",
            "Control",
            "Private",
            "Unknown"
        ]
        for (i in 0..8) {
            @Assert(NtpUtils.getModeName(UInt32(i)),testArray[i])
        }
    }

    @TestCase
    public func testgetRefAddress() {
        @Assert(NtpUtils.getRefAddress(None),"0.0.0.0")

        var ntpset: NtpV3Impl = NtpV3Impl();
        ntpset.setReferenceId(345345);
        @Assert(NtpUtils.getRefAddress(ntpset),"0.5.69.1")
    }

    @TestCase
    public func testgetReferenceClock() {
        @Assert(NtpUtils.getReferenceClock(None),"")

        var ntpset: NtpV3Impl = NtpV3Impl();
        ntpset.setReferenceId(0);
        @Assert(NtpUtils.getReferenceClock(ntpset),"")


        ntpset.setReferenceId(0x47505300);
        @Assert(NtpUtils.getReferenceClock(ntpset),"GPS")
    }
}
