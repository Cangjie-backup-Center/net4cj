package hnu.commons.net.echo

import hnu.commons.net.discard.DiscardTCPClient
from std import io.InputStream

public class EchoTCPClient <: DiscardTCPClient {
    /** The default echo port. It is set to 7 according to RFC 862. */
    public static let ECHO_DEFAULT_PORT: UInt16 = 7;

    /**
     * The default EchoTCPClient constructor. It merely sets the default port to <code> DEFAULT_PORT </code>.
     */
    public EchoTCPClient() {
        setDefaultPort(ECHO_DEFAULT_PORT);
    }

    /**
     * Returns an InputStream from which you may read echoed data from the server. You should NOT close the InputStream when you're finished reading from it.
     * Rather, you should call {@link org.apache.commons.net.SocketClient#disconnect disconnect } to clean up properly.
     *
     * @return An InputStream from which you can read echoed data from the server.
     */
    public func getInputStream(): InputStream {
        return _input_;
    }
}
