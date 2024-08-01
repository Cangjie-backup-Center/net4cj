package hnu.commons.net.telnet

/**
 * 简单的选项处理程序，可用于不需要子协商的选项。
 */
public class SimpleOptionHandler <: TelnetOptionHandler {
    /**
     * 构造函数：初始和接受行为标志设置为false
     *
     * @param optcode：选项代码
     */
    public init(optcode: Int64) {
        super(optcode, false, false, false, false)
    }

    /**
     * 构造函数：允许定义此选项的本地/远程激活所需的初始设置，以及在收到此选项的远程/本地激活请求时的行为。
     *
     * @param optcode      -选项代码
     * @param initlocal    -如果设置为true，则连接时会发送一个WILL。
     * @param initremote   -如果设置为true，则在连接时发送DO。
     * @param acceptlocal  -如果设置为true，则接受任何DO请求。
     * @param acceptremote -如果设置为true，则接受任何WILL请求。
     */
    public init(optcode: Int64, initlocal: Bool, initremote: Bool, acceptlocal: Bool, acceptremote: Bool) {
        super(optcode, initlocal, initremote, acceptlocal, acceptremote);
    }

}
