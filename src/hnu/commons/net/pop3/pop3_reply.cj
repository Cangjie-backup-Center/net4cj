package hnu.commons.net.pop3

/**
 * POP3Reply stores POP3 reply code constants.
 */

 public class POP3Reply {
    /** The reply code indicating success of an operation. */
    public static let OK: Int64 = 0

    /** The reply code indicating failure of an operation. */
    public static let ERROR: Int64 = 1

    /**
     * The reply code indicating intermediate response to a command.
     *
     * @since 3.0
     */
    public static let OK_INT: Int64 = 2

    /** Cannot be instantiated. */
    private POP3Reply() {
    }
}