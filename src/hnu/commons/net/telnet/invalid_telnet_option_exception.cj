package hnu.commons.net.telnet

/**
 * The InvalidTelnetOptionException is the exception that is thrown whenever a TelnetOptionHandler with an invlaid option code is registered in TelnetClient
 * with addOptionHandler.
 */
public class InvalidTelnetOptionException <: Exception {

    private static let serialVersionUID: IntNative = -2516777155928793597

    /**
     * Option code
     */
    private var optionCode: Int64

    /**
     * Error message
     */
    private var msg: String

    /**
     * Constructor for the exception.
     *
     * @param message - Error message.
     * @param optcode - Option code.
     */
    public init(message: String, optcode: Int64) {
        optionCode = optcode
        msg = message
    }

    /**
     * Gets the error message of ths exception.
     *
     * @return the error message.
     */
    public func getMessage(): String {
        return msg + ": " + optionCode.toString()
    }
}
