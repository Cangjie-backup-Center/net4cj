package hnu.commons.net.util

from crypto import x509.*

/**
 * Constants provided as public only for our own implementation, you can consider this private for now.
 *
 * @since 3.8.0
 */
public class NetConstants {

    /**
     * An empty immutable {@code String} array.
     */
    public static var EMPTY_STRING_ARRAY: Array<String> = []

    /**
     * An empty immutable {@code byte} array.
     */
    public static var EMPTY_BTYE_ARRAY: Array<Byte> = []

    /**
     * An empty immutable {link X509Certificate} array.
     */
    public static var EMPTY_X509_CERTIFICATE_ARRAY: Array<X509Certificate> = []

    /**
     * The index value when the end of the stream has been reached {@code -1}.
     *
     * @since 3.9.0
     */
    public static var EOS: Int64 = -1

    /**
     * Prevents instantiation.
     */
    private NetConstants() {
    }
}
