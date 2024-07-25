package hnu.commons.net.pop3

/**
 * POP3Reply： 存储POP3回复代码常量
 */

 public class POP3Reply {
    /** 指示操作成功的回复代码 */
    public static let OK: Int64 = 0

    /** 指示操作失败的回复代码 */
    public static let ERROR: Int64 = 1

    /**
     * 指示对命令的中间响应的应答代码
     */
    public static let OK_INT: Int64 = 2

    /** 无法实例化 */
    private POP3Reply() {
    }
}