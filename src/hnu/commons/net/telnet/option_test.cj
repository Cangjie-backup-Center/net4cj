package hnu.commons.net.telnet

from std import unittest.*
from std import unittest.testmacro.*

@Test
class telnetoptionTest {
    @TestCase
    public func testechooption():Unit {
        var opthand1 = EchoOptionHandler()
        let subn = [Int64(TelnetCommand.IAC), Int64(TelnetCommand.SB), TelnetOption.ECHO, 1, Int64(TelnetCommand.IAC), Int64(TelnetCommand.SE)]
        let resp1 = opthand1.answerSubnegotiation(subn, subn.size)
        @Assert(resp1.isNone())
        @Assert(opthand1.getOptionCode(), TelnetOption.ECHO)

        var opthand2 = EchoOptionHandler(true, true, true, true)
        let resp2 = opthand2.startSubnegotiationRemote()
        @Assert(resp2.isNone())
    }

    @TestCase
    public func testinvalidoption():Unit {
        let msg1 = "MSG"
        let code1 = 13
        var exc1 = InvalidTelnetOptionException(msg1, code1)
        @Assert(exc1.getMessage().indexOf(msg1).getOrThrow() >= 0)
        @Assert(exc1.getMessage().indexOf("" + code1.toString()).getOrThrow() >= 0)
    }

    @TestCase
    public func testsimpleoption():Unit {
        var opthand1 = SimpleOptionHandler(4)
        let subn = [Int64(TelnetCommand.IAC), Int64(TelnetCommand.SB), 4, 1, Int64(TelnetCommand.IAC), Int64(TelnetCommand.SE)]
        let resp1 = opthand1.answerSubnegotiation(subn, subn.size)
        @Assert(resp1.isNone())
        @Assert(opthand1.getOptionCode(), 4)

        var opthand2 = SimpleOptionHandler(8, true, true, true, true)
        @Assert(opthand2.getOptionCode(), 8)
        let resp2 = opthand2.startSubnegotiationRemote()
        @Assert(resp2.isNone())
    }

    @TestCase
    public func testsuppressoption():Unit {
        var opthand1 = SuppressGAOptionHandler()
        let subn = [Int64(TelnetCommand.IAC), Int64(TelnetCommand.SB), TelnetOption.SUPPRESS_GO_AHEAD, 1, Int64(TelnetCommand.IAC), Int64(TelnetCommand.SE)]
        let resp1 = opthand1.answerSubnegotiation(subn, subn.size)
        @Assert(resp1.isNone())
        @Assert(opthand1.getOptionCode(), TelnetOption.SUPPRESS_GO_AHEAD)

        var opthand2 = SuppressGAOptionHandler(true, true, true, true)
        let resp2 = opthand2.startSubnegotiationRemote()
        @Assert(resp2.isNone())
    }

    @TestCase
    public func testoption():Unit {
        @Assert(TelnetOption.getOption(0), "BINARY")
        @Assert(TelnetOption.getOption(91), "UNASSIGNED")
        @Assert(TelnetOption.isValidOption(0))
        @Assert(TelnetOption.isValidOption(91))
    }

    @TestCase
    public func testterminaloption():Unit {
        var opthand1 = TerminalTypeOptionHandler("VT100")
        var opthand2 = TerminalTypeOptionHandler("ANSI", true, true, true, true)
        let subn = [ TelnetOption.TERMINAL_TYPE, 1 ]
        let expected1 = [ TelnetOption.TERMINAL_TYPE, 0, Int64(b'V'), Int64(b'T'), Int64(b'1'), Int64(b'0'), Int64(b'0') ]
        let expected2 = [ TelnetOption.TERMINAL_TYPE, 0, Int64(b'A'), Int64(b'N'), Int64(b'S'), Int64(b'I') ]
        let resp1 = opthand1.answerSubnegotiation(subn, subn.size);
        let resp2 = opthand2.answerSubnegotiation(subn, subn.size);
        @Assert(resp1.getOrThrow(),expected1)
        @Assert(resp2.getOrThrow(),expected2)
    }

    @TestCase
    public func testwindowssizeoption():Unit {
        var opthand1 = WindowSizeOptionHandler(80, 24)
        var opthand2 = WindowSizeOptionHandler(255, 255, true, true, true, true)
        let subn = [TelnetOption.WINDOW_SIZE, 24, 80]
        let resp1 = opthand1.answerSubnegotiation(subn, subn.size);
        @Assert(resp1.isNone())
        @Assert(TelnetOption.WINDOW_SIZE, opthand1.getOptionCode())
        @Assert(opthand1.startSubnegotiationRemote().isNone())

        let exp1 = [ 31, 0, 80, 0, 24 ]
        let start1 = opthand1.startSubnegotiationLocal()
        @Assert(5, start1.getOrThrow().size);
        @Assert(exp1, start1);

        let exp2 = [ 31, 0, 255, 255, 0, 255, 255 ]
        let start2 = opthand2.startSubnegotiationLocal()
        @Assert(exp2, start2.getOrThrow());
    }
}
