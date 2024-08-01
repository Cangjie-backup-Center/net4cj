package hnu.commons.net.telnet

import hnu.commons.net.SocketClient
from std import io.*
from std import console.*
from std import sync.*
from std import time.*

public open class Telnet <: SocketClient {
    static let debug = false

    static let debugoptions =  false

    static let COMMAND_DO = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.DO )]

    static let COMMAND_DONT = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.DONT )]

    static let COMMAND_WILL = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.WILL )]

    static let COMMAND_WONT = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.WONT )]

    static let COMMAND_SB = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.SB )]

    static let COMMAND_SE = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.SE )]

    static let WILL_MASK = 0x01
    static let DO_MASK = 0x02
    static let REQUESTED_WILL_MASK = 0x04
    static let REQUESTED_DO_MASK = 0x08

    static let DEFAULT_PORT: UInt16 = 23

    /**
     * 终端类型选项
     */
    protected static let TERMINAL_TYPE = 24
    /**
     * 发送（用于子协商）
     */
    protected static let TERMINAL_TYPE_SEND = 1
    /**
     * 是否（用于子协商）
     */
    protected static let TERMINAL_TYPE_IS = 0

    /**
     * Is序列（用于子协商）
     */
    static let COMMAND_IS = [ UInt8( TERMINAL_TYPE ), UInt8( TERMINAL_TYPE_IS )]

    /**
     * AYT序列
     */
    static let COMMAND_AYT = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.AYT )]

    private var doResponse: Array<Int64>

    private var willResponse: Array<Int64>

    private var options: Array<Int64>

    protected var _input_: ?InputStream

    protected var _output_: ?OutputStream

    protected let lock = ReentrantMutex()
    /**
     * 终端类型
     */
    private var terminalType: String

    /**
     * 选项处理数组
     */
    private var optionHandlers: Array<?TelnetOptionHandler>

    /**
     * 监视器等待AYT
     */
    private var aytMonitor = Monitor()

    /**
     * AYT标志
     */
    private var aytFlag = true

    /**
     * 监视流
     */
    private var spyStream: ?OutputStream

    /**
     * 通知处理程序
     */
    private var notifhand: ?TelnetNotificationHandler

    /**
     * 空构造函数
     */
    public init() {
        _defaultPort_ = DEFAULT_PORT
        doResponse = Array<Int64>(TelnetOption.MAX_OPTION_VALUE + 1, item: 0)
        willResponse = Array<Int64>(TelnetOption.MAX_OPTION_VALUE + 1, item: 0)
        options = Array<Int64>(TelnetOption.MAX_OPTION_VALUE + 1, item: 0)
        optionHandlers = Array<?TelnetOptionHandler>(TelnetOption.MAX_OPTION_VALUE + 1, item: None)
        notifhand = None
        spyStream = None
        terminalType = ""
        _input_ = None
        _output_ = None
    }

    /**
     * 允许指定终端类型。
     *
     * @param termtype - 待协商的终端类型（ej.VT100）
     */
    public init(termtype: String) {
        _defaultPort_ = DEFAULT_PORT
        doResponse = Array<Int64>(TelnetOption.MAX_OPTION_VALUE + 1, item: 0)
        willResponse = Array<Int64>(TelnetOption.MAX_OPTION_VALUE + 1, item: 0)
        options = Array<Int64>(TelnetOption.MAX_OPTION_VALUE + 1, item: 0)
        terminalType = termtype
        optionHandlers = Array<?TelnetOptionHandler>(TelnetOption.MAX_OPTION_VALUE + 1, item: None)
        notifhand = None
        spyStream = None
        _input_ = None
        _output_ = None
    }

    /**
     * 调用连接。
     *
     * @throws IOException 
     */
    protected override open func _connectAction_(): Unit {
        /* 清除每个连接的选项信息 */
        for (ii in 0..TelnetOption.MAX_OPTION_VALUE + 1) {
            doResponse[ii] = 0
            willResponse[ii] = 0
            options[ii] = 0
            if (optionHandlers[ii].isSome()) {
                optionHandlers[ii].getOrThrow().setDo(false)
                optionHandlers[ii].getOrThrow().setWill(false)
            }
        }

        super._connectAction_()
        _input_ = _socket_.getOrThrow()
        _output_ = _socket_.getOrThrow()

        /* 打开TelnetOptionHandler功能 */
        for (ii in 0..TelnetOption.MAX_OPTION_VALUE + 1) {
            if (optionHandlers[ii].isSome()) {
                if (optionHandlers[ii].getOrThrow().getInitLocal()) {
                    requestWill(optionHandlers[ii].getOrThrow().getOptionCode())
                }

                if (optionHandlers[ii].getOrThrow().getInitRemote()) {
                    requestDo(optionHandlers[ii].getOrThrow().getOptionCode())
                }
            }
        }
    }

    /**
     * 注册OutputStream以监视Telnet会话中发生的事情。
     *
     * @param spystream - 会话活动将在OutputStream上得到响应。
     */
    func _registerSpyStream(spystream: OutputStream): Unit {
        spyStream = spystream
    }

    /**
     * 发送 AYT 序列并等待结果。
     *
     * @param timeout - 等待回应的时间。
     * @throws IOException              
     * @throws IllegalArgumentException 
     * @throws InterruptedException     
     * @return 如果 AYT 收到响应则为 true，否则为 false
     **/
    func _sendAYT(_timeout: Duration): Bool {
        var retValue = false
        synchronized (aytMonitor) {
            synchronized (lock) {
                aytFlag = false;
                _output_.getOrThrow().write(COMMAND_AYT)
                _output_.getOrThrow().flush()
            }
            aytMonitor.wait(timeout: _timeout)
            if (!aytFlag) {
                aytFlag = true;
            } else {
                retValue = true;
            }
        }

        return retValue;
    }

    /**
     * 发送命令，自动添加 IAC 前缀并刷新输出。
     *
     * @param cmd - 要发送的命令数据
     * @throws IOException 
     */
    func _sendCommand(cmd: Byte): Unit {
        synchronized(lock){
            _output_.getOrThrow().write(UInt8(TelnetCommand.IAC))
            _output_.getOrThrow().write(cmd)
            _output_.getOrThrow().flush()
        }
    }

    /**
     * 管理终端类型的子协商。
     *
     * @param subn - 要发送的子协商数据
     * @throws IOException - I/O 异常。
     **/
    func _sendSubnegotiation(subn: Array<Int64>): Unit {
        synchronized(lock){
            if (debug) {
                Console.stdErr.writeln("SEND SUBNEGOTIATION: ")
                if (!subn.isEmpty()) {
                    Console.stdErr.writeln(subn.toString())
                }
            }
            if (!subn.isEmpty()) {
                _output_.getOrThrow().write(COMMAND_SB);
                // 注意 _output_ 是缓冲的，因此也可以通过写入单个字节来简化
                for (element in subn) {
                    let b = UInt8(element)
                    if (b == UInt8(TelnetCommand.IAC)) { // 由于 IAC 超出了有符号字节范围，因此需要进行强制转换
                        _output_.getOrThrow().write(b) // 任何 IAC 字节数加倍
                    }
                    _output_.getOrThrow().write(b)
                }
                _output_.getOrThrow().write(COMMAND_SE)

                _output_.getOrThrow().flush()
            }
        }
    }

    /**
     * 停止监视此 Telnet。
     */
    func _stopSpyStream(): Unit{
        spyStream = None
    }

    /**
     * 注册一个新的 TelnetOptionHandler 以供该 telnet 使用。
     *
     * @param opthand - 要注册的选项处理程序。
     * @throws InvalidTelnetOptionException - 选项代码无效。
     * @throws IOException                  
     **/
    public open func addOptionHandler(opthand: TelnetOptionHandler): Unit {
        let optcode = opthand.getOptionCode()
        if (!TelnetOption.isValidOption(optcode)) {
            throw InvalidTelnetOptionException("Invalid Option Code", optcode)
        }
        if (optionHandlers[optcode].isSome()) {
            throw InvalidTelnetOptionException("Already registered option", optcode)
        }
        optionHandlers[optcode] = opthand;
        if (isConnected()) {
            if (opthand.getInitLocal()) {
                requestWill(optcode)
            }

            if (opthand.getInitRemote()) {
                requestDo(optcode)
            }
        }
    }

    /**
     * 取消注册 TelnetOptionHandler。
     *
     * @param optcode - 要注册的选项处理程序。
     * @throws InvalidTelnetOptionException - 选项代码无效。
     * @throws IOException                  
     **/
    public open func deleteOptionHandler(optcode: Int64): Unit {
        if (!TelnetOption.isValidOption(optcode)) {
            throw InvalidTelnetOptionException("Invalid Option Code", optcode)
        }
        if (optionHandlers[optcode].isNone()) {
            throw InvalidTelnetOptionException("Unregistered option", optcode)
        }
        let opthand = optionHandlers[optcode].getOrThrow()
        optionHandlers[optcode] = None

        if (opthand.getWill()) {
            requestWont(optcode)
        }

        if (opthand.getDo()) {
            requestDont(optcode)
        }
    }

    /**
     * 处理 AYT 的响应
     */
    func processAYTResponse(): Unit {
        synchronized(lock){
            if (!aytFlag) {
                synchronized(aytMonitor) {
                    aytFlag = true
                    aytMonitor.notifyAll()
                }
            }
        }
    }

    /**
     * 处理一个命令。
     *
     * @param command - 要设置的选项代码。
     **/
    func processCommand(command: Int64): Unit {
        if (debugoptions) {
            Console.stdErr.writeln("RECEIVED COMMAND: " + command.toString())
        }

        if (notifhand.isSome()) {
            notifhand.getOrThrow().receivedNegotiation(TelnetNotificationHandler.RECEIVED_COMMAND, command)
        }
    }

    /**
     * 处理 DO 请求。
     *
     * @param option - 要设置的选项代码。
     * @throws IOException 
     **/
    func processDo(option: Int64): Unit {
        if (debugoptions) {
            Console.stdErr.writeln("RECEIVED DO: " + TelnetOption.getOption(option))
        }

        if (notifhand.isSome()) {
            notifhand.getOrThrow().receivedNegotiation(TelnetNotificationHandler.RECEIVED_DO, option)
        }

        var acceptNewState = false

        if (optionHandlers[option].isSome()) {
            acceptNewState = optionHandlers[option].getOrThrow().getAcceptLocal()
        } else if (option == TERMINAL_TYPE && !terminalType.isEmpty()) {
            acceptNewState = true;
        }

        if (willResponse[option] > 0) {
            willResponse[option] = willResponse[option] - 1
            if (willResponse[option] > 0 && stateIsWill(option)) {
                willResponse[option] = willResponse[option] - 1
            }
        }

        if (willResponse[option] == 0) {
            if (requestedWont(option)) {

                if (acceptNewState) {
                    setWantWill(option)
                    sendWill(option)
                } else {
                    willResponse[option] = willResponse[option] + 1
                    sendWont(option)
                }
            } else {

            }
        }

        setWill(option);
    }

    /**
     * 处理 DONT 请求。
     *
     * @param option - 要设置的选项代码。
     * @throws IOException 
     **/
    func processDont(option: Int64): Unit {
        if (debugoptions) {
            Console.stdErr.writeln("RECEIVED DONT: " + TelnetOption.getOption(option))
        }
        if (notifhand.isSome()) {
            notifhand.getOrThrow().receivedNegotiation(TelnetNotificationHandler.RECEIVED_DONT, option)
        }
        if (willResponse[option] > 0) {
            willResponse[option] = willResponse[option] - 1
            if (willResponse[option] > 0 && stateIsWont(option)) {
                willResponse[option] = willResponse[option] - 1
            }
        }

        if (willResponse[option] == 0 && requestedWill(option)) {

            if (stateIsWill(option) || requestedWill(option)) {
                sendWont(option);
            }
            setWantWont(option);
        }

        setWont(option);
    }

    /**
     * 处理子选项协商。
     *
     * @param suboption       - 收到子协商数据
     * @param suboptionLength - 接收数据的长度
     * @throws IOException 
     **/
    func processSuboption(suboption: Array<Int64>, suboptionLength: Int64): Unit {
        if (debug) {
            Console.stdErr.writeln("PROCESS SUBOPTION.")
        }

        if (suboptionLength > 0) {
            if (optionHandlers[suboption[0]].isSome()) {
                let responseSuboption = optionHandlers[suboption[0]].getOrThrow().answerSubnegotiation(suboption, suboptionLength)
                _sendSubnegotiation(responseSuboption.getOrThrow())
            } else if (suboptionLength > 1) {
                if (debug) {
                    for (ii in 0..suboptionLength) {
                        Console.stdErr.writeln("SUB[" + ii.toString() + "]: " + suboption[ii].toString())
                    }
                }
                if (suboption[0] == TERMINAL_TYPE && suboption[1] == TERMINAL_TYPE_SEND) {
                    sendTerminalType()
                }
            }
        }
    }

    /**
     * 处理 WILL 请求。
     *
     * @param option - 要设置的选项代码。
     * @throws IOException 
     **/
    func processWill(option: Int64): Unit {
        if (debugoptions) {
            Console.stdErr.writeln("RECEIVED WILL: " + TelnetOption.getOption(option))
        }

        if (notifhand.isSome()) {
            notifhand.getOrThrow().receivedNegotiation(TelnetNotificationHandler.RECEIVED_WILL, option)
        }

        var acceptNewState = false

        if (optionHandlers[option].isSome()) {
            acceptNewState = optionHandlers[option].getOrThrow().getAcceptRemote()
        }

        if (doResponse[option] > 0) {
            doResponse[option] = doResponse[option] - 1
            if (doResponse[option] > 0 && stateIsDo(option)) {
                doResponse[option] = doResponse[option] - 1
            }
        }

        if (doResponse[option] == 0 && requestedDont(option)) {

            if (acceptNewState) {
                setWantDo(option);
                sendDo(option);
            } else {
                doResponse[option] = doResponse[option] + 1
                sendDont(option);
            }
        }

        setDo(option);
    }

    /**
     * 处理 WONT 请求。
     *
     * @param option - 要设置的选项代码。
     * @throws IOException 
     **/
    func processWont(option: Int64): Unit {
        if (debugoptions) {
            Console.stdErr.writeln("RECEIVED WONT: " + TelnetOption.getOption(option))
        }

        if (notifhand.isSome()) {
            notifhand.getOrThrow().receivedNegotiation(TelnetNotificationHandler.RECEIVED_WONT, option)
        }

        if (doResponse[option] > 0) {
            doResponse[option] = doResponse[option] - 1
            if (doResponse[option] > 0 && stateIsDont(option)) {
                doResponse[option] = doResponse[option] - 1
            }
        }

        if (doResponse[option] == 0 && requestedDo(option)) {

            if (stateIsDo(option) || requestedDo(option)) {
                sendDont(option);
            }
            setWantDont(option);
        }

        setDont(option);
    }

    /**
     * 注册一个通知处理程序，将收到的 telnet 选项协商命令的通知发送到该通知处理程序。
     *
     * @param notifhand - 需要注册的 TelnetNotificationHandler
     */
    public open func registerNotifHandler(notifhand: TelnetNotificationHandler): Unit {
        this.notifhand = notifhand
    }

    /**
     * 请求 DO。
     *
     * @param option - 选项代码。
     * @throws IOException 
     **/
    func requestDo(option: Int64): Unit {
        synchronized(lock){
            if (doResponse[option] == 0 && stateIsDo(option) || requestedDo(option)) {
                return;
            }
            setWantDo(option)
            doResponse[option] = doResponse[option] + 1
            sendDo(option)
        }
    }

    /**
     * 请求 DONT。
     *
     * @param option - 选项代码。
     * @throws IOException 
     **/
    func requestDont(option: Int64): Unit {
        synchronized(lock){
            if (doResponse[option] == 0 && stateIsDont(option) || requestedDont(option)) {
                return
            }
            setWantDont(option)
            doResponse[option] = doResponse[option] + 1
            sendDont(option)
        }
    }

    /**
     * 查找选项的状态。
     *
     * @return 如果已请求 DO，则返回 true。
     *
     * @param option - 要查找的选项代码。
     */
    func requestedDo(option: Int64): Bool {
        return (options[option] & REQUESTED_DO_MASK) != 0;
    }

    /**
     * 查找选项的状态。
     *
     * @return 如果已请求 DONT，则返回 true
     *
     * @param option - 要查找的选项代码。
     */
    func requestedDont(option: Int64): Bool {
        return !requestedDo(option);
    }

    /**
     * 查找选项的状态。
     *
     * @return 如果已请求 WILL，则返回 true
     *
     * @param option - 要查找的选项代码。
     */
    func requestedWill(option: Int64): Bool {
        return (options[option] & REQUESTED_WILL_MASK) != 0;
    }

    /**
     * 查找选项的状态。
     *
     * @return 如果已请求 WONT，则返回 true
     *
     * @param option - 要查找的选项代码。
     */
    func requestedWont(option: Int64): Bool {
        return !requestedWill(option);
    }

    /**
     * 请求 WILL。
     *
     * @param option - 选项代码
     * @throws IOException 
     **/
    func requestWill(option: Int64): Unit {
        synchronized(lock){       
            if (willResponse[option] == 0 && stateIsWill(option) || requestedWill(option)) {
                return;
            }
            setWantWill(option);
            doResponse[option] = doResponse[option] + 1
            sendWill(option);
        }
    }

    /**
     * 请求 WONT。
     *
     * @param option - 选项代码。
     * @throws IOException 
     **/
    func requestWont(option: Int64): Unit {
        synchronized(lock){
            if (willResponse[option] == 0 && stateIsWont(option) || requestedWont(option)) {
                return;
            }
            setWantWont(option)
            doResponse[option] = doResponse[option] + 1
            sendWont(option)
        }
    }

    /**
     * 发送一个字节
     *
     * @param b - 要发送的字节
     * @throws IOException
     **/
    func sendByte(b: UInt8): Unit {
        synchronized(lock){
            _output_.getOrThrow().write(b)
            spyWrite(b)
        }
    }

    /**
     * 发送 DO。
     *
     * @param option - 选项代码。
     * @throws IOException 
     **/
    func sendDo(option: Int64): Unit {
        synchronized(lock){
            if (debug || debugoptions) {
                Console.stdErr.writeln("DO: " + TelnetOption.getOption(option))
            }
            _output_.getOrThrow().write(COMMAND_DO)
            _output_.getOrThrow().write(UInt8(option))

            _output_.getOrThrow().flush()
        }
    }

    /**
     * 发送 DONT。
     *
     * @param option - 选项代码
     * @throws IOException
     **/
    func sendDont(option: Int64): Unit {
        synchronized(lock){
            if (debug || debugoptions) {
                Console.stdErr.writeln("DONT: " + TelnetOption.getOption(option))
            }
            _output_.getOrThrow().write(COMMAND_DONT);
            _output_.getOrThrow().write(UInt8(option));

            _output_.getOrThrow().flush();
        }
    }

    /**
     * 发送终端类型信息。
     *
     * @throws IOException 
     */
    func sendTerminalType(): Unit {
        synchronized(lock){
            if (debug) {
                Console.stdErr.writeln("SEND TERMINAL-TYPE: " + terminalType)
            }
            if (!terminalType.isEmpty()) {
                _output_.getOrThrow().write(COMMAND_SB)
                _output_.getOrThrow().write(COMMAND_IS)
                _output_.getOrThrow().write(terminalType.toArray())
                _output_.getOrThrow().write(COMMAND_SE)
                _output_.getOrThrow().flush()
            }
        }
    }

    /**
     * 发送 WILL
     *
     * @param option - 选项代码
     * @throws IOException 
     **/
    func sendWill(option: Int64): Unit {
        synchronized(lock){
            if (debug || debugoptions) {
                Console.stdErr.writeln("WILL: " + TelnetOption.getOption(option))
            }
            _output_.getOrThrow().write(COMMAND_WILL)
            _output_.getOrThrow().write(UInt8(option))

            _output_.getOrThrow().flush()
        }
    }

    /**
     * 发送 WONT。
     *
     * @param option - 选项代码
     * @throws IOException 
     **/
    func sendWont(option: Int64): Unit {
        synchronized(lock){
            if (debug || debugoptions) {
                Console.stdErr.writeln("WONT: " + TelnetOption.getOption(option))
            }
            _output_.getOrThrow().write(COMMAND_WONT)
            _output_.getOrThrow().write(UInt8(option))

            _output_.getOrThrow().flush()
        }
    }

    /**
     * 设置选项的状态。
     *
     * @param option - 要设置的选项代码。
     * @throws IOException
     */
    func setDo(option: Int64): Unit {
        options[option] |= DO_MASK

        if (requestedDo(option) && optionHandlers[option].isSome()) {
            optionHandlers[option].getOrThrow().setDo(true)

            let subneg = optionHandlers[option].getOrThrow().startSubnegotiationRemote()

            if (subneg.isSome()) {
                _sendSubnegotiation(subneg.getOrThrow())
            }
        }
    }

    /**
     * 设置选项的状态。
     *
     * @param option - 要设置的选项代码。
     */
    func setDont(option: Int64): Unit {
        options[option] &= !DO_MASK

        if (optionHandlers[option].isSome()) {
            optionHandlers[option].getOrThrow().setDo(false)
        }
    }

    /**
     * 设置选项的状态。
     *
     * @param option - 要设置的选项代码。
     */
    func setWantDo(option: Int64): Unit {
        options[option] |= REQUESTED_DO_MASK
    }

    /**
     * 设置选项的状态。
     *
     * @param option - 要设置的选项代码。
     */
    func setWantDont(option: Int64): Unit {
        options[option] &= !REQUESTED_DO_MASK
    }

    /**
     * 设置选项的状态。
     *
     * @param option - 要设置的选项代码。
     */
    func setWantWill(option: Int64): Unit {
        options[option] |= REQUESTED_WILL_MASK
    }

    /**
     * 设置选项的状态。
     *
     * @param option - 要设置的选项代码。
     */
    func setWantWont(option: Int64): Unit {
        options[option] &= !REQUESTED_WILL_MASK
    }

    /**
     * 设置选项的状态。
     *
     * @param option - 要设置的选项代码。
     * @throws IOException
     */
    func setWill(option: Int64): Unit {
        options[option] |= WILL_MASK

        if (requestedWill(option) && optionHandlers[option].isSome()) {
            optionHandlers[option].getOrThrow().setWill(true)

            let subneg = optionHandlers[option].getOrThrow().startSubnegotiationLocal()

            if (subneg.isSome()) {
                _sendSubnegotiation(subneg.getOrThrow())
            }
        }
    }

    /**
     * 设置选项的状态。
     *
     * @param option - 要设置的选项代码。
     */
    func setWont(option: Int64): Unit {
        options[option] &= !WILL_MASK

        if (optionHandlers[option].isSome()) {
            optionHandlers[option].getOrThrow().setWill(false)
        }
    }

    /**
     * 在监听流上发送一个被读取字符。
     *
     * @param ch - 从会话中读取的字符
     */
    func spyRead(ch: UInt8): Unit {
        var spy = spyStream
        if (spy.isSome()) {
            try {
                if (ch != b'\r') 
                {
                    if (ch == b'\n') {
                        spy.getOrThrow().write(b'\r') 
                    }
                    spy.getOrThrow().write(ch) 
                    spy.getOrThrow().flush()
                }
            } catch (e: IOException) {
                spyStream = None
            }
        }
    }

    /**
     * 在监听流上发送一个被写入字符。
     *
     * @param ch - 写入会话的字符
     */
   func spyWrite(ch: UInt8): Unit {
        if (!(stateIsDo(TelnetOption.ECHO) && requestedDo(TelnetOption.ECHO))) {
            var spy = spyStream
            if (spy.isSome()) {
                try {
                    spy.getOrThrow().write(ch)
                    spy.getOrThrow().flush()
                } catch (e: IOException) {
                    spyStream = None
                }
            }
        }
    }

    /**
     * 查找选项的状态。
     *
     * @return 如果 DO 已被确认，则返回 true。
     *
     * @param option - 要查找的选项代码。
     */
    func stateIsDo(option: Int64): Bool {
        return (options[option] & DO_MASK) != 0
    }

    /**
     * 查找选项的状态。
     *
     * @return 如果 DONT 已被确认，则返回 true
     *
     * @param option - 要查找的选项代码。
     */
    func stateIsDont(option: Int64): Bool {
        return !stateIsDo(option)
    }

    /**
     * Looks for the state of the option.
     *
     * @return returns true if a {@code WILL} has been acknowledged
     *
     * @param option - 要查找的选项代码。
     */
    func stateIsWill(option: Int64): Bool {
        return (options[option] & WILL_MASK) != 0
    }

    /**
     * 查找选项的状态。
     *
     * @return 如果已确认 WONT，则返回 true
     *
     * @param option - 要查找的选项代码。
     */
    func stateIsWont(option: Int64): Bool {
        return !stateIsWill(option)
    }

    /**
     * 取消注册当前通知处理程序。
     */
    public open func unregisterNotifHandler(): Unit {
        this.notifhand = None
    }
}
