package hnu.commons.net.telnet

/**
 * 实现 telnet 终端类型选项
 */
public class TerminalTypeOptionHandler <: TelnetOptionHandler {
    /**
     * 终端类型选项
     */
    protected static let TERMINAL_TYPE = 24;

    /**
     * 发送（用于子协商）
     */
    protected static let TERMINAL_TYPE_SEND = 1;

    /**
     * 是（用于子协商）
     */
    protected static let TERMINAL_TYPE_IS = 0;

    /**
     * 终端类型
     */
    private var termType: String

    /**
     * 构造函数：初始和接受行为标志设置为 false
     *
     * @param termtype - 将要协商的终端类型
     */
    public init(termtype: String) {
        super(TelnetOption.TERMINAL_TYPE, false, false, false, false)
        termType = termtype
    }

    /**
     * 构造函数：允许定义此选项的本地/远程激活所需的初始设置，以及在收到此选项的本地/远程激活请求时的行为。
     *
     * @param termtype     - 将要协商的终端类型。
     * @param initlocal    - 如果设置为 true，则连接时会发送 WILL。
     * @param initremote   - 如果设置为 true，则在连接时发送 DO。
     * @param acceptlocal  - 如果设置为 true，则接受任何 DO 请求。
     * @param acceptremote - 如果设置为 true，则接受任何 WILL 请求。
     */
    public init(termtype: String, initlocal: Bool, initremote: Bool, acceptlocal: Bool, acceptremote: Bool) {
        super(TelnetOption.TERMINAL_TYPE, initlocal, initremote, acceptlocal, acceptremote)
        termType = termtype
    }

    /**
     * 实现TelnetOptionHandler的抽象方法。
     *
     * @param suboptionData   - 收到的序列，不含 IAC SB 和 IAC SE
     * @param suboptionLength - suboption_data 中数据的长度
     * @return 终端类型信息
     */
    public override func answerSubnegotiation(suboptionData: Array<Int64>, suboptionLength: Int64): ?Array<Int64> {
        if (!suboptionData.isEmpty() && suboptionLength > 1 && !termType.isEmpty()) {
            if (suboptionData[0] == TERMINAL_TYPE && suboptionData[1] == TERMINAL_TYPE_SEND) {
                var response = Array<Int64>(termType.size + 2, item: 0)

                response[0] = TERMINAL_TYPE;
                response[1] = TERMINAL_TYPE_IS;
                for (ii in 0..termType.size) {
                    response[ii + 2] = Int64(termType[ii])
                }
                return response
            }
        }
        return None
    }
}
