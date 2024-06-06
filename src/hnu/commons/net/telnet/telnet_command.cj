package hnu.commons.net.telnet

/**
 * The TelnetCommand class cannot be instantiated and only serves as a storehouse for telnet command constants.
 *
 * @see org.apache.commons.net.telnet.Telnet
 * @see org.apache.commons.net.telnet.TelnetClient
 */

public class TelnetCommand {
    /** The maximum value a command code can have. This value is 255. */
    public static let MAX_COMMAND_VALUE = 255

    /** Interpret As Command code. Value is 255 according to RFC 854. */
    public static let IAC = 255

    /** Don't use option code. Value is 254 according to RFC 854. */
    public static let DONT = 254

    /** Request to use option code. Value is 253 according to RFC 854. */
    public static let DO = 253

    /** Refuse to use option code. Value is 252 according to RFC 854. */
    public static let WONT = 252

    /** Agree to use option code. Value is 251 according to RFC 854. */
    public static let WILL = 251

    /** Start subnegotiation code. Value is 250 according to RFC 854. */
    public static let SB = 250

    /** Go Ahead code. Value is 249 according to RFC 854. */
    public static let GA = 249

    /** Erase Line code. Value is 248 according to RFC 854. */
    public static let EL = 248

    /** Erase Character code. Value is 247 according to RFC 854. */
    public static let EC = 247

    /** Are You There code. Value is 246 according to RFC 854. */
    public static let AYT = 246

    /** Abort Output code. Value is 245 according to RFC 854. */
    public static let AO = 245

    /** Interrupt Process code. Value is 244 according to RFC 854. */
    public static let IP = 244

    /** Break code. Value is 243 according to RFC 854. */
    public static let BREAK = 243

    /** Data mark code. Value is 242 according to RFC 854. */
    public static let DM = 242

    /** No Operation code. Value is 241 according to RFC 854. */
    public static let NOP = 241

    /** End subnegotiation code. Value is 240 according to RFC 854. */
    public static let SE = 240

    /** End of record code. Value is 239. */
    public static let EOR = 239

    /** Abort code. Value is 238. */
    public static let ABORT = 238

    /** Suspend process code. Value is 237. */
    public static let SUSP = 237

    /** End of file code. Value is 236. */
    public static let EOF = 236

    /** Synchronize code. Value is 242. */
    public static let SYNCH = 242

    /** String representations of commands. */
    private static let commandString = [ "IAC", "DONT", "DO", "WONT", "WILL", "SB", "GA", "EL", "EC", "AYT", "AO", "IP", "BRK", "DMARK", "NOP", "SE",
            "EOR", "ABORT", "SUSP", "EOF" ]

    private static let FIRST_COMMAND = IAC
    private static let LAST_COMMAND = EOF

    /**
     * Returns the string representation of the telnet protocol command corresponding to the given command code.
     *
     * @param code The command code of the telnet protocol command.
     * @return The string representation of the telnet protocol command.
     */
    public static func getCommand(code: Int64): String {
        return commandString[FIRST_COMMAND - code]
    }

    /**
     * Determines if a given command code is valid. Returns true if valid, false if not.
     *
     * @param code The command code to test.
     * @return True if the command code is valid, false if not.
     **/
    public static func isValidCommand(code: Int64): Bool {
        return code <= FIRST_COMMAND && code >= LAST_COMMAND
    }

    /** Cannot be instantiated. */
    private init() {
    }
}
