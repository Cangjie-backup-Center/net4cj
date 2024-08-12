package hnu.commons.net.telnet

/**
 * 实现telnet抑制继续选项
 */
public class SuppressGAOptionHandler <: TelnetOptionHandler {
    /**
     * 构造函数：初始和接受行为标志设置为 false
     */
    public init() {
        super(TelnetOption.SUPPRESS_GO_AHEAD, false, false, false, false)
    }

    /**
     * 构造函数：允许定义此选项的本地/远程激活所需的初始设置，以及在收到此选项的本地/远程激活请求时的行为。
     *
     * @param initlocal    - 如果设置为 true，则在连接时发送 WILL。
     * @param initremote   - 如果设置为 true，则在连接时发送 DO。
     * @param acceptlocal  - 如果设置为 true，则接受任何 DO 请求。
     * @param acceptremote - 如果设置为 true，则接受任何 WILL 请求。
     */
    public init(initlocal: Bool, initremote: Bool, acceptlocal: Bool, acceptremote: Bool) {
        super(TelnetOption.SUPPRESS_GO_AHEAD, initlocal, initremote, acceptlocal, acceptremote)
    }

}
