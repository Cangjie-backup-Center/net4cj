package commonsNet.telnet

/**
 * TelnetOptionHandler 类是用于实现 telnet 选项处理程序的基类。
 *
 * TelnetOptionHandler 实现了基本的选项处理功能，并定义了必须实现的抽象方法来定义子协商行为。
 */
public abstract class TelnetOptionHandler {
    /**
     * 选项代码
     */
    private var optionCode = -1

    /**
     * 如果该选项应在本地激活，则为 true。
     */
    private var initialLocal: Bool

    /**
     * 如果该选项应在远程端激活，则为 true
     */
    private var initialRemote: Bool

    /**
     * 如果该选项应在本地接受，则为 true
     */
    private var acceptLocal: Bool

    /**
     * 如果该选项应在远程端接受，则为 true
     */
    private var acceptRemote: Bool

    /**
     * 如果该选项在本地有效，则为 true
     */
    private var doFlag: Bool = false

    /**
     * 如果该选项在远程端处于活动状态，则为 true
     */
    private var willFlag: Bool = false

    /**
     * 构造函数：允许定义此选项的本地/远程激活所需的初始设置，以及在收到此选项的本地/远程激活请求时的行为。
     *
     * @param optcode      - 选项代码
     * @param initlocal    - 如果设置为 true，则连接时会发送 WILL。
     * @param initremote   - 如果设置为 true，则连接时会发送 DO。
     * @param acceptlocal  - 如果设置为 true，则接受任何 DO 请求。
     * @param acceptremote - 如果设置为 true，则接受任何 WILL 请求。
     */
    public init(optcode: Int64, initlocal: Bool, initremote: Bool, acceptlocal: Bool, acceptremote: Bool) {
        optionCode = optcode
        initialLocal = initlocal
        initialRemote = initremote
        acceptLocal = acceptlocal
        acceptRemote = acceptremote
    }

    /**
     * 在接收到来自另一端的此选项的子协商时调用的方法。
     *
     * 此实现返回 None，并且必须由实际的 TelnetOptionHandler 覆盖以指定必须为子协商请求发送哪个响应。
     *
     * @param suboptionData   - 收到的序列，不含 IAC SB 和 IAC SE
     * @param suboptionLength - suboption_data 中数据的长度
     * @return 发送给子协商序列的响应。TelnetClient 将添加 IAC SB 和 IAC SE。null 表示无响应
     */
    public open func answerSubnegotiation(suboptionData: Array<Int64>, suboptionLength: Int64): ?Array<Int64> {
        return None
    }

    /**
     * 获取一个布尔值，指示是否接受来自另一端的 DO 请求。
     *
     * @return 如果接受 DO 请求，则返回 true。
     */
    public func getAcceptLocal(): Bool {
        return acceptLocal
    }

    /**
     * 获取一个布尔值，指示是否接受来自另一端的 WILL 请求。
     *
     * @return 如果 WILL 请求被接受，则返回 true。
     */
    public func getAcceptRemote(): Bool {
        return acceptRemote
    }

    /**
     * 获取一个布尔值，指示发送到另一端的 DO 请求是否已被确认。
     *
     * @return 如果发送给另一端的 DO 已经被确认，则为 true。
     */
    func getDo(): Bool {
        return doFlag
    }

    /**
     * 获取一个布尔值，指示在连接时是否向另一端发送 WILL 请求。
     *
     * @return 如果在连接时发送 WILL 请求，则为 true。
     */
    public func getInitLocal(): Bool {
        return initialLocal
    }

    /**
     * 获取一个布尔值，指示是否在连接时向另一端发送 DO 请求。
     *
     * @return 如果在连接时要发送 DO 请求，则为 true。
     */
    public func getInitRemote(): Bool {
        return initialRemote
    }

    /**
     * 获取此选项的选项代码。
     *
     * @return 选项代码
     */
    public func getOptionCode(): Int64 {
        return optionCode
    }

    /**
     * 获取一个布尔值，指示发送到另一端的 WILL 请求是否已被确认。
     *
     * @return 如果发送给另一方的 WILL 已经被确认，则为 true。
     */
    func getWill(): Bool {
        return willFlag
    }

    /**
     * 设置来自另一端的 DO 请求选项的行为。
     *
     * @param accept-如果为真，则后续 DO 请求将被接受。
     */
    public func setAcceptLocal(accept: Bool): Unit {
        acceptLocal = accept
    }

    /**
     * 设置来自另一端的 WILL 请求选项的行为。
     *
     * @param accept - 如果为真，则后续 WILL 请求将被接受。
     */
    public func setAcceptRemote(accept: Bool): Unit {
        acceptRemote = accept
    }

    /**
     * 设置此选项，确定发送到另一端的 DO 请求是否已被确认。
     *
     * @param state - 如果为真，则表示 {@code DO} 请求已经被确认。
     */
    func setDo(state: Bool): Unit {
        doFlag = state
    }

    /**
     * 设置此选项是否在连接时发送 WILL 请求。
     *
     * @param init - 如果为真，则在后续连接时将发送 WILL 请求。
     */
    public func setInitLocal(_init: Bool): Unit {
        initialLocal = _init
    }

    /**
     * 设置此选项是否在连接时发送 DO 请求。
     *
     * @param init - 如果为真，则在后续连接时将发送 DO 请求。
     */
    public func setInitRemote(_init: Bool): Unit {
        initialRemote = _init
    }

    /**
     * 设置此选项，确定发送到另一端的 WILL 请求是否已被确认。
     *
     * @param state - 如果为真，则表示 WILL 请求已经被确认。
     */
    func setWill(state: Bool): Unit {
        willFlag = state
    }

    /**
     * 每当本地端确认此选项有效时（TelnetClient 发送 WILL，远程端发送 DO），都会调用此方法。
     *
     * 该方法用于指定激活选项时 TelnetClient 将发送的子协商序列。
     * 此实现返回None，并且必须由实际的 TelnetOptionHandler 覆盖以指定必须为子协商请求发送哪个响应。
     *
     * @return TelnetClient 将发送的子协商序列。TelnetClient 将添加 IAC SB 和 IAC SE。None表示没有子协商。
     */
    public open func startSubnegotiationLocal(): ?Array<Int64>{
        return None
    }

    /**
     * 每当远程端确认此选项有效时（TelnetClient 发送 DO，远程端发送 WILL），都会调用此方法
     *
     * 该方法用于指定激活选项时 TelnetClient 将发送的子协商序列。
     * 此实现返回 None，并且必须由实际的 TelnetOptionHandler 覆盖以指定必须为子协商请求发送哪个响应。
     *
     * @return TelnetClient 将发送的子协商序列。TelnetClient 将添加 IAC SB 和 IAC SE。None表示没有子协商。
     */
    public func startSubnegotiationRemote(): ?Array<Int64>{
        return None
    }
}
