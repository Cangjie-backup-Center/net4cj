package commonsNet.echo

import commonsNet.discard.DiscardUDPClient
import std.unittest.*
import std.unittest.testmacro.*
import std.net.TcpSocket

@Test
class EchoClientTest {
    @TestCase
    public func testEchoTcp(): Unit {
        let echo: EchoTCPClient = EchoTCPClient()
        echo.connect("127.0.0.1")
        @Assert(echo.getDefaultPort(),7)
        let output = echo.getOutputStream()

        let input = echo.getInputStream()

        let senddata: Array<Byte> = "hello world!test tcp echo".toArray()
        output.write(senddata)
        let buffer: Array<Byte> = Array<Byte>(128, repeat: 0)
        let number: Int64 = input.read(buffer)
        @Assert(senddata.size,number)
        @Assert(senddata,buffer[0..number])
        echo.disconnect()
    }

    @TestCase
    public func testEchoUdp(): Unit {
        let echo: EchoUDPClient = EchoUDPClient()
        echo.setDefaultTimeout(Duration.second * 5)
        echo.open()
        let senddata: Array<Byte> = "test udp echo".toArray()
        echo.echosend(senddata, "127.0.0.1")
        var getdata: Array<Byte> = Array<Byte>(32, repeat: 0)
        let number = echo.receive(getdata)
        getdata = echo.getreceivedata()
        @Assert(senddata.size,number)
        @Assert(senddata,getdata[0..number])
        echo.close()
    }
}
