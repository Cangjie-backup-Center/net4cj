/**@file ftp实现涉及到的自定义异常。*/
package hnu.commons.net.ftp

/**
 * FTP 服务器由于客户端空闲或其他原因导致发送FTP回复代码421而过早关闭连接时抛出的异常。
 */
public class FTPConnectionClosedException <: Exception {
    /**
     * 构造一个默认的 FTPConnectionClosedException 实例，默认异常信息为空。
     */
    public init() {}

    /**
     * 根据异常信息构造一个 FTPConnectionClosedException 实例。
     * @param message 异常信息
     */
    public init(message: String) {
        super(message)
    }
}

/**
 * 当执行不支持操作时抛出的异常。
 */
public class UnsupportedOperationException <: Exception {
    /**
     * 构造一个默认的 UnsupportedOperationException 实例，默认异常信息为空。
     */
    public init() {}

    /**
     * 根据异常信息构造一个 UnsupportedOperationException 实例。
     * @param message 异常信息
     */
    public init(message: String) {
        super(message)
    }
}

/**
 * 解析器实例化时发生的任何任何错误时抛出的异常。
 */
public class ParserInitializationException <: Exception {
    /**
     * 构造一个默认的 ParserInitializationException 实例，默认异常信息为空。
     */
    public init() {}

    /**
     * 根据异常信息构造一个 ParserInitializationException 实例。
     * @param message 异常信息
     */
    public init(message: String) {
        super(message)
    }
}
