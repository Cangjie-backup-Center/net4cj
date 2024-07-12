package hnu.commons.net.pop3

/**
 * POP3命令存储POP3命令代码常量
 */

public class POP3Command {
    /** 发送用户名 */
    public static let USER = 0
    /** 发送密码 */
    public static let PASS = 1
    /** 退出会话 */
    public static let QUIT = 2
    /** 获取状态 */
    public static let STAT = 3
    /** 列出邮件 */
    public static let LIST = 4
    /** 检索邮件 */
    public static let RETR = 5
    /** 删除邮件 */
    public static let DELE = 6
    /** 无操作。用作会话保持活动。 */
    public static let NOOP = 7
    /** 重置会话 */
    public static let RSET = 8
    /** 批准 */
    public static let APOP = 9
    /** 从邮件中检索前几行 */
    public static let TOP = 10
    /** 列出唯一的消息标识符 */
    public static let UIDL = 11
    /** 功能命令 */
    public static let CAPA = 12
    /** 身份验证*/
    public static let AUTH = 13

    private static let NEXT = AUTH + 1 // 添加新条目时根据需要进行更新

    static let commands: Array<String> = [ "USER", "PASS", "QUIT", "STAT", "LIST", "RETR", "DELE", "NOOP", "RSET", "APOP", "TOP", "UIDL", "CAPA", "AUTH" ]

    static init(){
        if (commands.size != NEXT) {
            throw IllegalStateException("Error in array definition")
        }
    }

    /**
     * 获取与命令代码相对应的POP3协议字符串命令
     *
     * @param command 命令代码
     *
     * @return 与命令代码相对应的POP3协议字符串命令
     */
    public static func getCommand(command: Int64): String {
        return commands[command]
    }

    /** 无法实例化 */
    private POP3Command() {
    }
}
