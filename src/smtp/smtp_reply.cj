package commonsNet.smtp

/**
 * SMTP响应码 (RFC 821)
 */
public class SMTPReply {
    public static const SYSTEM_STATUS = 211
    public static const HELP_MESSAGE = 214
    public static const SERVICE_READY = 220
    public static const SERVICE_CLOSING_TRANSMISSION_CHANNEL = 221
    public static const ACTION_OK = 250
    public static const USER_NOT_LOCAL_WILL_FORWARD = 251
    public static const START_MAIL_INPUT = 354
    public static const SERVICE_NOT_AVAILABLE = 421
    public static const ACTION_NOT_TAKEN = 450
    public static const ACTION_ABORTED = 451
    public static const INSUFFICIENT_STORAGE = 452
    public static const UNRECOGNIZED_COMMAND = 500
    public static const SYNTAX_ERROR_IN_ARGUMENTS = 501
    public static const COMMAND_NOT_IMPLEMENTED = 502
    public static const BAD_COMMAND_SEQUENCE = 503
    public static const COMMAND_NOT_IMPLEMENTED_FOR_PARAMETER = 504
    public static const MAILBOX_UNAVAILABLE = 550
    public static const USER_NOT_LOCAL = 551
    public static const STORAGE_ALLOCATION_EXCEEDED = 552
    public static const MAILBOX_NAME_NOT_ALLOWED = 553
    public static const TRANSACTION_FAILED = 554

    private SMTPReply() {
    }

    /**
     * 测试回复代码是否为肯定的初步响应。所有以1开头的代码都是肯定的初步响应。
     *
     * 在收到肯定的初步响应后，在收到服务器的后续响应之前无法向SMTP服务器发出进一步的命令。\n
     * 注意：RFC 822中定义的SMTP命令没有提供这种类型的回复。
     *
     * @param reply 要测试的回复代码。
     * @return 如果回复代码是肯定的初步响应，则为true，否则为false。
     */
    public static func isPositivePreliminary(reply: Int64): Bool {
        return reply >= 100 && reply < 200
    }

    /**
     * 测试回复代码是否为肯定的完成响应。所有以2开头的代码都是肯定的完成响应。SMTP服务器将在命令最终成功完成时发送肯定的完成响应。
     *
     * @param reply 要测试的回复代码。
     * @return 如果回复代码是肯定的完成响应，则为true，否则为false。
     */
    public static func isPositiveCompletion(reply: Int64): Bool {
        return reply >= 200 && reply < 300
    }

    /**
     * 测试回复代码是否为肯定的中间响应。所有以3开头的代码都是肯定的中间响应。
     *
     * SMTP服务器将在多部分命令序列的一部分成功完成时发送肯定的中间响应。
     * 例如，在成功执行DATA命令后，将发送一个肯定的中间响应，表示服务器已准备好接收消息数据。
     *
     * @param reply 要测试的回复代码。
     * @return 如果回复代码是肯定的中间响应，则为true，否则为false。
     */
    public static func isPositiveIntermediate(reply: Int64): Bool {
        return reply >= 300 && reply < 400
    }

    /**
     * 测试回复代码是否为暂时的否定响应。所有以4开头的代码都是暂时的否定响应。SMTP服务器将在命令失败时发送一个暂时的否定响应，该命令重试可能会成功。
     * @param reply 要测试的回复代码。
     * @return 如果回复代码是暂时的否定响应，则为true，否则为false。
     */
    public static func isNegativeTransient(reply: Int64): Bool {
        return reply >= 400 && reply < 500
    }

    /**
     * 测试回复代码是否为永久的否定响应。所有以5开头的代码都是永久的否定响应。SMTP服务器将在无法成功重试的命令失败时发送永久的否定响应。
     * @param reply 要测试的回复代码。
     * @return 如果回复代码是永久的否定响应，则为true，否则为false。
     */
    public static func isNegativePermanent(reply: Int64): Bool {
        return reply >= 500 && reply < 600
    }
}
