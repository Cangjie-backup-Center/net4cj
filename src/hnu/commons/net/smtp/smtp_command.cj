package hnu.commons.net.smtp

/**
 * SMTP 指令 (RFC 821)
 */
public class SMTPCommand {
    public static const HELO = 0
    public static const MAIL = 1
    public static const RCPT = 2
    public static const DATA = 3
    public static const SEND = 4
    public static const SOML = 5
    public static const SAML = 6
    public static const RSET = 7
    public static const VRFY = 8
    public static const EXPN = 9
    public static const HELP = 10
    public static const NOOP = 11
    public static const TURN = 12
    public static const QUIT = 13

    /**
     * authorization 指令
     */
    public static const AUTH = 14

    /**
     *  extended hello 指令
     */
    public static const EHLO = 15

    private static const NEXT = EHLO + 1 //添加新条目时根据需要进行更新

    /**
     * 指令别名
     */
    public static const HELLO = HELO
    public static const LOGIN = HELO
    public static const MAIL_FROM = MAIL
    public static const RECIPIENT = RCPT
    public static const SEND_MESSAGE_DATA = DATA
    public static const SEND_FROM = SEND
    public static const SEND_OR_MAIL_FROM = SOML
    public static const SEND_AND_MAIL_FROM = SAML
    public static const RESET = RSET
    public static const VERIFY = VRFY
    public static const EXPAND = EXPN
    public static const LOGOUT = QUIT

    private static let COMMANDS = ["HELO", "MAIL FROM:", "RCPT TO:", "DATA", "SEND FROM:", "SOML FROM:", "SAML FROM:",
    "RSET", "VRFY", "EXPN", "HELP", "NOOP", "TURN", "QUIT", "AUTH", "EHLO"]

    static init() {
        if (COMMANDS.size != NEXT) {
            throw Exception("Error in array definition")
        }
    }

    private init() {
    }

    public static func getCommand(command: Int64): String {
        return COMMANDS[command]
    }
}
