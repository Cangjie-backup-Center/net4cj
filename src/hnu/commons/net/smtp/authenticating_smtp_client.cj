package hnu.commons.net.smtp


public class AuthenticatingSMTPClient <: SMTPSClient {
    
    public AuthenticatingSMTPClient() {
    }

    public init(protocol: String) {
        super(protocol);
    }

    public init(proto: String, implicit: Bool) {
        super(proto, implicit);
    }

    public init(proto: String, implicit: Bool, encoding: String) {
        super(proto, implicit, encoding);
    }

    public init(implicit: Bool, ctx: SSLContext) {
        super(implicit, ctx)
    }

    public init(protocol: String, encoding: String) {
        super(protocol, false, encoding)
    }

    public func ehlo(hostname: String): Int64 {
        return this.sendCommand(15, hostname)
    }

    public func elogin(hostname: String): Bool {
        return SMTPReply.isPositiveCompletion(this.ehlo(hostname));
    }

    public func elogin(): Bool {
        var host = this.getLocalAddress()
        var name = host.hostName
        if (name.isNone()) {
            false
        } else {
            SMTPReply.isPositiveCompletion(this.ehlo(name.getOrThrow()))
        }
    }

    public func getEnhancedReplyCode(): Array<Int64> {
        var reply = this.getReplyString().toRuneArray()[4..].toString()
        var parts = reply.split(" ", 1)
        if (parts.size > 1) {
            parts = parts[0].split("\\.")
            var res = Array<Int64>()

            for(i in 0..parts.size) {
                res[i] = Int64.parse(parts[i])
            }
            return res
        }
        return Array<Int64>()
        
    }

    public func auth(method: AUTH_METHOD, username: String, password: String): Bool {
        if (!SMTPReply.isPositiveIntermediate(this.sendCommand(14, AUTH_METHOD.getAuthName(method)))) {
            return false;
        } else if (method.equals(AuthenticatingSMTPClient.AUTH_METHOD.PLAIN)) {
            return SMTPReply.isPositiveCompletion(this.sendCommand(Base64.encodeBase64StringUnChunked(("\u0000" + username + "\u0000" + password).getBytes(this.getCharset()))));
        } else if (method.equals(AuthenticatingSMTPClient.AUTH_METHOD.CRAM_MD5)) {
            byte[] serverChallenge = Base64.decodeBase64(this.getReplyString().substring(4).trim());
            Mac hmac_md5 = Mac.getInstance("HmacMD5");
            hmac_md5.init(new SecretKeySpec(password.getBytes(this.getCharset()), "HmacMD5"));
            byte[] hmacResult = this.convertToHexString(hmac_md5.doFinal(serverChallenge)).getBytes(this.getCharset());
            byte[] usernameBytes = username.getBytes(this.getCharset());
            byte[] toEncode = new byte[usernameBytes.length + 1 + hmacResult.length];
            System.arraycopy(usernameBytes, 0, toEncode, 0, usernameBytes.length);
            toEncode[usernameBytes.length] = 32;
            System.arraycopy(hmacResult, 0, toEncode, usernameBytes.length + 1, hmacResult.length);
            return SMTPReply.isPositiveCompletion(this.sendCommand(Base64.encodeBase64StringUnChunked(toEncode)));
        } else if (method.equals(AuthenticatingSMTPClient.AUTH_METHOD.LOGIN)) {
            return !SMTPReply.isPositiveIntermediate(this.sendCommand(Base64.encodeBase64StringUnChunked(username.getBytes(this.getCharset())))) ? false : SMTPReply.isPositiveCompletion(this.sendCommand(Base64.encodeBase64StringUnChunked(password.getBytes(this.getCharset()))));
        } else {
            return !method.equals(AuthenticatingSMTPClient.AUTH_METHOD.XOAUTH) && !method.equals(AuthenticatingSMTPClient.AUTH_METHOD.XOAUTH2) ? false : SMTPReply.isPositiveIntermediate(this.sendCommand(Base64.encodeBase64StringUnChunked(username.getBytes(this.getCharset()))));
        }
    }

    private func convertToHexString(a: Array<Byte>): String {
        var result = StringBuilder(a.size * 2)
        var var3 = a;
        var var4 = a.size

        for(var5 in 0..var4) {
            var element = var3[var5]
            if ((element & 255) <= 15) {
                result.append("0")
            }

            result.append(String(element & 255))
        }

        return result.toString();
    }

}

public enum AUTH_METHOD {
     |PLAIN
     |CRAM_MD5
     |LOGIN
     |XOAUTH
     |XOAUTH2

    public static func getAuthName(method: AUTH_METHOD): String {
        match (method) {
            case PLAIN => return "PLAIN"
            case CRAM_MD5 => return "CRAM-MD5"
            case CRAM_LOGINMD5 => return "LOGIN"
            case XOAUTH => return "XOAUTH"
            case XOAUTH2 => return "XOAUTH2"
            case _ => ""
        }
    }
}