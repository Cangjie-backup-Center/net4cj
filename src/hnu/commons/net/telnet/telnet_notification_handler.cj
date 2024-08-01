package hnu.commons.net.telnet

/**
 * TelnetNotificationHandler接口可用于处理在telnet会话上收到的选项协商命令的通知。
 * 用户可以实现此接口，并使用TelnetClient注册TelnetNotificationHandler，以接收选项协商命令的通知。
 */
public open class TelnetNotificationHandler {
    /**
     * 远程方发送了DO命令。
     */
    static let RECEIVED_DO = 1

    /**
     * 远程方发送了DONT命令。
     */
    static let RECEIVED_DONT = 2

    /**
     * 远程方发送了WILL命令。
     */
    static let RECEIVED_WILL = 3

    /**
     * 远程方发送了WONT命令。
     */
    static let RECEIVED_WONT = 4

    /**
     * 远程方发送了COMMAND命令。
     */
    static let RECEIVED_COMMAND = 5

    /**
     * TelnetClient收到命令或选项协商命令时调用的回调方法
     *
     * @param negotiation_code - 接收到的（协商）命令的类型（RECEID_DO、RECEID_DONT、RECEIED_WILL、received_WONT、RECEIVERD_command）
     *
     * @param option_code      - 协商的选项代码或命令代码本身（例如NOP）。
     */
    func receivedNegotiation(negotiation_code: Int64, option_code: Int64): Unit{
        var command: String
        match (negotiation_code) {
        case 1=>
            command = "DO"
        case 2=>
            command = "DONT"
        case 3=>
            command = "WILL"
        case 4=>
            command = "WONT"
        case 5=>
            command = "COMMAND"
        case _=>
            command = negotiation_code.toString() // Should not happen
        }
        println("Received " + command + " for option code " + option_code.toString())
    }

    public init() { 

    }
}
