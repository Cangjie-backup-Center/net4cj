package hnu.commons.net.telnet

/**
 * *InvalidTelnetOptionException是在TelnetClient中使用addOptionHandler注册具有invled选项代码的TelnetOptionHandler时引发的异常。
 */
public class InvalidTelnetOptionException <: Exception {

    private static let serialVersionUID: IntNative = -2516777155928793597

    /**
     * 选项代码
     */
    private var optionCode: Int64

    /**
     * 错误信息
     */
    private var msg: String

    /**
     * 构造函数
     *
     * @param message - 错误信息
     * @param optcode - 选项代码
     */
    public init(message: String, optcode: Int64) {
        optionCode = optcode
        msg = message
    }

    /**
     * 获取异常的错误消息。
     *
     * @return 错误信息
     */
    public func getMessage(): String {
        return msg + ": " + optionCode.toString()
    }
}
