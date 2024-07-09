package hnu.commons.net.smtp


public class SMTPReply {
    public static let SYSTEM_STATUS = 211
    public static let HELP_MESSAGE = 214
    public static let SERVICE_READY = 220
    public static let SERVICE_CLOSING_TRANSMISSION_CHANNEL = 221
    public static let ACTION_OK = 250
    public static let USER_NOT_LOCAL_WILL_FORWARD = 251
    public static let START_MAIL_INPUT = 354
    public static let SERVICE_NOT_AVAILABLE = 421
    public static let ACTION_NOT_TAKEN = 450
    public static let ACTION_ABORTED = 451
    public static let INSUFFICIENT_STORAGE = 452
    public static let UNRECOGNIZED_COMMAND = 500
    public static let SYNTAX_ERROR_IN_ARGUMENTS = 501
    public static let COMMAND_NOT_IMPLEMENTED = 502
    public static let BAD_COMMAND_SEQUENCE = 503
    public static let COMMAND_NOT_IMPLEMENTED_FOR_PARAMETER = 504
    public static let MAILBOX_UNAVAILABLE = 550
    public static let USER_NOT_LOCAL = 551
    public static let STORAGE_ALLOCATION_EXCEEDED = 552
    public static let MAILBOX_NAME_NOT_ALLOWED = 553
    public static let TRANSACTION_FAILED = 554

    private SMTPReply() {
    }

    public static func isPositivePreliminary(reply: Int64): Bool {
        return reply >= 100 && reply < 200
    }

    public static func isPositiveCompletion(reply: Int64): Bool {
        return reply >= 200 && reply < 300
    }

    public static func isPositiveIntermediate(reply: Int64): Bool {
        return reply >= 300 && reply < 400
    }

    public static func isNegativeTransient(reply: Int64): Bool {
        return reply >= 400 && reply < 500
    }

    public static func isNegativePermanent(reply: Int64): Bool {
        return reply >= 500 && reply < 600
    }
}
