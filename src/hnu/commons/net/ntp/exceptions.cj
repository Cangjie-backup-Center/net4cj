package hnu.commons.net.ntp

/**当解析为时间戳的字符串为 None 时抛出的异常。*/
public class NumberFormatException <: Exception {
    /**
     * 构造一个默认的 NumberFormatException 实例，默认异常信息为空。
     */
    public init() {}

    /**
     * 根据异常信息构造一个 NumberFormatException 实例。
     * @param message 异常信息
     */
    public init(message: String) {
        super(message)
    }
}

/**进行不支持的操作时抛出的异常。*/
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
