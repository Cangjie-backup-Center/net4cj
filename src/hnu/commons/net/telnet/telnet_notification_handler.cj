package hnu.commons.net.telnet

/**
 * The TelnetNotificationHandler interface can be used to handle notification of options negotiation commands received on a telnet session.
 * <p>
 * The user can implement this interface and register a TelnetNotificationHandler by using the registerNotificationHandler() of TelnetClient to be notified of
 * option negotiation commands.
 * </p>
 */
public open class TelnetNotificationHandler {
    /**
     * The remote party sent a DO command.
     */
    static let RECEIVED_DO = 1

    /**
     * The remote party sent a {@code DONT} command.
     */
    static let RECEIVED_DONT = 2

    /**
     * The remote party sent a {@code WILL} command.
     */
    static let RECEIVED_WILL = 3

    /**
     * The remote party sent a {@code WONT} command.
     */
    static let RECEIVED_WONT = 4

    /**
     * The remote party sent a {@code COMMAND}.
     *
     * @since 2.2
     */
    static let RECEIVED_COMMAND = 5

    /**
     * Callback method called when TelnetClient receives a command or option negotiation command
     *
     * @param negotiation_code - type of (negotiation) command received (RECEIVED_DO, RECEIVED_DONT, RECEIVED_WILL, RECEIVED_WONT, RECEIVED_COMMAND)
     *
     * @param option_code      - code of the option negotiated, or the command code itself (e.g. NOP).
     */
    func receivedNegotiation(negotiation_code: Int64, option_code: Int64): Unit{

    }

    public init() { 

    }
}
