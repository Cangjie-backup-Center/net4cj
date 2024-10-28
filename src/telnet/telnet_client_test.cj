package commonsNet.telnet

import std.net.IPSocketAddress
import std.unittest.*
import std.unittest.testmacro.*
import std.time.*
import std.sync.*
import std.regex.*
import std.convert.*
import std.fs.*
import std.io.*



@Test
class telnetClientTest {
    
    let ip = "127.0.0.1"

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
            out.write("telnet\r\n".toArray())
            out.write("pwd\n".toArray())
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
        @Assert(stream.length > 0)
        unsafe {
            println(String.fromUtf8Unchecked(stream.bytes()))
        }
    }

    @TestCase
    public func testNoThread(): Unit {
        let telnet = TelnetClient()
        telnet.setReaderThread(false)
        @Assert(telnet.getReaderThread(), false)
        telnet.connect(ip)

        let out = telnet.getOutputStream().getOrThrow()
        for (i in 0..100) {
            out.write("ls\r\n".toArray())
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
