package sftp

/** 
 * @file SFTP涉及到的自定义异常。
 */

/**
 * 在使用libssh2库时，出现在SFTP协议的通信过程外的错误。
 */
public class Libssh2Exception <: Exception {
    /**创建Libssh2Exception实例。*/
    public init() {}

    /**
     * 创建Libssh2Exception实例。
     * @param message 异常提示信息
     */
    public init(message: String) {
        super(message)
    }
}

/**
 * 在SFTP协议的通信过程中发生错误
 */
public class SftpException <: Exception {
    /**创建SftpException实例。*/
    public init() {}

    /**
     * 创建SftpException实例。
     * @param message 异常提示信息
     */
    public init(message: String) {
        super(message)
    }
}
