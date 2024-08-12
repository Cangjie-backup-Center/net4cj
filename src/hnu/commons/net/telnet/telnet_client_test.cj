package hnu.commons.net.telnet

from std import socket.SocketAddress
from std import unittest.*
from std import unittest.testmacro.*
from std import time.*
from std import sync.*
from std import regex.*
from std import convert.*
from std import fs.*

let ip = SocketAddress("192.168.108.128", 23)

@Test
class telnetClientTest {
    // @TestCase
    // public func example(): Unit {
    //     let telnet = TelnetClient()

    //     telnet.registerNotifHandler(NotifyHandler())

    //     let h1 = TerminalTypeOptionHandler("VT100", false, false, true, false)
    //     let h2 = EchoOptionHandler(true, false, true, false)
    //     let h3 = SuppressGAOptionHandler(true, true, true, true)
    //     telnet.addOptionHandler(h1)
    //     telnet.addOptionHandler(h2)
    //     telnet.addOptionHandler(h3)
    //     telnet.connect(ip)

    //     spawn {
    //         let reader = StringReader(telnet.getInputStream().getOrThrow())
    //         try {
    //             while (let Some(ch) <- reader.read()) {
    //                 print(ch)
    //             }
    //         } catch (e: Exception) {
    //             e.printStackTrace()
    //         } finally {
    //             println("disconnect")
    //             telnet.disconnect()
    //         }
    //     }

    //     let out = telnet.getOutputStream().getOrThrow()
    //     let sb = StringBuilder()

    //     // telnet.registerSpyStream(File("out.log", OpenOption.CreateOrAppend))

    //     // telnet.deleteOptionHandler(TelnetOption.ECHO)

    //     while (let Some(ch) <- Console.stdIn.read()) {
    //         sb.append(ch)
    //         if (ch == '\n') {
    //             if (!telnet.isConnected()) {
    //                 break
    //             }
    //             let line = sb.toString()
    //             match {
    //                 case line.startsWith("AYT") =>
    //                     println("Sending AYT")
    //                     println("AYT response:${telnet.sendAYT(Duration.second * 5)}")
    //                 case line.startsWith("OPT") =>
    //                     println("tatus of options:")
    //                     for (ii in 0..25) {
    //                         println(
    //                             "Local Opitno ${ii}:${telnet.getLocalOptionState(ii)} Remote Option ${ii}:${telnet.getRemoteOptionState(ii)}"
    //                         )
    //                     }
    //                 case line.startsWith("REGISTER") =>
    //                     let arr = line.split(" ")
    //                     telnet.addOptionHandler(
    //                         SimpleOptionHandler(
    //                             Int64.parse(arr[1].trimAscii()),
    //                             Bool.parse(arr[2].trimAscii()),
    //                             Bool.parse(arr[3].trimAscii()),
    //                             Bool.parse(arr[4].trimAscii()),
    //                             Bool.parse(arr[5].trimAscii())
    //                         )
    //                     )
    //                 case line.startsWith("UNREGISTER") =>
    //                     let arr = line.split(" ")
    //                     telnet.deleteOptionHandler(Int64.parse(arr[1].trimAscii()))

    //                 case Regex("^\\^[A-Z^]\\r?\\n?$").matches(line).isSome() =>
    //                     let toSend = line[1]
    //                     if (toSend == b'^') {
    //                         out.write([toSend])
    //                     } else {
    //                         out.write([toSend - b'A' + 1])
    //                     }
    //                     out.flush()
    //                 case _ =>
    //                     out.write(line.toArray())
    //                     out.flush()
    //             }
    //             sb.reset()
    //         }
    //     }

    //     telnet.closeOutputStream()
    //     telnet.disconnect()
    // }

    @TestCase
    public func testTelnet(): Unit {
        let telnet = TelnetClient()

        telnet.registerNotifHandler(NotifyHandler())
        telnet.unregisterNotifHandler()

        telnet.addOptionHandler(TerminalTypeOptionHandler("VT100", false, false, true, false))
        telnet.addOptionHandler(EchoOptionHandler(true, false, true, false))
        telnet.addOptionHandler(SuppressGAOptionHandler(true, true, true, true))

        let stream = ByteArrayStream()
        telnet.registerSpyStream(stream)

        telnet.connect(ip)

        @Assert(telnet.sendAYT(Duration.second * 5))

        telnet.deleteOptionHandler(TelnetOption.ECHO)
        sleep(Duration.second)
        telnet.addOptionHandler(EchoOptionHandler(true, false, true, false))

        telnet.registerNotifHandler(NotifyHandler())
        telnet.requestDo(TelnetOption.ECHO)
        sleep(Duration.second)
        @Assert(telnet.getRemoteOptionState(TelnetOption.ECHO))
        telnet.requestDont(TelnetOption.ECHO)
        sleep(Duration.second)
        @Assert(!telnet.getRemoteOptionState(TelnetOption.ECHO))

        sleep(Duration.second)

        try {
            let out = telnet.getOutputStream().getOrThrow()
            out.write(b"root\r\n")
            out.write(b"root\n")
            out.flush()
            telnet.sendCommand(TelnetCommand.AYT)
            sleep(Duration.second)
            out.write([TelnetCommand.IAC, TelnetCommand.IAC])
            out.close()
        } catch (e: Exception) {
            e.printStackTrace()
        }

        telnet.stopSpyStream()
        telnet.disconnect()
        @Assert(!stream.isEmpty())
        // unsafe {
        //     println(String.fromUtf8Unchecked(stream.bytes()))
        // }
    }

    @TestCase
    public func testNoThread(): Unit {
        let telnet = TelnetClient()
        telnet.setReaderThread(false)
        @Assert(telnet.getReaderThread(), false)
        telnet.connect(ip)

        let out = telnet.getOutputStream().getOrThrow()
        for (i in 0..100) {
            out.write(b"ls\r\n")
        }
        out.flush()
        sleep(Duration.second * 3)
        spawn {
            let reader = StringReader(telnet.getInputStream().getOrThrow())
            try {
                while (let Some(ch) <- reader.read()) {
                    // print(ch)
                }
            } catch (_) {
            } finally {
                telnet.disconnect()
            }
        }
        sleep(Duration.second * 5)
        telnet.disconnect()
    }

    @TestCase
    public func testInputListener(): Unit {
        let telnet = TelnetClient("VT100")

        let listenerCalled = Box(0)

        telnet.registerInputListener {
            listenerCalled.value++
        }
        telnet.connect(ip)

        sleep(Duration.second * 5)
        @Assert(listenerCalled.value > 0)

        telnet.unregisterInputListener()

        sleep(Duration.second)
        telnet.disconnect()
    }
}

class NotifyHandler <: TelnetNotificationHandler {
    private let printReceive: Bool
    public init() {
        this(false)
    }

    public init(print: Bool) {
        this.printReceive = print
    }

    public override func receivedNegotiation(negotiation_code: Int64, option_code: Int64): Unit {
        var command: String

        match (negotiation_code) {
            case 1 => command = "DO"
            case 2 => command = "DONT"
            case 3 => command = "WILL"
            case 4 => command = "WONT"
            case 5 => command = "COMMAND"
            case _ => command = negotiation_code.toString() // Should not happen
        }
        if (printReceive) {
            println("Received " + command + " for option code " + option_code.toString())
        }
    }
}
