package hnu.commons.net.pop3

/**
 * POP3Command stores POP3 command code constants.
 */

public class POP3Command {
    /** Send user name. */
    public static let USER = 0
    /** Send password. */
    public static let PASS = 1
    /** Quit session. */
    public static let QUIT = 2
    /** Gets status. */
    public static let STAT = 3
    /** List message(s). */
    public static let LIST = 4
    /** Retrieve message(s). */
    public static let RETR = 5
    /** Delete message(s). */
    public static let DELE = 6
    /** No operation. Used as a session keepalive. */
    public static let NOOP = 7
    /** Reset session. */
    public static let RSET = 8
    /** Authorization. */
    public static let APOP = 9
    /** Retrieve top number lines from message. */
    public static let TOP = 10
    /** List unique message identifier(s). */
    public static let UIDL = 11
    /**
     * The capabilities command.
     *
     * @since 3.0
     */
    public static let CAPA = 12
    /**
     * Authentication
     *
     * @since 3.0
     */
    public static let AUTH = 13

    private static let NEXT = AUTH + 1 // update as necessary when adding new entries

    static let commands: Array<String> = [ "USER", "PASS", "QUIT", "STAT", "LIST", "RETR", "DELE", "NOOP", "RSET", "APOP", "TOP", "UIDL", "CAPA", "AUTH" ]

    static init(){
        if (commands.size != NEXT) {
            throw IllegalStateException("Error in array definition")
        }
    }

    /**
     * Gets the POP3 protocol string command corresponding to a command code.
     *
     * @param command the command code
     *
     * @return The POP3 protocol string command corresponding to a command code.
     */
    public static func getCommand(command: Int64): String {
        return commands[command]
    }

    /** Cannot be instantiated. */
    private POP3Command() {
    }
}
