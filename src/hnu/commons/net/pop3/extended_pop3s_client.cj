package hnu.commons.net.pop3

from encoding import base64.*
from crypto import digest.*
from encoding import hex.*

/**
 * The enumeration of currently-supported authentication methods.
 */
public enum AUTH_METHOD {
    /** The standardized (RFC4616) PLAIN method, which sends the password unencrypted (insecure). */
    |PLAIN

    /** The standardized (RFC2195) CRAM-MD5 method, which doesn't send the password (secure). */
    |CRAM_MD5

    public func getAuthName():String {
        return match (this) {
        case PLAIN => "PLAIN"
        case CRAM_MD5 => "CRAM_MD5"
        }
    }
}

/**
 * A POP3 Cilent class with protocol and authentication extensions support (RFC2449 and RFC2195).
 *
 * @see POP3Client
 * @since 3.0
 */
public class ExtendedPOP3Client <: POP3SClient {
    /**
     * The default ExtendedPOP3Client constructor. Creates a new Extended POP3 Client.
     *
     * @throws NoSuchAlgorithmException on error
     */
    public ExtendedPOP3Client() {
    }

    // /**
    //  * Authenticate to the POP3 server by sending the AUTH command with the selected mechanism, using the given user and the given password.
    //  *
    //  * @param method   the {@link AUTH_METHOD} to use
    //  * @param user the user name
    //  * @param password the password
    //  * @return True if successfully completed, false if not.
    //  * @throws IOException              If an I/O error occurs while either sending a command to the server or receiving a reply from the server.
    //  * @throws NoSuchAlgorithmException If the CRAM hash algorithm cannot be instantiated by the Java runtime system.
    //  * @throws InvalidKeyException      If the CRAM hash algorithm failed to use the given password.
    //  * @throws InvalidKeySpecException  If the CRAM hash algorithm failed to use the given password.
    //  */
    // public func auth(method: AUTH_METHOD, user: String, password: String): Bool {
    //     if (sendCommand(POP3Command.AUTH, method.getAuthName()) != POP3Reply.OK_INT) {
    //         return false;
    //     }

    //     match (method) {
    //     case PLAIN =>
    //         // the server sends an empty response ("+ "), so we don't have to read it.
    //         return sendCommand(toBase64String(("\000" + user + "\000" + password).toArray())) == POP3Reply.OK
    //     case CRAM_MD5 =>
    //         // get the CRAM challenge
    //         let serverChallenge: Array<Byte> = fromBase64String(getReplyString()[2..].trimAscii()).getOrThrow()
    //         // get the Mac instance
    //         var algorithm: HashType  =  HashType.SHA512
    //         var key = password.toArray()
    //         var hmac= HMAC(key, algorithm)
    //         // compute the result:
    //         let hmacResult = toHexString(digest(hmac, serverChallenge)).toArray()
    //         // join the byte arrays to form the reply
    //         let userNameBytes = user.toArray()
    //         var toEncode = Array<Byte>(userNameBytes.size + 1 + hmacResult.size, item: 0)
    //         userNameBytes.copyTo(toEncode, 0 , 0 , userNameBytes.size)
    //         toEncode[userNameBytes.size] = ' '
    //         hmacResult.copyTo(toEncode, 0 , userNameBytes.size + 1 , hmacResult.size)
    //         // send the reply and read the server code:
    //         return sendCommand(toBase64String(toEncode)) == POP3Reply.OK
    //     case _ =>
    //         return false
    //     }
    // }
}
