package hnu.commons.net.telnet

/**
 * The TelnetOptionHandler class is the base class to be used for implementing handlers for telnet options.
 * <p>
 * TelnetOptionHandler implements basic option handling functionality and defines abstract methods that must be implemented to define subnegotiation behavior.
 * </p>
 */
public abstract class TelnetOptionHandler {
    /**
     * Option code
     */
    private var optionCode = -1

    /**
     * true if the option should be activated on the local side
     */
    private var initialLocal: Bool

    /**
     * true if the option should be activated on the remote side
     */
    private var initialRemote: Bool

    /**
     * true if the option should be accepted on the local side
     */
    private var acceptLocal: Bool

    /**
     * true if the option should be accepted on the remote side
     */
    private var acceptRemote: Bool

    /**
     * true if the option is active on the local side
     */
    private var doFlag: Bool = false

    /**
     * true if the option is active on the remote side
     */
    private var willFlag: Bool = false

    /**
     * Constructor for the TelnetOptionHandler. Allows defining desired initial setting for local/remote activation of this option and behavior in case a
     * local/remote activation request for this option is received.
     *
     * @param optcode      - Option code.
     * @param initlocal    - if set to true, a {@code WILL} is sent upon connection.
     * @param initremote   - if set to true, a {@code DO} is sent upon connection.
     * @param acceptlocal  - if set to true, any {@code DO} request is accepted.
     * @param acceptremote - if set to true, any {@code WILL} request is accepted.
     */
    public init(optcode: Int64, initlocal: Bool, initremote: Bool, acceptlocal: Bool, acceptremote: Bool) {
        optionCode = optcode
        initialLocal = initlocal
        initialRemote = initremote
        acceptLocal = acceptlocal
        acceptRemote = acceptremote
    }

    /**
     * Method called upon reception of a subnegotiation for this option coming from the other end.
     * <p>
     * This implementation returns null, and must be overridden by the actual TelnetOptionHandler to specify which response must be sent for the subnegotiation
     * request.
     * </p>
     *
     * @param suboptionData   - the sequence received, without IAC SB &amp; IAC SE
     * @param suboptionLength - the length of data in suboption_data
     * @return response to be sent to the subnegotiation sequence. TelnetClient will add IAC SB &amp; IAC SE. null means no response
     */
    public open func answerSubnegotiation(suboptionData: Array<Int64>, suboptionLength: Int64): ?Array<Int64> {
        return None
    }

    /**
     * Gets a boolean indicating whether to accept a DO request coming from the other end.
     *
     * @return true if a {@code DO} request shall be accepted.
     */
    public func getAcceptLocal(): Bool {
        return acceptLocal
    }

    /**
     * Gets a boolean indicating whether to accept a WILL request coming from the other end.
     *
     * @return true if a {@code WILL} request shall be accepted.
     */
    public func getAcceptRemote(): Bool {
        return acceptRemote
    }

    /**
     * Gets a boolean indicating whether a {@code DO} request sent to the other side has been acknowledged.
     *
     * @return true if a {@code DO} sent to the other side has been acknowledged.
     */
    func getDo(): Bool {
        return doFlag
    }

    /**
     * Gets a boolean indicating whether to send a WILL request to the other end upon connection.
     *
     * @return true if a {@code WILL} request shall be sent upon connection.
     */
    public func getInitLocal(): Bool {
        return initialLocal
    }

    /**
     * Gets a boolean indicating whether to send a DO request to the other end upon connection.
     *
     * @return true if a {@code DO} request shall be sent upon connection.
     */
    public func getInitRemote(): Bool {
        return initialRemote
    }

    /**
     * Gets the option code for this option.
     *
     * @return Option code.
     */
    public func getOptionCode(): Int64 {
        return optionCode
    }

    /**
     * Gets a boolean indicating whether a {@code WILL} request sent to the other side has been acknowledged.
     *
     * @return true if a {@code WILL} sent to the other side has been acknowledged.
     */
    func getWill(): Bool {
        return willFlag
    }

    /**
     * Sets behavior of the option for DO requests coming from the other end.
     *
     * @param accept - if true, subsequent DO requests will be accepted.
     */
    public func setAcceptLocal(accept: Bool): Unit {
        acceptLocal = accept
    }

    /**
     * Sets behavior of the option for {@code WILL} requests coming from the other end.
     *
     * @param accept - if true, subsequent {@code WILL} requests will be accepted.
     */
    public func setAcceptRemote(accept: Bool): Unit {
        acceptRemote = accept
    }

    /**
     * Sets this option whether a {@code DO} request sent to the other side has been acknowledged (invoked by TelnetClient).
     *
     * @param state - if true, a {@code DO} request has been acknowledged.
     */
    func setDo(state: Bool): Unit {
        doFlag = state
    }

    /**
     * Sets this option whether to send a {@code WILL} request upon connection.
     *
     * @param init - if true, a {@code WILL} request will be sent upon subsequent connections.
     */
    public func setInitLocal(_init: Bool): Unit {
        initialLocal = _init
    }

    /**
     * Sets this option whether to send a {@code DO} request upon connection.
     *
     * @param init - if true, a {@code DO} request will be sent upon subsequent connections.
     */
    public func setInitRemote(_init: Bool): Unit {
        initialRemote = _init
    }

    /**
     * Sets this option whether a {@code WILL} request sent to the other side has been acknowledged (invoked by TelnetClient).
     *
     * @param state - if true, a {@code WILL} request has been acknowledged.
     */
    func setWill(state: Bool): Unit {
        willFlag = state
    }

    /**
     * This method is invoked whenever this option is acknowledged active on the local end (TelnetClient sent a WILL, remote side sent a DO). The method is used
     * to specify a subnegotiation sequence that will be sent by TelnetClient when the option is activated.
     * <p>
     * This implementation returns null, and must be overriden by the actual TelnetOptionHandler to specify which response must be sent for the subnegotiation
     * request.
     * </p>
     *
     * @return subnegotiation sequence to be sent by TelnetClient. TelnetClient will add IAC SB &amp; IAC SE. null means no subnegotiation.
     */
    public open func startSubnegotiationLocal(): ?Array<Int64>{
        return None
    }

    /**
     * This method is invoked whenever this option is acknowledged active on the remote end (TelnetClient sent a DO, remote side sent a WILL). The method is
     * used to specify a subnegotiation sequence that will be sent by TelnetClient when the option is activated.
     * <p>
     * This implementation returns null, and must be overridden by the actual TelnetOptionHandler to specify which response must be sent for the subnegotiation
     * request.
     * </p>
     *
     * @return subnegotiation sequence to be sent by TelnetClient. TelnetClient will add IAC SB &amp; IAC SE. null means no subnegotiation.
     */
    public func startSubnegotiationRemote(): ?Array<Int64>{
        return None
    }
}
