package commonsNet.echo

import commonsNet.discard.DiscardUDPClient
import std.unittest.*
import std.unittest.testmacro.*
import std.socket.TcpSocket
import std.time.Duration

//将 echo 和 discard 一起测试
@Test
class EchoClientTest {
    @TestCase
    public func testEchoTcp(): Unit {
        var testechotcp: EchoTCPClient = EchoTCPClient()
        testechotcp.connect("192.168.3.97") //找一个echo服务器端口
        @Assert(testechotcp.getDefaultPort(),7)
        var localsocket: TcpSocket = testechotcp.getSocket().getOrThrow()

        var senddata: Array<Byte> = "hello world!test tcp echo".toArray()
        localsocket.write(senddata)
        var getdata: Array<Byte> = Array<Byte>(128, item: 0)
        var number: Int64 = localsocket.read(getdata)
        @Assert(senddata.size,number)
        @Assert(senddata,getdata[0..number])
        testechotcp.disconnect()
    }

    @TestCase
    public func testEchoUdp(): Unit {
        var testudp: EchoUDPClient = EchoUDPClient()
        testudp.setDefaultTimeout(Duration.second * 5)
        testudp.open()
        var senddata: Array<Byte> = "test udp echo".toArray()
        testudp.echosend(senddata, "192.168.3.97")
        var getdata: Array<Byte> = Array<Byte>(32, item: 0)
        var number = testudp.receive(getdata)
        getdata = testudp.getreceivedata()
        @Assert(senddata.size,number)
        @Assert(senddata,getdata[0..number])
        testudp.close()
    }

    @TestCase
    public func testdiscardUdpsend(): Unit {
        var testdiscard: DiscardUDPClient = DiscardUDPClient()
        testdiscard.setDefaultTimeout(Duration.second * 5)
        testdiscard.open()
        var senddata: Array<Byte> = "test udp discard send".toArray()
        testdiscard.send(senddata, "192.168.3.97")

        //查看服务器端接受数据

        testdiscard.close()
    }
}
