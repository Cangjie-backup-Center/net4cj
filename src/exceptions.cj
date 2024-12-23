package sftp

/** 
 * @file SFTP涉及到的自定义异常。
 */

/**
 * 在使用libssh2库时，出现在SFTP协议的通信过程外的错误。
 */
public class Libssh2Exception <: Exception {
    /** 创建Libssh2Exception实例。
     * @param error 错误代码
     */
    public init(error: Int32) {
        this("", error)
    }

    /**
     * 创建Libssh2Exception实例。
     * @param message 异常提示信息
     * @param error 错误代码
     */
    public init(message: String, error: Int32) {
        super("Error(${error}): ${message}")
    }

    public override func getClassName() {
        return "Libssh2Exception"
    }
}

/**
 * 在SFTP协议的通信过程中发生错误
 */
public class SftpException <: Exception {
    private static func sftpErrorMsg(error: UInt32) {
        let msg = [
            "OK",
            "EOF",
            "NO_SUCH_FILE",
            "PERMISSION_DENIED",
            "FAILURE",
            "BAD_MESSAGE",
            "NO_CONNECTION",
            "CONNECTION_LOST",
            "OP_UNSUPPORTED",
            "INVALID_HANDLE",
            "NO_SUCH_PATH",
            "FILE_ALREADY_EXISTS",
            "WRITE_PROTECT",
            "NO_MEDIA",
            "NO_SPACE_ON_FILESYSTEM",
            "QUOTA_EXCEEDED",
            "UNKNOWN_PRINCIPLE",
            "UNKNOWN_PRINCIPAL",
            "LOCK_CONFlICT",
            "LOCK_CONFLICT",
            "DIR_NOT_EMPTY",
            "NOT_A_DIRECTORY",
            "INVALID_FILENAME",
            "LINK_LOOP"
        ]
        let code = Int64(error)
        if (code < 0 || code >= msg.size) {
            return "UNKNOW"
        }
        return msg[code]
    }

    /**
     * 创建SftpException实例。
     * @param error 错误代码
     */
    public init(error: UInt32) {
        this("", error)
    }

    /**
     * 创建SftpException实例。
     * @param message 异常提示信息
     * @param error 错误代码
     */
    public init(message: String, error: UInt32) {
        super("${sftpErrorMsg(error)}(${error}): ${message}")
    }

    public override func getClassName() {
        return "SftpException"
    }
}
