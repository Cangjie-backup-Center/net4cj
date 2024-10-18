package commonsNet.smtp

import crypto.digest.HMAC
import crypto.digest.HashType
import encoding.base64.toBase64String
import encoding.base64.fromBase64String
import encoding.hex.toHexString
import net.tls.TlsClientConfig
import std.convert.Parsable


/**
* 支持认证的SMTP客户端。
*/
public class AuthenticatingSMTPClient <: SMTPSClient {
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
     * 向服务器发送ESMTP EHLO命令、接收回复并返回回复代码的便捷方法。
     *
     * @param hostname 发送者的主机名。
     * @return 从服务器收到的回复代码。
     */
    public func ehlo(hostname: String): Int64 {
        return this.sendCommand(SMTPCommand.EHLO, hostname)
    }

    /**
     * 通过发送带有给定主机名作为参数的EHLO命令登录ESMTP服务器。在执行任何邮件命令之前，您必须先登录。
     *
     * @param hostname 用来访问SMTP服务器的主机名。
     * @return 如果成功完成，则为true，否则为false。
     */
    public func elogin(hostname: String): Bool {
        return SMTPReply.isPositiveCompletion(this.ehlo(hostname))
    }

    /**
     * 通过发送带有客户端主机名作为参数的EHLO命令登录ESMTP服务器。在执行任何邮件命令之前，您必须先登录。
     *
     * @return 如果成功完成，则为true，否则为false。
     */
    public func elogin(): Bool {
        var host = this.getLocalAddress()
        // var name = host.hostName
        // if (name.isNone()) {
        //     name = host.toString()
        // }
        var name = host.toString()
        return SMTPReply.isPositiveCompletion(this.ehlo(name))
    }

    /**
     * 返回上次SMTP回复的增强回复代码的整数值。
     *
     * @return 上次SMTP回复的增强回复代码的整数值。第一个数字在第一个数组元素中。
     */
    public func getEnhancedReplyCode(): Array<Int64> {
        var reply = this.getReplyString()[4..]
        let parts = reply[0..(reply.indexOf(b' ').getOrThrow())].split(".")
        let res = Array<Int64>(parts.size, repeat: 0)
        for (i in 0..parts.size) {
            res[i] = Int64.parse(parts[i].trimAscii())
        }
        return res
    }

    /**
     *  使用给定的用户和给定的密码，通过使用所选机制发送AUTHENTICATE命令，进行身份验证。
     *
     * @param method  认证方法
     * @param user     用户
     * @param password 密码
     * @return 如果成功完成，则为true，否则为false。
     */
    public func auth(method: SMTP_AUTH_METHOD, user: String, password: String): Bool {
        if (!SMTPReply.isPositiveIntermediate(sendCommand(SMTPCommand.AUTH, method.getAuthName()))) {
            return false
        }

        match (method) {
            case PLAIN =>
                // the server sends an empty response ("334 "), so we don't have to read it.
                return SMTPReply.isPositiveCompletion(
                sendCommand(toBase64String("\0${user}\0${password}".toArray())))

            case CRAM_MD5 =>
                // get the CRAM challenge
                let serverChallenge = fromBase64String(getReplyString()[4..].trimAscii()).getOrThrow()
                // get the Mac instance
                let hmac = HMAC(password.toArray(), MAC_ALGORITHM)
                hmac.write(serverChallenge)
                // compute the result:
                let hmacResult = toHexString(hmac.finish())
                // send the reply and read the server code:
                return SMTPReply.isPositiveCompletion(sendCommand(toHexString("${user} ${hmacResult}".toArray())))

            case LOGIN =>
                // the server sends fixed responses (base64("Username") and
                // base64("Password")), so we don't have to read them.
                if (!SMTPReply.isPositiveIntermediate(sendCommand(toBase64String(user.toArray())))) {
                    return false
                }
                return SMTPReply.isPositiveCompletion(sendCommand(toBase64String(password.toArray())))

            case XOAUTH | XOAUTH2 => return SMTPReply.isPositiveIntermediate(
                sendCommand(toBase64String(user.toArray())))
        }
    }
}

/**
 * SMTP认证方式
 */
public enum SMTP_AUTH_METHOD {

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
    public func getAuthName(): String {
        match (this) {
            case PLAIN => "PLAIN"
            case CRAM_MD5 => "CRAM-MD5"
            case LOGIN => "LOGIN"
            case XOAUTH => "XOAUTH"
            case XOAUTH2 => "XOAUTH2"
        }
    }
}
