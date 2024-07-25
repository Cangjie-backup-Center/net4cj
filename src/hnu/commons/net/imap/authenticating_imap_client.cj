package hnu.commons.net.imap

from crypto import digest.HMAC
from crypto import digest.HashType
from encoding import base64.toBase64String
from encoding import base64.fromBase64String
from encoding import hex.toHexString

/**
 * 支持身份验证的IMAP客户端类。
 */
public class AuthenticatingIMAPClient <: IMAPSClient {

    /**
     * HMAC使用的hash算法
     */
    private static let MAC_ALGORITHM = HashType.MD5

    /**
     * 构造函数。将安全模式设置为显式（isImplicit=false）。
     */
    public init() {
        this(false)
    }

    /**
     * 构造函数。
     *
     * @param implicit 安全模式 (true-隐式模式/false-显式模式).
     */
    public init(isImplicit: Bool) {
        this(None, isImplicit)
    }

    /**
     * 构造函数。
     *
     * @param tlsConfig TLS客户端配置
     */
    public init(tlsConfig: TlsClientConfig) {
        this(tlsConfig, false)
    }

    /**
     * 构造函数。
     *
     * @param tlsConfig TLS客户端配置
     * @param implicit 安全模式 (true-隐式模式/false-显式模式).
     */
    public init(tlsConfig: ?TlsClientConfig, isImplicit: Bool) {
        super(tlsConfig, isImplicit)
    }

    /**
     * 使用给定的用户和给定的密码，通过使用所选机制发送AUTHENTICATE命令，进行身份验证。
     *
     * @param method   认证方法
     * @param user 用户
     * @param password 密码
     * @return 如果成功完成，则为true，否则为false。
     */
    public func auth(method: IMAP_AUTH_METHOD, user: String, password: String) {
        if (!IMAPReply.isContinuation(sendCommand(IMAPCommand.AUTHENTICATE, method.getAuthName()))) {
            return false
        }

        match (method) {
            case PLAIN =>
                // the server sends an empty response ("+ "), so we don't have to read it.
                let result = sendData(toBase64String("\0${user}\0${password}".toArray()))
                if (result == IMAPReply.OK) {
                    setState(IMAPState.AUTH_STATE)
                }
                return result == IMAPReply.OK

            case CRAM_MD5 =>
                // get the CRAM challenge (after "+ ")
                let serverChallenge = fromBase64String(getReplyString()[2..].trimAscii()).getOrThrow()
                // get the Mac instance
                let hmac = HMAC(password.toArray(), MAC_ALGORITHM)
                hmac.write(serverChallenge)
                // compute the result:
                let hmacResult = toHexString(hmac.finish())
                // send the reply and read the server code:
                let result = sendData(toHexString("${user} ${hmacResult}".toArray()))
                if (result == IMAPReply.OK) {
                    setState(IMAPState.AUTH_STATE)
                }
                return result == IMAPReply.OK

            case LOGIN =>
                // the server sends fixed responses (base64("Username") and
                // base64("Password")), so we don't have to read them.
                if (sendData(toBase64String(user.toArray())) != IMAPReply.CONT) {
                    return false
                }
                let result = sendData(toBase64String(password.toArray()))
                if (result == IMAPReply.OK) {
                    setState(IMAPState.AUTH_STATE)
                }
                return result == IMAPReply.OK

            case XOAUTH | XOAUTH2 =>
                let result = sendData(user)
                if (result == IMAPReply.OK) {
                    setState(IMAPState.AUTH_STATE)
                }
                return result == IMAPReply.OK
        }
        return false; // safety check
    }

    /**
     * 使用给定的用户和给定的密码，通过使用所选机制发送AUTHENTICATE命令，进行身份验证。
     *
     * @param method   认证方法
     * @param user 用户
     * @param password 密码
     * @return 如果成功完成，则为true，否则为false。
     */
    public func authenticate(method: IMAP_AUTH_METHOD, user: String, password: String) {
        return auth(method, user, password)
    }
}

/**
 * IAMP认证方式
 */
public enum IMAP_AUTH_METHOD {

    /** 标准化的（RFC4616）PLAIN方法，发送未加密（不安全）的密码。 */
    PLAIN
    |

        /** 标准化的（RFC2195）CRAM-MD5方法，不发送密码（安全）。*/
        CRAM_MD5
    |

        /** 标准化的Microsoft LOGIN方法，以未加密（不安全）的方式发送密码。*/
        LOGIN
    |

        /** XOAUTH */
        XOAUTH
    |

        /** XOAUTH 2 */
        XOAUTH2

    /**
     * 获取适用于服务器的给定身份验证方法的名称。
     *
     * @return 适用于服务器的给定身份验证方法的名称。
     */
    public func getAuthName() {
        return match (this) {
            case PLAIN => "PLAIN"
            case CRAM_MD5 => "CRAM-MD5"
            case LOGIN => "LOGIN"
            case XOAUTH => "XOAUTH"
            case XOAUTH2 => "XOAUTH2"
        }
    }
}
