package hnu.commons.net.ftp

public class FTPReply {

    /** Reply code {@value}. */
    public static let RESTART_MARKER = 110;

    /** Reply code {@value}. */
    public static let SERVICE_NOT_READY = 120;

    /** Reply code {@value}. */
    public static let DATA_CONNECTION_ALREADY_OPEN = 125;

    /** Reply code {@value}. */
    public static let FILE_STATUS_OK = 150;

    /** Reply code {@value}. */
    public static let COMMAND_OK = 200;

    /** Reply code {@value}. */
    public static let COMMAND_IS_SUPERFLUOUS = 202;

    /** Reply code {@value}. */
    public static let SYSTEM_STATUS = 211;

    /** Reply code {@value}. */
    public static let DIRECTORY_STATUS = 212;

    /** Reply code {@value}. */
    public static let FILE_STATUS = 213;

    /** Reply code {@value}. */
    public static let HELP_MESSAGE = 214;

    /** Reply code {@value}. */
    public static let NAME_SYSTEM_TYPE = 215;

    /** Reply code {@value}. */
    public static let SERVICE_READY = 220;

    /** Reply code {@value}. */
    public static let SERVICE_CLOSING_CONTROL_CONNECTION = 221;

    /** Reply code {@value}. */
    public static let DATA_CONNECTION_OPEN = 225;

    /** Reply code {@value}. */
    public static let CLOSING_DATA_CONNECTION = 226;

    /** Reply code {@value}. */
    public static let ENTERING_PASSIVE_MODE = 227;

    /**
     * Reply code {@value}.
     */
    public static let ENTERING_EPSV_MODE = 229;

    /** Reply code {@value}. */
    public static let USER_LOGGED_IN = 230;

    /** Reply code {@value}. */
    public static let FILE_ACTION_OK = 250;

    /** Reply code {@value}. */
    public static let PATHNAME_CREATED = 257;

    /** Reply code {@value}. */
    public static let NEED_PASSWORD = 331;

    /** Reply code {@value}. */
    public static let NEED_ACCOUNT = 332;

    /** Reply code {@value}. */
    public static let FILE_ACTION_PENDING = 350;

    /** Reply code {@value}. */
    public static let SERVICE_NOT_AVAILABLE = 421;

    /** Reply code {@value}. */
    public static let CANNOT_OPEN_DATA_CONNECTION = 425;

    /** Reply code {@value}. */
    public static let TRANSFER_ABORTED = 426;

    /** Reply code {@value}. */
    public static let FILE_ACTION_NOT_TAKEN = 450;

    /** Reply code {@value}. */
    public static let ACTION_ABORTED = 451;

    /** Reply code {@value}. */
    public static let INSUFFICIENT_STORAGE = 452;

    /** Reply code {@value}. */
    public static let UNRECOGNIZED_COMMAND = 500;

    /** Reply code {@value}. */
    public static let SYNTAX_ERROR_IN_ARGUMENTS = 501;

    /** Reply code {@value}. */
    public static let COMMAND_NOT_IMPLEMENTED = 502;

    /** Reply code {@value}. */
    public static let BAD_COMMAND_SEQUENCE = 503;

    /** Reply code {@value}. */
    public static let COMMAND_NOT_IMPLEMENTED_FOR_PARAMETER = 504;

    /** Reply code {@value}. */
    public static let NOT_LOGGED_IN = 530;

    /** Reply code {@value}. */
    public static let NEED_ACCOUNT_FOR_STORING_FILES = 532;

    /** Reply code {@value}. */
    public static let FILE_UNAVAILABLE = 550;

    /** Reply code {@value}. */
    public static let PAGE_TYPE_UNKNOWN = 551;

    /** Reply code {@value}. */
    public static let STORAGE_ALLOCATION_EXCEEDED = 552;

    /** Reply code {@value}. */
    public static let FILE_NAME_NOT_ALLOWED = 553;

    // FTPS Reply Codes

    /**
     * FTPS reply code {@value}
     */
    public static let SECURITY_DATA_EXCHANGE_COMPLETE = 234;

    /**
     * FTPS reply code {@value}
     */
    public static let SECURITY_DATA_EXCHANGE_SUCCESSFULLY = 235;

    /**
     * FTPS reply code {@value}
     */
    public static let SECURITY_MECHANISM_IS_OK = 334;

    /**
     * FTPS reply code {@value}
     */
    public static let SECURITY_DATA_IS_ACCEPTABLE = 335;

    /**
     * FTPS reply code {@value}
     */
    public static let UNAVAILABLE_RESOURCE = 431;

    /**
     * FTPS reply code {@value}
     */
    public static let BAD_TLS_NEGOTIATION_OR_DATA_ENCRYPTION_REQUIRED = 522;

    /**
     * FTPS reply code {@value}
     */
    public static let DENIED_FOR_POLICY_REASONS = 533;

    /**
     * FTPS reply code {@value}
     */
    public static let REQUEST_DENIED = 534;

    /**
     * FTPS reply code {@value}
     */
    public static let FAILED_SECURITY_CHECK = 535;

    /**
     * FTPS reply code {@value}
     */
    public static let REQUESTED_PROT_LEVEL_NOT_SUPPORTED = 536;

    /**
     * IPv6 error codes.
     * <p>
     * Note this is also used as an FTPS error code reply
     * </p>
     */
    public static let EXTENDED_PORT_FAILURE = 522;

    public static func isPositivePreliminary(code: Int64): Bool {
        return code >= 100 && code < 200;
    }

    public static func isPositiveCompletion(code: Int64): Bool {
        return code >= 200 && code <= 300
    }

    public static func isPositiveIntermediate(code: Int64): Bool {
        return code >= 300 && code < 400;
    }
}
