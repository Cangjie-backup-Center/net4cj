package hnu.commons.net.telnet

/**
 * Implements the telnet echo option RFC 857.
 */
public class EchoOptionHandler <: TelnetOptionHandler {
    /**
     * Constructor for the EchoOptionHandler. Initial and accept behavior flags are set to false
     */
    public init() {
        super(TelnetOption.ECHO, false, false, false, false)
    }

    /**
     * Constructor for the EchoOptionHandler. Allows defining desired initial setting for local/remote activation of this option and behavior in case a
     * local/remote activation request for this option is received.
     *
     * @param initlocal    - if set to true, a WILL is sent upon connection.
     * @param initremote   - if set to true, a DO is sent upon connection.
     * @param acceptlocal  - if set to true, any DO request is accepted.
     * @param acceptremote - if set to true, any WILL request is accepted.
     */
    public init(initlocal: Bool, initremote: Bool, acceptlocal: Bool, acceptremote: Bool) {
        super(TelnetOption.ECHO, initlocal, initremote, acceptlocal, acceptremote)
    }

}
