package hnu.commons.net.telnet

/**
 * Simple option handler that can be used for options that don't require subnegotiation.
 */
public class SimpleOptionHandler <: TelnetOptionHandler {
    /**
     * Constructor for the SimpleOptionHandler. Initial and accept behavior flags are set to false
     *
     * @param optcode - option code.
     */
    public init(optcode: Int64) {
        super(optcode, false, false, false, false)
    }

    /**
     * Constructor for the SimpleOptionHandler. Allows defining desired initial setting for local/remote activation of this option and behavior in case a
     * local/remote activation request for this option is received.
     *
     * @param optcode      - option code.
     * @param initlocal    - if set to true, a WILL is sent upon connection.
     * @param initremote   - if set to true, a DO is sent upon connection.
     * @param acceptlocal  - if set to true, any DO request is accepted.
     * @param acceptremote - if set to true, any WILL request is accepted.
     */
    public init(optcode: Int64, initlocal: Bool, initremote: Bool, acceptlocal: Bool, acceptremote: Bool) {
        super(optcode, initlocal, initremote, acceptlocal, acceptremote);
    }

}
