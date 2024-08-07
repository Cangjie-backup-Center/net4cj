package hnu.commons.net.telnet

@Test
class TelnetCommandTest {
    @TestCase
    public func testGetCommand(): Unit {
        @Assert(TelnetCommand.getCommand(255), "IAC")
    }

    @TestCase
    public func testIsValidCommand(): Unit {
        @Assert(TelnetCommand.isValidCommand(255))
        @Assert(TelnetCommand.isValidCommand(256), false)
    }
}
