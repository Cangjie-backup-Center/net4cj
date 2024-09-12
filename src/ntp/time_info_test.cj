package commonsNet.ntp

import std.unittest.*
import std.unittest.testmacro.*

import std.collection.ArrayList

@Test
class TimeInfoTest {
    @TestCase
    public func testequals() {
        var testNtpimpl: NtpV3Impl = NtpV3Impl()
        var test1: TimeInfo = TimeInfo(testNtpimpl, 1000)
        var test2: TimeInfo = TimeInfo(testNtpimpl, 20)
        var test3: TimeInfo = TimeInfo(testNtpimpl, 1000)
        var equalcompare: ArrayList<Int32> = ArrayList<Int32>()
        @Assert(!test1.equals(None))
        @Assert(!test1.equals(equalcompare))
        @Assert(!test1.equals(test2))
        @Assert(!test1.equals(test3))
    }

    @TestCase
    public func testaddcomments() {
        var testNtpimpl: NtpV3Impl = NtpV3Impl()
        var test1: TimeInfo = TimeInfo(testNtpimpl, 1000, None, false)
        test1.addComment("Error: message is missing.")
        @Assert(test1.getComments().getOrThrow().toArray().toString(),"[Error: message is missing.]")
    }

    @TestCase
    public func testcomputeDetails() {
        //origNtpTime.ntpValue() == 0
        var testNtpimpl: NtpV3Impl = NtpV3Impl()
        var test1: TimeInfo = TimeInfo(testNtpimpl, 1000)
        @Assert(test1.getComments().getOrThrow().toArray().toString(),"[Error: zero orig time -- cannot compute delay/offset]")

        var test2time: TimeStamp = TimeStamp(32)
        testNtpimpl.setTransmitTime(test2time)
        var test2: TimeInfo = TimeInfo(testNtpimpl, 1000)
        @Assert(test2.getComments().getOrThrow().toArray().toString(),"[Error: zero orig time -- cannot compute delay]")
        @Assert(test2.getOffset(),2085978495000)

        var test3time: TimeStamp = TimeStamp(32)
        testNtpimpl.setOriginateTimeStamp(test3time)
        var test3: TimeInfo = TimeInfo(testNtpimpl, 1000)
        @Assert(test3.getComments().getOrThrow().toArray().toString(),"[Warning: zero rcvNtpTime or xmitNtpTime, Error: OrigTime > DestRcvTime]")

        var test4time: TimeStamp = TimeStamp(-2144324455532)
        testNtpimpl.setOriginateTimeStamp(test4time)
        var test4: TimeInfo = TimeInfo(testNtpimpl, 2085978496233)
        @Assert(test4.getComments().getOrThrow().toArray().toString(),"[Warning: zero rcvNtpTime or xmitNtpTime]")
        @Assert(test4.getDelay(),499497)

        var test5time: TimeStamp = TimeStamp(-76666)
        testNtpimpl.setReceiveTimeStamp(test5time)
        testNtpimpl.setTransmitTime(None)
        var test5: TimeInfo = TimeInfo(testNtpimpl, 2085978496233)
        @Assert(test5.getOffset(),499264)

        testNtpimpl.setTransmitTime(test2time)
        var test6: TimeInfo = TimeInfo(testNtpimpl, 2085978496233)
        @Assert(test6.getComments().getOrThrow().toArray().toString(),"[]")
        @Assert(test4.getDelay(),499497)
        @Assert(test6.getOffset(),249515)

        //var test6time: TimeStamp = TimeStamp(287489)
        testNtpimpl.setReceiveTimeStamp(None)
        testNtpimpl.setTransmitTime(test4time)
        var test7: TimeInfo = TimeInfo(testNtpimpl, 2085978496233)
        @Assert(test7.getOffset(),-499497)

        var test8Oritime: TimeStamp = TimeStamp(-2144324455532)
        var test8Rectime: TimeStamp = TimeStamp(34578)
        var test8Tratime: TimeStamp = TimeStamp(-7688883666)
        testNtpimpl.setOriginateTimeStamp(test8Oritime)
        testNtpimpl.setReceiveTimeStamp(test8Rectime)
        testNtpimpl.setTransmitTime(test8Tratime)
        var test8: TimeInfo = TimeInfo(testNtpimpl, 2085978496233)
        @Assert(test8.getComments().getOrThrow().toArray().toString(),"[Error: xmitTime < rcvTime]")
        @Assert(test8.getDelay(),499497)
        @Assert(test8.getOffset(),248620)

        // var test9Oritime: TimeStamp = TimeStamp(-2144324455532)
        // var test9Rectime: TimeStamp = TimeStamp(34578)
        var test9Tratime: TimeStamp = TimeStamp(345783)
        // testNtpimpl.setOriginateTimeStamp(test9Oritime)
        // testNtpimpl.setReceiveTimeStamp(test9Rectime)
        testNtpimpl.setTransmitTime(test9Tratime)
        var test9: TimeInfo = TimeInfo(testNtpimpl, 20859784233)
        @Assert(test9.getComments().getOrThrow().toArray().toString(),"[Warning: processing time > total network time, Error: OrigTime > DestRcvTime]")
        @Assert(test9.getDelay(),-2065118212503)
        @Assert(test9.getOffset(),1032559605515)

        //var test0Oritime: TimeStamp = TimeStamp(-2144324455532)
        //var test0Rectime: TimeStamp = TimeStamp(34578)
        var test0Tratime: TimeStamp = TimeStamp(34580)
        //testNtpimpl.setOriginateTimeStamp(test0Oritime)
        //testNtpimpl.setReceiveTimeStamp(test0Rectime)
        testNtpimpl.setTransmitTime(test0Tratime)
        var test0: TimeInfo = TimeInfo(testNtpimpl, 2085977996735)
        @Assert(test0.getComments().getOrThrow().toArray().toString(),"[Info: processing time > total network time by 1 ms -> assume zero delay, Error: OrigTime > DestRcvTime]")
        @Assert(test0.getDelay(),0)
        @Assert(test0.getOffset(),499264)
        @Assert(test0.getReturnTime(),2085977996735)
        @Assert(test0.hashCode(),-436297222)


    }
}
