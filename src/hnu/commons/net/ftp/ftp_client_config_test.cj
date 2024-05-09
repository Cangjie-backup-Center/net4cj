package hnu.commons.net.ftp

from std import time.*
from std import unittest.*
from std import unittest.testmacro.*

@Test
class FTPClientConfigTest {
    @TestCase
    public func testFTPClientConfigString(): Unit {
        let config = FTPClientConfig(FTPClientConfig.SYST_VMS)
        @Assert(FTPClientConfig.SYST_VMS, config.getServerSystemKey())
        @Assert(config.getDefaultDateFormatStr(), None)
        @Assert(config.getRecentDateFormatStr(), None)
        @Assert(config.getShortMonthNames(), "")
        @Assert(config.getServerTimeZone(), None)
        @Assert(config.getServerLanguageCode(), "")
    }

    @TestCase
    public func testFTPClientConfigString2(): Unit {
        var local = TimeZone.load("Local")
        let conf = FTPClientConfig("A", "B", "C", "D", "E", local)

        @Assert("A", conf.getServerSystemKey())
        @Assert("B", conf.getDefaultDateFormatStr())
        @Assert("C", conf.getRecentDateFormatStr())
        @Assert("D", conf.getServerLanguageCode())
        @Assert("E", conf.getShortMonthNames())
        @Assert(local, conf.getServerTimeZone())
        let config1 = FTPClientConfig(conf)
        let config2 = FTPClientConfig("A", conf)
        @Assert(config1.getServerSystemKey(), config2.getServerSystemKey())

    }

    @TestCase
    public func testFTPClientConfigString3(): Unit {
        var local = TimeZone.load("Local")
        let conf = FTPClientConfig("A", "B", "C", "D", "E", local, false ,false)
        conf.setServerLanguageCode("English")
        conf.setShortMonthNames("May")
        conf.setLenientFutureDates(true)
        conf.setUnparseableEntries(true)
        @Assert("English", conf.getServerLanguageCode())
        @Assert("May", conf.getShortMonthNames())
        @Assert(conf.isLenientFutureDates())
        @Assert(conf.getUnparseableEntries())

        let config1 = FTPClientConfig(conf)
        let config2 = FTPClientConfig("A", conf)
        @Assert(config1.getServerSystemKey(), config2.getServerSystemKey())

    }
}