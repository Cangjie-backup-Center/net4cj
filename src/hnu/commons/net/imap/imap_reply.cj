package hnu.commons.net.imap

import hnu.commons.net.MalformedServerReplyException
from std import convert.Parsable
from std import regex.Regex

/**
 * IMAPReply记录IMAP回复代码常量。
 */
public class IMAPReply {

    /** 表示操作成功的回复代码。 */
    public static let OK = 0

    /** 表示操作失败的回复代码。 */
    public static let NO = 1

    /** 表示命令被拒绝的回复代码。*/
    public static let BAD = 2

    /** 指示继续命令的回复代码。 */
    public static let CONT = 3

    /**
     * 表示部分响应的回复代码。当注册了一个块侦听器并且侦听器请求清除回复行时，会返回此选项。
     */
    public static let PARTIAL = 3

    /** 表示操作成功的IMAP回复字符串。 */
    private static let IMAP_OK = "OK"

    /** 表示操作失败的IMAP回复字符串。*/
    private static let IMAP_NO = "NO"

    /** 表示命令拒绝的IMAP回复字符串。 */
    private static let IMAP_BAD = "BAD"

    // 无标记回复的行首
    private static let IMAP_UNTAGGED_PREFIX = "* "

    // 继续回复的行首
    private static let IMAP_CONTINUATION_PREFIX = "+"

    private static let TAGGED_RESPONSE = "^\\[A-Z]+ (\\S+).*"

    // tag cannot contain: + ( ) { SP CTL % * " \ ]
    private static let TAGGED_PATTERN = Regex(TAGGED_RESPONSE)

    private static let UNTAGGED_RESPONSE = "^\\* (\\S+).*"
    private static let UNTAGGED_PATTERN = Regex(UNTAGGED_RESPONSE)

    private static let LITERAL_PATTERN = Regex("\\{(\\d+)\\}$") // {dd}

    /**
     * 将有标签响应中的字符串回复代码（OK、NO、BAD）解释为整数。
     *
     * @param line 要检查的有标签响应行
     * @return {@link #OK} 或 {@link #NO} 或 {@link #BAD} 或 {@link #CONT}
     */
    public static func getReplyCode(line: String) {
        return getReplyCode(line, TAGGED_PATTERN)
    }

    // 辅助方法，用于处理有标签和无标签的回复。
    private static func getReplyCode(line: String, pattern: Regex): Int64 {
        if (isContinuation(line)) {
            return CONT
        }
        if (let Some(m) <- pattern.matches(line)) {
            let code = m.matchStr(1)
            if (code == IMAP_OK) {
                return OK
            }
            if (code == IMAP_BAD) {
                return BAD
            }
            if (code == IMAP_NO) {
                return NO
            }
        }

        throw MalformedServerReplyException("Received unexpected IMAP protocol response from server: '" + line + "'.")
    }

    /**
     * 将无标签响应中的字符串回复代码（OK、NO、BAD）解释为整数。
     *
     * @param line 要检查的无标签响应行
     * @return {@link #OK} 或 {@link #NO} 或 {@link #BAD} 或 {@link #CONT}
     */
    public static func getUntaggedReplyCode(line: String) {
        return getReplyCode(line, UNTAGGED_PATTERN)
    }

    /**
     * 检查回复行是否延续，即以"+"开头
     *
     * @param replyCode 要检查的代码
     * @return true如果响应是延续
     */
    public static func isContinuation(replyCode: Int64) {
        return replyCode == CONT
    }

    /**
     * 检查回复行是否延续，即以"+"开头
     *
     * @param line 要检查的行
     * @return true如果响应行是延续
     */
    public static func isContinuation(line: String) {
        return line.startsWith(IMAP_CONTINUATION_PREFIX)
    }

    /**
     * 检查回复代码是否表示成功
     *
     * @param replyCode 要检查的代码
     * @return true如果代码等于{@link#OK}
     */
    public static func isSuccess(replyCode: Int64) {
        return replyCode == OK
    }

    /**
     * 检查回复行是否无标签，例如"* OK ..."
     *
     * @param line 要检查的行
     * @return true如果是无标签的行
     */
    public static func isUntagged(line: String) {
        return line.startsWith(IMAP_UNTAGGED_PREFIX)
    }

    /**
     * 检查该行是否引入了内容，即以{dd}结尾
     *
     * @param line 要检查的行
     * @return 内容长度，没有内容时返回-1
     */
    public static func literalCount(line: String) {
        if (let Some(d) <- LITERAL_PATTERN.matcher(line).find()) {
            return Int64.parse(d.matchStr(1)) // Should always parse because we matched \d+
        }
        return -1
    }
}
