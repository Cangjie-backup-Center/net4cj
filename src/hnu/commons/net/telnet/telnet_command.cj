package hnu.commons.net.telnet

/**
 * TelnetCommand类不能实例化，只能用作telnet命令常量的仓库。
 */
public class TelnetCommand {
    /** 命令代码可以具有的最大值。这个值是255。 */
    public static let MAX_COMMAND_VALUE = 255

    /** 解释为命令代码。值为255。 */
    public static let IAC: Byte = 255

    /** 不要使用选项代码。值为254。 */
    public static let DONT: Byte = 254

    /** 请求使用选项代码。值为253。 */
    public static let DO: Byte = 253

    /** 拒绝使用选项代码。值为252。 */
    public static let WONT: Byte = 252

    /** 同意使用选项代码。值为251。*/
    public static let WILL: Byte = 251

    /** 启动子协商代码。值为250。 */
    public static let SB: Byte = 250

    /** 继续代码。值为249。 */
    public static let GA: Byte = 249

    /** 清除线路代码。值为248。 */
    public static let EL: Byte = 248

    /** 擦除字符代码。值为247。 */
    public static let EC: Byte = 247

    /** Are You There：值为246。 */
    public static let AYT: Byte = 246

    /** 中止输出代码。值为245 */
    public static let AO: Byte = 245

    /** 中断进程代码。值为244。 */
    public static let IP: Byte = 244

    /** 破解密码。值为243。 */
    public static let BREAK: Byte = 243

    /** 数据标记代码。值为242。 */
    public static let DM: Byte = 242

    /** 无操作代码。值为241。 */
    public static let NOP: Byte = 241

    /** 结束子协商代码。值为240。*/
    public static let SE: Byte = 240

    /** 记录代码结束。值为239。 */
    public static let EOR: Byte = 239

    /** 中止代码。值为238。 */
    public static let ABORT: Byte = 238

    /** 暂停流程代码。值为237。 */
    public static let SUSP: Byte = 237

    /** 文件结束代码。值为236。 */
    public static let EOF: Byte = 236

    /** 同步代码。值为242。 */
    public static let SYNCH: Byte = 242

    /** 命令的字符串表示。 */
    private static let commandString = ["IAC", "DONT", "DO", "WONT", "WILL", "SB", "GA", "EL", "EC", "AYT", "AO", "IP",
    "BRK", "DMARK", "NOP", "SE", "EOR", "ABORT", "SUSP", "EOF"]

    private static let FIRST_COMMAND = IAC
    private static let LAST_COMMAND = EOF

    /**
     * 返回与给定命令代码对应的telnet协议命令的字符串表示形式。
     *
     * @param code telnet协议命令的命令代码。
     * @return telnet协议命令的字符串表示形式。
     */
    public static func getCommand(code: Int64): String {
        return commandString[Int64(FIRST_COMMAND) - code]
    }

    /**
     * 确定给定的命令代码是否有效。如果有效则返回true，否则返回false。
     *
     * @param code 要测试的命令代码。
     * @return 如果命令代码有效，则为True，否则为false。
     **/
    public static func isValidCommand(code: Int64): Bool {
        return code <= Int64(FIRST_COMMAND) && code >= Int64(LAST_COMMAND)
    }

    private init() {
    }
}
