package hnu.commons.net.discard

import hnu.commons.net.SocketClient
from std import io.OutputStream

public open class DiscardTCPClient <: SocketClient {
    /** The default discard port. It is set to 9 according to RFC 863. */
    public static let DISCARD_DEFAULT_PORT: UInt16 = 9;

    /**
     * The default DiscardTCPClient constructor. It merely sets the default port to <code> DEFAULT_PORT </code>.
     */
    public DiscardTCPClient() {
        //setDefaultPort(DEFAULT_PORT)
        _defaultPort_ = DISCARD_DEFAULT_PORT
    }

    /**
     * Returns an OutputStream through which you may write data to the server. You should NOT close the OutputStream when you're finished reading from it.
     * Rather, you should call {@link org.apache.commons.net.SocketClient#disconnect disconnect } to clean up properly.
     *
     * @return An OutputStream through which you can write data to the server.
     */
    public func getOutputStream(): OutputStream {
        return _output_;
    }
}
