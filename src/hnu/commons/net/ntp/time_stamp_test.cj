package hnu.commons.net.ntp

from std import unittest.*
from std import unittest.testmacro.*

@Test
class TimeStampTest {

    //appendHexString(buf: StringBuilder, l: Int64)
    //toString(ntpTime: Int64)
    //toString(): String
    //ntpValue()
    @TestCase
    public func testtoString(): Unit {
        var timestamp_test1: TimeStamp = TimeStamp(300000)
        @Assert(timestamp_test1.toString(),"00000000.000493E0")
        @Assert(timestamp_test1.ntpValue(),300000)
        @Assert(timestamp_test1.getSeconds(),0)
        @Assert(timestamp_test1.getFraction(),300000)
        @Assert(timestamp_test1.getTime(),2085978496000)
        @Assert(timestamp_test1.hashCode(),300000)
        @Assert(timestamp_test1.toDateString(),"Thu, Feb 07 2036 14:28:16.000")
        @Assert(timestamp_test1.toUTCString(),"Thu, Feb 07 2036 06:28:16.000 UTC")

        var timestamp_test2: TimeStamp = TimeStamp(-456774327)
        @Assert(timestamp_test2.toString(),"FFFFFFFF.E4C62D49")
        @Assert(timestamp_test2.ntpValue(),-456774327)
        @Assert(timestamp_test2.getSeconds(),4294967295)
        @Assert(timestamp_test2.getFraction(),3838192969)
        @Assert(timestamp_test2.getTime(),2085978495894)
        @Assert(timestamp_test2.hashCode(),456774326)
        @Assert(timestamp_test2.toDateString(),"Thu, Feb 07 2036 14:28:15.894")
        @Assert(timestamp_test2.toUTCString(),"Thu, Feb 07 2036 06:28:15.894 UTC")
    }

    //decodeNtpHexString()
    @TestCase
    public func testdecodeNtpHexString() {
        var timestamp_test1: TimeStamp = TimeStamp("C1A089BD.FC904F6D")
        @Assert(timestamp_test1.toString(),"C1A089BD.FC904F6D")
        @Assert(timestamp_test1.ntpValue(),-4494440979036614803)
        @Assert(timestamp_test1.getSeconds(),3248523709)
        @Assert(timestamp_test1.getFraction(),4237315949)
        @Assert(timestamp_test1.getTime(),1039534909987)
        @Assert(timestamp_test1.hashCode(),1026606800)
        @Assert(timestamp_test1.toDateString(),"Tue, Dec 10 2002 23:41:49.987")
        @Assert(timestamp_test1.toUTCString(),"Tue, Dec 10 2002 15:41:49.987 UTC")

        var timestamp_test2: TimeStamp = TimeStamp("")
        @Assert(timestamp_test2.ntpValue(),0)
        @Assert(timestamp_test2.getSeconds(),0)
        @Assert(timestamp_test2.getFraction(),0)
        @Assert(timestamp_test2.getTime(),2085978496000)
        @Assert(timestamp_test2.hashCode(),0)
        @Assert(timestamp_test2.toDateString(),"Thu, Feb 07 2036 14:28:16.000")
        @Assert(timestamp_test2.toUTCString(),"Thu, Feb 07 2036 06:28:16.000 UTC")

        var timestamp_test3: TimeStamp = TimeStamp("C1A089BD")
        @Assert(timestamp_test3.toString(),"C1A089BD.00000000")
        @Assert(timestamp_test3.ntpValue(),-4494440983273930752)
        @Assert(timestamp_test3.getSeconds(),3248523709)
        @Assert(timestamp_test3.getFraction(),0)
        @Assert(timestamp_test3.getTime(),1039534909000)
        @Assert(timestamp_test3.hashCode(),-1046443587)
        @Assert(timestamp_test3.toDateString(),"Tue, Dec 10 2002 23:41:49.000")
        @Assert(timestamp_test3.toUTCString(),"Tue, Dec 10 2002 15:41:49.000 UTC")

        //var timestamp_test3: TimeStamp = TimeStamp(None)
    }

    @TestCase
    public func testgetNtpTime() {
        var timestamp_test1 = TimeStamp.getCurrentTime();
        println(timestamp_test1.toDateString())

        var timestamp_test2 = TimeStamp.getNtpTime(20978496000);
        @Assert(timestamp_test2.toString(),"84EA99C0.00000000")
        @Assert(timestamp_test2.ntpValue(),-8869107466240000000)
        @Assert(timestamp_test2.getSeconds(),2229967296)
        @Assert(timestamp_test2.getFraction(),0)
        @Assert(timestamp_test2.getTime(),20978496000)
        @Assert(timestamp_test2.hashCode(),-2065000000)
        @Assert(timestamp_test2.toDateString(),"Tue, Sep 01 1970 03:21:36.000")
        @Assert(timestamp_test2.toUTCString(),"Mon, Aug 31 1970 19:21:36.000 UTC")

        var timestamp_test3 = TimeStamp.getNtpTime(30859849600);
        @Assert(timestamp_test3.toString(),"858160C9.99999999")
        @Assert(timestamp_test3.ntpValue(),-8826667375687788135)
        @Assert(timestamp_test3.getSeconds(),2239848649)
        @Assert(timestamp_test3.getFraction(),2576980377)
        @Assert(timestamp_test3.getTime(),30859849600)
        @Assert(timestamp_test3.hashCode(),471398736)
        @Assert(timestamp_test3.toDateString(),"Thu, Dec 24 1970 12:10:49.600")
        @Assert(timestamp_test3.toUTCString(),"Thu, Dec 24 1970 04:10:49.600 UTC")
    }

       @TestCase
    public func testcompare() {
        //compare
        var timestamp_test1 = TimeStamp.getNtpTime(20978496000);
        var timestamp_test2 = TimeStamp.getNtpTime(30859849600);
        var timestamp_test3 = TimeStamp.getNtpTime(20978496000);
        @Assert(timestamp_test1.compare(timestamp_test2),Ordering.LT)
        @Assert(timestamp_test2.compare(timestamp_test1),Ordering.GT)
        @Assert(timestamp_test1.compare(timestamp_test3),Ordering.EQ)

        //equal
        var equalcompare: ArrayList<Int32> = ArrayList<Int32>();
        @Assert(timestamp_test1.equal(timestamp_test3))
        @Assert(!timestamp_test1.equal(timestamp_test2))
        @Assert(!timestamp_test1.equal(equalcompare))

        //== != < <= > >=
        @Assert(!(timestamp_test1==timestamp_test2))
        @Assert(timestamp_test1==timestamp_test3)
        @Assert(!(timestamp_test1!=timestamp_test3))
        @Assert(timestamp_test1!=timestamp_test2)
        @Assert(timestamp_test1<=timestamp_test2)
        @Assert(timestamp_test1<timestamp_test2)
        @Assert(timestamp_test2>=timestamp_test1)
        @Assert(timestamp_test2>timestamp_test1)
    }

    // @TestCase //测试是否抛出对应异常
    // public func testserialize() {
    //     var timestamp_test1 = TimeStamp.getNtpTime(20978496000);
    //     timestamp_test1.serialize()
    //     var dm:DataModelInt=DataModelInt(7)
    //     var timestamp_test2=TimeStamp.deserialize(dm)
    // }
}
