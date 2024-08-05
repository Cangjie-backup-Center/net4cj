package hnu.commons.net.telnet

from std import socket.SocketAddress
from std import unittest.*
from std import unittest.testmacro.*
from std import time.*
from std import sync.*
from std import regex.*

let ip = SocketAddress("192.168.108.128", 23)

@Test
class telnetClientTest {
    @TestCase
    public func testtelnet(): Unit {
        let telnet = TelnetClient()
        let noti = TelnetNotificationHandler()
        telnet.registerNotifHandler(noti)
        telnet.setReaderThread(false)

        let h1 = TerminalTypeOptionHandler("VT100", false, false, true, false)
        let h2 = EchoOptionHandler(true, false, true, false)
        let h3 = SuppressGAOptionHandler(true, true, true, true)
        telnet.addOptionHandler(h1)
        telnet.addOptionHandler(h2)
        telnet.addOptionHandler(h3)
        telnet.connect(ip)

        spawn {
            let reader = StringReader(telnet.getInputStream().getOrThrow())
            while (let Some(ch) <- reader.read()) {
                print(ch)
            }
            println("disconnect")
            telnet.disconnect()
        }

        let out = telnet.getOutputStream().getOrThrow()
        let sb = StringBuilder()

        while (let Some(ch) <- Console.stdIn.read()) {
            sb.append(ch)
            if (ch == '\n') {
                let line = sb.toString()
                match {
                    case line.startsWith("AYT") =>
                        println("Sending AYT")
                        println("AYT response:${telnet.sendAYT(Duration.second * 5)}")
                    case line.startsWith("OPT") =>
                        println("tatus of options:")
                        for (ii in 0..25) {
                            println(
                                "Local Opitno ${ii}:${telnet.getLocalOptionState(ii)} Remote Option ${ii}:${telnet.getRemoteOptionState(ii)}"
                            )
                        }

                    case Regex("^\\^[A-Z^]\\r?\\n?$").matches(line).isSome() =>
                        let toSend = line[1]
                        if (toSend == b'^') {
                            out.write([toSend])
                        } else {
                            out.write([toSend - b'A' + 1])
                        }
                        out.flush()
                    case _ =>
                        out.write(line.toArray())
                        out.flush()
                }
                sb.reset()
            }
        }

        telnet.closeOutputStream()
        telnet.disconnect()
    }
}
