package commonsNet.ftp


/** FTP 响应码 */
public class FTPReply {

    /**响应码 110 */
    public static let RESTART_MARKER = 110;

    /**响应码 120 */
    public static let SERVICE_NOT_READY = 120;

    /**响应码 125 */
    public static let DATA_CONNECTION_ALREADY_OPEN = 125;

    /**响应码 150 */
    public static let FILE_STATUS_OK = 150;

    /**响应码 200 */
    public static let COMMAND_OK = 200;

    /**响应码 202 */
    public static let COMMAND_IS_SUPERFLUOUS = 202;

    /**响应码 211 */
    public static let SYSTEM_STATUS = 211;

    /**响应码 212 */
    public static let DIRECTORY_STATUS = 212;

    /**响应码 213 */
    public static let FILE_STATUS = 213;

    /**响应码 214 */
    public static let HELP_MESSAGE = 214;

    /**响应码 215 */
    public static let NAME_SYSTEM_TYPE = 215;

    /**响应码 220 */
    public static let SERVICE_READY = 220;

    /**响应码 221 */
    public static let SERVICE_CLOSING_CONTROL_CONNECTION = 221;

    /**响应码 225 */
    public static let DATA_CONNECTION_OPEN = 225;

    /**响应码 226 */
    public static let CLOSING_DATA_CONNECTION = 226;

    /**响应码 227 */
    public static let ENTERING_PASSIVE_MODE = 227;

    /**
     * 响应码 229
     */
    public static let ENTERING_EPSV_MODE = 229;

    /**响应码 230 */
    public static let USER_LOGGED_IN = 230;

    /**响应码 250 */
    public static let FILE_ACTION_OK = 250;

    /**响应码 257 */
    public static let PATHNAME_CREATED = 257;

    /**响应码 331 */
    public static let NEED_PASSWORD = 331;

    /**响应码 332 */
    public static let NEED_ACCOUNT = 332;

    /**响应码 350 */
    public static let FILE_ACTION_PENDING = 350;

    /**响应码 421 */
    public static let SERVICE_NOT_AVAILABLE = 421;

    /**响应码 425 */
    public static let CANNOT_OPEN_DATA_CONNECTION = 425;

    /**响应码 426 */
    public static let TRANSFER_ABORTED = 426;

    /**响应码 450 */
    public static let FILE_ACTION_NOT_TAKEN = 450;

    /**响应码 451 */
    public static let ACTION_ABORTED = 451;

    /**响应码 452 */
    public static let INSUFFICIENT_STORAGE = 452;

    /**响应码 500 */
    public static let UNRECOGNIZED_COMMAND = 500;

    /**响应码 501 */
    public static let SYNTAX_ERROR_IN_ARGUMENTS = 501;

    /**响应码 502 */
    public static let COMMAND_NOT_IMPLEMENTED = 502;

    /**响应码 503 */
    public static let BAD_COMMAND_SEQUENCE = 503;

    /**响应码 504 */
    public static let COMMAND_NOT_IMPLEMENTED_FOR_PARAMETER = 504;

    /**响应码 530 */
    public static let NOT_LOGGED_IN = 530;

    /**响应码 532 */
    public static let NEED_ACCOUNT_FOR_STORING_FILES = 532;

    /**响应码 550 */
    public static let FILE_UNAVAILABLE = 550;

    /**响应码 551 */
    public static let PAGE_TYPE_UNKNOWN = 551;

    /**响应码 552 */
    public static let STORAGE_ALLOCATION_EXCEEDED = 552;

    /**响应码 553 */
    public static let FILE_NAME_NOT_ALLOWED = 553;

    // FTPS Reply Codes

    /**
     * FTPS 响应码 234
     */
    public static let SECURITY_DATA_EXCHANGE_COMPLETE = 234;

    /**
     * FTPS 响应码 235
     */
    public static let SECURITY_DATA_EXCHANGE_SUCCESSFULLY = 235;

    /**
     * FTPS 响应码 334
     */
    public static let SECURITY_MECHANISM_IS_OK = 334;

    /**
     * FTPS 响应码 335
     */
    public static let SECURITY_DATA_IS_ACCEPTABLE = 335;

    /**
     * FTPS 响应码 431
     */
    public static let UNAVAILABLE_RESOURCE = 431;

    /**
     * FTPS 响应码 522
     */
    public static let BAD_TLS_NEGOTIATION_OR_DATA_ENCRYPTION_REQUIRED = 522;

    /**
     * FTPS 响应码 533
     */
    public static let DENIED_FOR_POLICY_REASONS = 533;

    /**
     * FTPS 响应码 534
     */
    public static let REQUEST_DENIED = 534;

    /**
     * FTPS 响应码 535
     */
    public static let FAILED_SECURITY_CHECK = 535;

    /**
     * FTPS 响应码 536
     */
    public static let REQUESTED_PROT_LEVEL_NOT_SUPPORTED = 536;

    /**
     * IPv6 错误代码，此处也用作 FTPS 错误代码回复。
     */
    public static let EXTENDED_PORT_FAILURE = 522;

    /**
     * 测试回复代码是否为以1开头的响应代码。这类响应代码表示指服务器已接收客户端请求，需要进一步处理。在收到服务器的后续响应之前，不能向FTP服务器发出进一步的命令。
     *
     * @param reply 要测试的回复代码
     * @return 如果回复代码以1开头，则返回 true ，否则返回 false 。
     */
    public static func isPositivePreliminary(code: Int64): Bool {
        return code >= 100 && code < 200;
    }

    /**
     * 测试回复代码是否为以2开头的响应代码。这类响应代码表示请求动作被成功的完成。
     *
     * @param reply 要测试的响应码
     * @return 如果回复代码以2开头，则返回 true ，否则返回 false 。
     */
    public static func isPositiveCompletion(code: Int64): Bool {
        return code >= 200 && code <= 300
    }

    /**
     * 测试回复代码是否为以3开头的响应代码。这类响应码表示命令已接受,需要客户端提供进一步的信息。例如，在成功执行 USER 命令后，将发送此类响应以指示服务器已准备好执行 PASS 命令。
     *
     * @param reply 要测试的回复代码
     * @return 如果回复代码以3开头，则返回 true ，否则返回 false 。
     */
    public static func isPositiveIntermediate(code: Int64): Bool {
        return code >= 300 && code < 400;
    }
}
