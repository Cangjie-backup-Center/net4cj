package hnu.commons.net.smtp

public class SMTPCommand {
    public static let HELO = 0
    public static let MAIL = 1
    public static let RCPT = 2
    public static let DATA = 3
    public static let SEND = 4
    public static let SOML = 5
    public static let SAML = 6
    public static let RSET = 7
    public static let VRFY = 8
    public static let EXPN = 9
    public static let HELP = 10
    public static let NOOP = 11
    public static let TURN = 12
    public static let QUIT = 13
    public static let AUTH = 14
    public static let EHLO = 15
    private static let NEXT = 16
    public static let HELLO = 0
    public static let LOGIN = 0
    public static let MAIL_FROM = 1
    public static let RECIPIENT = 2
    public static let SEND_MESSAGE_DATA = 3
    public static let SEND_FROM = 4
    public static let SEND_OR_MAIL_FROM = 5
    public static let SEND_AND_MAIL_FROM = 6
    public static let RESET = 7
    public static let VERIFY = 8
    public static let EXPAND = 9
    public static let LOGOUT = 13
    private static let COMMANDS = ["HELO", "MAIL FROM:", "RCPT TO:", "DATA", "SEND FROM:", "SOML FROM:", "SAML FROM:", "RSET", "VRFY", "EXPN", "HELP", "NOOP", "TURN", "QUIT", "AUTH", "EHLO"]

    private SMTPCommand() {
        if (COMMANDS.size != 16) {
            throw Exception("Error in array definition");
        }
    }

    public static func getCommand(command: Int): String {
        return COMMANDS[command]
    }

}
