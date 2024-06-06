package hnu.commons.net.telnet

/**
 * Implements the telnet terminal type option RFC 1091.
 */
public class TerminalTypeOptionHandler <: TelnetOptionHandler {
    /**
     * Terminal type option
     */
    protected static let TERMINAL_TYPE = 24;

    /**
     * Send (for subnegotiation)
     */
    protected static let TERMINAL_TYPE_SEND = 1;

    /**
     * Is (for subnegotiation)
     */
    protected static let TERMINAL_TYPE_IS = 0;

    /**
     * Terminal type
     */
    private var termType: String

    /**
     * Constructor for the TerminalTypeOptionHandler. Initial and accept behavior flags are set to false
     *
     * @param termtype - terminal type that will be negotiated.
     */
    public init(termtype: String) {
        super(TelnetOption.TERMINAL_TYPE, false, false, false, false)
        termType = termtype
    }

    /**
     * Constructor for the TerminalTypeOptionHandler. Allows defining desired initial setting for local/remote activation of this option and behavior in case a
     * local/remote activation request for this option is received.
     *
     * @param termtype     - terminal type that will be negotiated.
     * @param initlocal    - if set to true, a {@code WILL} is sent upon connection.
     * @param initremote   - if set to true, a {@code DO} is sent upon connection.
     * @param acceptlocal  - if set to true, any {@code DO} request is accepted.
     * @param acceptremote - if set to true, any {@code WILL} request is accepted.
     */
    public init(termtype: String, initlocal: Bool, initremote: Bool, acceptlocal: Bool, acceptremote: Bool) {
        super(TelnetOption.TERMINAL_TYPE, initlocal, initremote, acceptlocal, acceptremote)
        termType = termtype
    }

    /**
     * Implements the abstract method of TelnetOptionHandler.
     *
     * @param suboptionData   - the sequence received, without IAC SB &amp; IAC SE
     * @param suboptionLength - the length of data in suboption_data
     * @return terminal type information
     */
    public override func answerSubnegotiation(suboptionData: Array<Int64>, suboptionLength: Int64): ?Array<Int64> {
        if (!suboptionData.isEmpty() && suboptionLength > 1 && !termType.isEmpty()) {
            if (suboptionData[0] == TERMINAL_TYPE && suboptionData[1] == TERMINAL_TYPE_SEND) {
                var response = Array<Int64>(termType.size + 2, item: 0)

                response[0] = TERMINAL_TYPE;
                response[1] = TERMINAL_TYPE_IS;
                for (ii in 0..termType.size) {
                    response[ii + 2] = Int64(termType[ii])
                }
                return response
            }
        }
        return None
    }
}
