package commonsNet.ntp

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.ArrayList

@Test
class NtpV3ImplTest {
    @TestCase
    public func testequals(): Unit {
        var test1: NtpV3Impl = NtpV3Impl()
        var test2: NtpV3Impl = NtpV3Impl()
        test2.buf = Array<Byte>(3, repeat: 0)
        var test3: NtpV3Impl = NtpV3Impl()
        test3.buf = Array<Byte>(3, repeat: 0)
        var equalcompare: ArrayList<Int32> = ArrayList<Int32>();
        @Assert(!test1.equals(equalcompare))
        @Assert(!test1.equals(test2))
        @Assert(test2.equals(test3))
    }

    @TestCase
    public func testgetInt() {
        var test1: NtpV3Impl = NtpV3Impl()
        test1.buf = [
            0x1C,
            0x00,
            0x00,
            0x2A,
            0x00,
            0x00,
            0x00,
            0x2D,
            0xE3,
            0x00,
            0x08,
            0x7C,
            0x00,
            0x00,
            0x00,
            0x3D,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x5F,
            0x4C,
            0xF3,
            0xA7,
            0x5F,
            0x4C,
            0xF3,
            0xA7,
            0x5F,
            0x4C,
            0xF3,
            0xA7,
            0x5F,
            0x4C,
            0xF3,
            0xA7
        ]
        var int32_ReferenceId: Int32 = test1.getReferenceId()
        var int32_RootDelay: Int32 = test1.getRootDelay()
        var int32_RootDispersion: Int32 = test1.getRootDispersion()
        @Assert(int32_ReferenceId,61)
        @Assert(int32_RootDelay,45)
        @Assert(int32_RootDispersion,-486537092)

        var Float64_RootDelay: Float64 = test1.getRootDelayInMillisFloat64()
        var Int64_Dispersion: Int64 = test1.getRootDispersionInMillis()
        var Float_Dispersion: Float64 = test1.getRootDelayInMillisFloat64()
        var stratum: UInt32 = test1.getStratum()
        var ntptype: String = test1.getType()
        var version: UInt32 = test1.getVersion()
        var hashCode: Int64 = test1.hashCode()
        @Assert(Float64_RootDelay,0.6866455078125)
        @Assert(Int64_Dispersion,-7423966)
        @Assert(Float_Dispersion,0.6866455078125)
        @Assert(stratum,0)
        @Assert(ntptype,"NTP")
        @Assert(version,3)
        @Assert(hashCode,1440643246)

        var int64_OriginateTimeStamp: Int64 = test1.getOriginateTimeStamp().getTime()
        var int64_ReceiveTimeStamp: Int64 = test1.getReceiveTimeStamp().getTime()
        var int64_ReferenceTimeStamp: Int64 = test1.getReferenceTimeStamp().getTime()
        var int64_TransmitTimeStamp: Int64 = test1.getTransmitTimeStamp().getTime()
        @Assert(int64_OriginateTimeStamp,2085978496000)
        @Assert(int64_ReceiveTimeStamp,3684857127372)
        @Assert(int64_ReferenceTimeStamp,2085978496000)
        @Assert(int64_TransmitTimeStamp,3684857127372)

        var modename: String = test1.getModeName()
        var poll = test1.getPoll()
        var precision = test1.getPrecision()
        @Assert(modename,"Server")
        @Assert(poll,0)
        @Assert(precision,42)
    }

    @TestCase
    public func testget() {
        var test1: NtpV3Impl = NtpV3Impl()
        test1.buf = [
            0x23,
            0x00,
            0x04,
            0xEC, // NTP报头：Version 4, Mode 3 (server response)
            0x00,
            0x00,
            0x00,
            0x00, // Source Port (typically 0)
            0x00,
            0x00,
            0x00,
            0x00, // Destination Port (typically 0)
            0xE3,
            0x3D,
            0x85,
            0x1E, // Current Timestamp (1573539326 in decimal)
            0x00,
            0x00,
            0x00,
            0x00, // Originate Timestamp
            0xE3,
            0x3D,
            0x84,
            0xF6, // Receive Timestamp (1573539326 in decimal)
            0xE3,
            0x3D,
            0x85,
            0x1E, // Transmit Timestamp (1573539326 in decimal)
            0x00,
            0x00,
            0x00,
            0x01, // Clock Offset (1 in decimal)
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00
        ]
        var int32_ReferenceId: Int32 = test1.getReferenceId()
        var int32_RootDelay: Int32 = test1.getRootDelay()
        var int32_RootDispersion: Int32 = test1.getRootDispersion()
        @Assert(int32_ReferenceId,-482507490)
        @Assert(int32_RootDelay,0)
        @Assert(int32_RootDispersion,0)

        var Float64_RootDelay: Float64 = test1.getRootDelayInMillisFloat64()
        var Int64_Dispersion: Int64 = test1.getRootDispersionInMillis()
        var Float_Dispersion: Float64 = test1.getRootDelayInMillisFloat64()
        var stratum: UInt32 = test1.getStratum()
        var ntptype: String = test1.getType()
        var version: UInt32 = test1.getVersion()
        var hashCode: Int64 = test1.hashCode()
        @Assert(Float64_RootDelay,0.0)
        @Assert(Int64_Dispersion,0)
        @Assert(Float_Dispersion,0.0)
        @Assert(stratum,0)
        @Assert(ntptype,"NTP")
        @Assert(version,4)
        @Assert(hashCode,176426105)

        var int64_OriginateTimeStamp: Int64 = test1.getOriginateTimeStamp().getTime()
        var int64_ReceiveTimeStamp: Int64 = test1.getReceiveTimeStamp().getTime()
        var int64_ReferenceTimeStamp: Int64 = test1.getReferenceTimeStamp().getTime()
        var int64_TransmitTimeStamp: Int64 = test1.getTransmitTimeStamp().getTime()
        @Assert(int64_OriginateTimeStamp,1603471006000)
        @Assert(int64_ReceiveTimeStamp,2085978496000)
        @Assert(int64_ReferenceTimeStamp,2085978496888)
        @Assert(int64_TransmitTimeStamp,2085978496000)

        var modename: String = test1.getModeName()
        var poll = test1.getPoll()
        var precision = test1.getPrecision()
        @Assert(modename,"Client")
        @Assert(poll,4)
        @Assert(precision,-20)
    }

    @TestCase
    public func testgetReferenceIdString() {
        var test1: NtpV3Impl = NtpV3Impl()
        test1.buf = [
            0x23,
            0x00,
            0x04,
            0xEC, // NTP报头：Version 4, Mode 3 (server response)
            0x00,
            0x00,
            0x00,
            0x00, // Source Port (typically 0)
            0x00,
            0x00,
            0x00,
            0x00, // Destination Port (typically 0)
            0xE3,
            0x3D,
            0x85,
            0x1E, // Current Timestamp (1573539326 in decimal)
            0x00,
            0x00,
            0x00,
            0x00, // Originate Timestamp
            0xE3,
            0x3D,
            0x84,
            0xF6, // Receive Timestamp (1573539326 in decimal)
            0xE3,
            0x3D,
            0x85,
            0x1E, // Transmit Timestamp (1573539326 in decimal)
            0x00,
            0x00,
            0x00,
            0x01, // Clock Offset (1 in decimal)
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00,
            0x00
        ]

        //version=4 stratum=0
        var refidstring: String = test1.getReferenceIdString()
        // println(refidstring) //只作了输出，函数将字节对应的unicode对应的字符传入
        test1.setStratum(2)
        refidstring = test1.getReferenceIdString()
        @Assert(refidstring,"e33d851e")
        test1.setVersion(3);
        refidstring = test1.getReferenceIdString()
        @Assert(refidstring,"227.61.133.30")
        test1.setVersion(5)
        test1.setStratum(1)
        refidstring = test1.getReferenceIdString()
        @Assert(refidstring,"e33d851e")
    }

    //setSocketref在客户端里测试
    @TestCase
    public func testsetnumber() {
        var test1: NtpV3Impl = NtpV3Impl()
        test1.setLeapIndicator(5)
        @Assert(test1.getLeapIndicator(),1)
        test1.setMode(3)
        @Assert(test1.getMode(),3)
        test1.setPoll(-12334)
        @Assert(test1.getPoll(),-46)
        test1.setPrecision(-8226939)
        @Assert(test1.getPrecision(),-123)
        test1.setReferenceId(12334)
        @Assert(test1.getReferenceId(),12334)
        test1.setRootDelay(-12334)
        @Assert(test1.getRootDelay(),-12334)
        test1.setRootDispersion(-12334)
        @Assert(test1.getRootDispersion(),-12334)
        test1.setStratum(-12334)
        @Assert(test1.getStratum(),210)
        test1.setVersion(12334)
        @Assert(test1.getVersion(),6)

        test1.setOriginateTimeStamp(None)
        @Assert(test1.getOriginateTimeStamp().getTime(),2085978496000)
        var temptimestamp: TimeStamp = TimeStamp("C1A089BD.FC904F6D")
        test1.setOriginateTimeStamp(temptimestamp)
        @Assert(test1.getOriginateTimeStamp().getTime(),1039534909987)
    }
}
