package hnu.commons.net.telnet

/**
 * Implements the telnet suppress go ahead option RFC 858.
 */
public class SuppressGAOptionHandler <: TelnetOptionHandler {
    /**
     * Constructor for the SuppressGAOptionHandler. Initial and accept behavior flags are set to false
     */
    public init() {
        super(TelnetOption.SUPPRESS_GO_AHEAD, false, false, false, false)
    }

    /**
     * Constructor for the SuppressGAOptionHandler. Allows defining desired initial setting for local/remote activation of this option and behavior in case a
     * local/remote activation request for this option is received.
     *
     * @param initlocal    - if set to true, a WILL is sent upon connection.
     * @param initremote   - if set to true, a DO is sent upon connection.
     * @param acceptlocal  - if set to true, any DO request is accepted.
     * @param acceptremote - if set to true, any WILL request is accepted.
     */
    public init(initlocal: Bool, initremote: Bool, acceptlocal: Bool, acceptremote: Bool) {
        super(TelnetOption.SUPPRESS_GO_AHEAD, initlocal, initremote, acceptlocal, acceptremote)
    }

}
