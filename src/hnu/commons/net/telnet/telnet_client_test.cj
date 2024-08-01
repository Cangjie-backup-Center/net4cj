package hnu.commons.net.telnet

from std import socket.SocketAddress
from std import unittest.*
from std import unittest.testmacro.*
from std import time.*
from std import sync.*

let ip = SocketAddress("192.168.3.97",23)

@Test
class telnetClientTest {
    @TestCase
    public func testtelnet():Unit {
        var telnet = TelnetClient()
        var noti = TelnetNotificationHandler()
        telnet.registerNotifHandler(noti)
        telnet.setReaderThread(true)
        // let s = SimpleOptionHandler(99, false, false, true, false)

        let h1 = TerminalTypeOptionHandler("VT100", false, false, true, false)
        let h2 = EchoOptionHandler(true, true, true, true)
        let h3 = SuppressGAOptionHandler(true, true, true, true)
        telnet.addOptionHandler(h1)
        telnet.addOptionHandler(h2)
        telnet.addOptionHandler(h3)
        telnet.connect(ip)

        @Assert(telnet.isConnected())
        var _out = telnet.getOutputStream().getOrThrow()
        let d = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.AYT )]
        _out.write(d)
        _out.flush()

        println(telnet.sendAYT( 100 * Duration.millisecond))

        let _in = telnet.getInputStream().getOrThrow()
        spawn {
            let buf = Array<Byte>(1024,item:0)
            while(true){
                try{
                    let len = _in.read(buf)
                    if(len>0){
                        println(len)
                        println(String.fromUtf8(buf[0..len]))
                    }
                }catch (e:Exception) {
                    e.printStackTrace()
                }
            }
        }
        // var _out = telnet.getOutputStream().getOrThrow()
        // var buffer = Array<UInt8>(64, item: 0)
        // // println(telnet.sendAYT( 100 * Duration.millisecond))
        // // let d = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.AYT )]
        // // let d = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.DO ),UInt8(15),UInt8( TelnetCommand.IAC ),UInt8( TelnetCommand.WILL ),UInt8(15)]
  
        // // var str = _in.read(buffer)
        // // println(str)

        // // println(buffer)

        // println(telnet.sendAYT( 100 * Duration.millisecond))

        // // telnet.sendByte(246)
        telnet.sendDo(1)
        telnet.sendWill(1)
        telnet.sendDont(1)
        // // sleep(5 * Duration.second)
        // // let d = ("root").toArray()
        // // _out.write(d)
        // // _out.flush()
        // // sleep(3 * Duration.second)
        // // let d2 = ("123456").toArray()
        // // _out.write(d2)
        // // _out.flush()
        sleep(30 * Duration.second)

        telnet.closeOutputStream()
        telnet.disconnect()
    }
}
