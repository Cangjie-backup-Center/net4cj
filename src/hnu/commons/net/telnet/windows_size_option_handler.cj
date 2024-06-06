package hnu.commons.net.telnet

/**
 * Implements the telnet window size option RFC 1073.
 *
 * @since 2.0
 */
public class WindowSizeOptionHandler <: TelnetOptionHandler {
    /**
     * Window size option
     */
    protected static let WINDOW_SIZE = 31

    /**
     * Horizontal Size
     */
    private var width = 80

    /**
     * Vertical Size
     */
    private var height = 24

    /**
     * Constructor for the WindowSizeOptionHandler. Initial and accept behavior flags are set to false
     *
     * @param nWidth  - Window width.
     * @param nHeight - Window Height
     */
    public init(nWidth: Int64, nHeight: Int64) {
        super(TelnetOption.WINDOW_SIZE, false, false, false, false)

        width = nWidth
        height = nHeight
    }

    /**
     * Constructor for the WindowSizeOptionHandler. Allows defining desired initial setting for local/remote activation of this option and behavior in case a
     * local/remote activation request for this option is received.
     * <p>
     *
     * @param nWidth       - Window width.
     * @param nHeight      - Window Height
     * @param initlocal    - if set to true, a {@code WILL} is sent upon connection.
     * @param initremote   - if set to true, a {@code DO} is sent upon connection.
     * @param acceptlocal  - if set to true, any {@code DO} request is accepted.
     * @param acceptremote - if set to true, any {@code WILL} request is accepted.
     */
    public init(nWidth: Int64, nHeight: Int64, initlocal: Bool, initremote: Bool, acceptlocal: Bool, acceptremote: Bool) {
        super(TelnetOption.WINDOW_SIZE, initlocal, initremote, acceptlocal, acceptremote)

        width = nWidth
        height = nHeight
    }

    /**
     * Implements the abstract method of TelnetOptionHandler. This will send the client Height and Width to the server.
     *
     * @return array to send to remote system
     */
    public override func startSubnegotiationLocal(): ?Array<Int64> {
        let nCompoundWindowSize = width * 0x10000 + height
        var nResponseSize = 5
        var nIndex: Int64 = 1
        var nShift: Int64 = 24
        var nTurnedOnBits: Int64

        if (width % 0x100 == 0xFF) {
            nResponseSize += 1
        }

        if (width / 0x100 == 0xFF) {
            nResponseSize += 1
        }

        if (height % 0x100 == 0xFF) {
            nResponseSize += 1
        }

        if (height / 0x100 == 0xFF) {
            nResponseSize += 1
        }

        //
        // allocate response array
        //
        var response = Array<Int64>(nResponseSize, item: 0)

        //
        // Build response array.
        // ---------------------
        // 1. put option name.
        // 2. loop through Window size and fill the values,
        // 3. duplicate 'ff' if needed.
        //

        response[0] = WINDOW_SIZE // 1 //
        // 2 //
        while (nIndex < nResponseSize) {
            nTurnedOnBits = 0xFF;
            nTurnedOnBits <<= nShift
            response[nIndex] = (nCompoundWindowSize & nTurnedOnBits) >> nShift

            if (response[nIndex] == 0xff) { // 3 //
                nIndex++
                response[nIndex] = 0xff
            }
            nShift -= 8
            nIndex++
        }

        return response
    }

}
