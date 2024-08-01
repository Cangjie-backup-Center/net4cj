package hnu.commons.net.telnet

from std import io.*
import hnu.commons.net.util.EventListener

/**
 * 该类可以通过首先使用SocketClient方法连接到服务器来使用。
 * 然后获得用于通过Telnet连接发送和接收数据的InputStream和OutputStream。当你使用完流后，你必须调用disconnect关闭。
 */
public class TelnetClient <: Telnet {
    private static let DEFAULT_MAX_SUBNEGOTIATION_LENGTH = 512;

    var maxSubnegotiationLength: Int64
    private var input: ?InputStream
    private var output: ?OutputStream
    protected var readerThread = true
    private var inputListener: ?TelnetInputListener = None

    /**
     * 默认TelnetClient构造函数，设置终端类型 VT100 。
     */
    public init() {
        this("VT100", DEFAULT_MAX_SUBNEGOTIATION_LENGTH)
    }

    /**
     * 构造一个具有指定最大子协商长度和默认终端类型的实例
     *
     * @param maxSubnegotiationLength 子协商缓冲区的大小
     */
    public init(maxSubnegotiationLength: Int64) {
        this("VT100", maxSubnegotiationLength)
    }

    /**
     * 使用指定的终端类型构造实例。
     *
     * @param termtype 要使用的终端类型
     */
    public init(termtype: String) {
        this(termtype, DEFAULT_MAX_SUBNEGOTIATION_LENGTH);
    }

    /**
     * 使用指定的终端类型和最大子协商长度构造实例
     *
     * @param termtype                要使用的终端类型
     * @param maxSubnegotiationLength 子协商缓冲区的大小
     */
    public init(termtype: String, maxSubnegotiationLength: Int64) {
        super(termtype);
        this.input = None
        this.output = None
        this.maxSubnegotiationLength = maxSubnegotiationLength
    }

    /**
     * 处理特殊连接要求。
     *
     * @throws IOException 如果在连接设置过程中发生错误
     */
    protected override func _connectAction_(): Unit {
        super._connectAction_()
        let tmp = TelnetInputStream(_input_.getOrThrow(), this, readerThread)
        if (readerThread) {
            tmp.start()
        }
        // __输入不能引用TelnetInputStream。
        //当某些类使用TelnetInputStream时，会遇到阻塞问题，因此用安全的BufferedInputStream来包装它。
        input = BufferedInputStream(tmp)
        output = TelnetOutputStream(this)
    }

    /**
     * 为此telnet客户端注册一个新的TelnetOptionHandler以供使用。
     *
     * @param opthand - 要注册的选项处理程序。
     *
     * @throws InvalidTelnetOptionException 
     * @throws IOException                 
     */
    public override func addOptionHandler(opthand: TelnetOptionHandler): Unit {
        super.addOptionHandler(opthand)
    }

    func closeOutputStream(): Unit {
        if (_output_.isNone()) {
            return;
        }
        try {
            (_output_.getOrThrow() as Resource)?.close()
        } finally {
            _output_ = None
        }
    }

    /**
     * 注销TelnetOptionHandler。
     *
     * @param optcode - 要注销的选项代码
     *
     * @throws InvalidTelnetOptionException 
     * @throws IOException                  
     */
    public override func deleteOptionHandler(optcode: Int64): Unit {
        super.deleteOptionHandler(optcode)
    }

    /**
     * 断开telnet会话，关闭输入和输出流以及套接字。调用disconnect以正确关闭连接。
     */
    public override func disconnect() {
        try {
            if (input.isSome()) {
                (input.getOrThrow() as Resource)?.close()
            }
            if (output.isSome()) {
                (output.getOrThrow() as Resource)?.close()
            }
        } finally { 
            output = None
            input = None
            super.disconnect()
        }
    }

    func flushOutputStream() {
        if (_output_.isNone()) {
            throw IOException("Stream closed")
        }
        _output_.getOrThrow().flush()
    }

    /**
     * 返回telnet连接输入流。
     *
     * @return telnet连接输入流。
     */
    public func getInputStream(): ?InputStream {
        return input
    }

    /**
     * 返回本地端选项的状态
     *
     * @param option - 选项待检查
     *
     * @return 当地选项的状态
     */
    public func getLocalOptionState(option: Int64): Bool {
        /* BUG (选项在尚未确认时处于活动状态) */
        return stateIsWill(option) && requestedWill(option)
    }

    /**
     * 返回telnet连接输出流
     *
     * @return telnet连接输出流
     */
    public func getOutputStream(): ?OutputStream {
        return output
    }

    /**
     * 获取读取器线程的状态。
     *
     * @return 如果启用了读取器线程，则为true，否则为false
     */
    public func getReaderThread(): Bool {
        return readerThread
    }

    /**
     * 返回远程端选项的状态
     *
     * @param option - 选项待检查。
     *
     * @return 远程侧选项的状态。
     */
    public func getRemoteOptionState(option: Int64): Bool {
        return stateIsDo(option) && requestedDo(option)
    }

    // 通知输入监听器
    func notifyInputListener() {
        var listener: ?TelnetInputListener
        synchronized (lock) {
            listener = this.inputListener
        }
        if (listener.isSome()) {
            listener.getOrThrow().telnetInputAvailable()
        }
    }

    /**
     * 注册一个监听器，以便在输入流上有新的传入数据可供读取时收到通知。一次只支持一个侦听器。
     *
     * 更确切地说，每当可用于立即读取的字节数从零转换为非零。请注意，可能需要多次读取才能清空缓冲区并重置
     * 仅当为连接启用了setReaderThread读取器线程时，才支持通知。
     *
     * @param listener 注册监听器；替换之前的任何内容
     */
    public func registerInputListener(listener: TelnetInputListener) {
        synchronized(lock){
            this.inputListener = listener
        }
    }

    /**
     * 注册一个通知处理程序，将向其发送接收到的telnet选项协商命令的通知。
     *
     * @param notifhand - 要注册的TelnetNotificationHandler
     */
    public override func registerNotifHandler(notifhand: TelnetNotificationHandler) {
        super.registerNotifHandler(notifhand)
    }

    /* 添加代码部分以支持spystreams */
    /**
     * 注册一个OutputStream，用于监视TelnetClient会话中发生的事情。
     *
     * @param spystream - OutputStream，会话活动将在其上得到响应。
     */
    public func registerSpyStream(spystream: OutputStream) {
        super._registerSpyStream(spystream)
    }

    /**
     * 发送 Are You There（AYT）}序列并等待结果。
     *
     * @param timeout - 是时候等待回应了。
     *
     * @return 如果AYT收到响应，则为true，否则为false。
     *
     * @throws InterruptedException     
     * @throws IllegalArgumentException 
     * @throws IOException            
     */
    public func sendAYT(timeout: Duration): Bool {
        return _sendAYT(timeout)
    }

    /**
     * 向远程对等端发送命令字节，并添加IAC前缀。
     *
     * 此方法不等待任何响应。远程端发送的消息可以通过注册适当的用户TelnetOptionHandler来处理。
     *
     * @param command 命令的代码
     * @throws IOException              如果在写入消息时发生I/O错误
     * @throws IllegalArgumentException 
     */
    public func sendCommand(command: UInt8) {
        _sendCommand(command)
    }

    /**
     * 向远程对等体发送特定于协议的子协商消息。TelnetClient将添加IAC SB&amp；IAC SE帧字节；message中的第一个字节应该是适当的telnet选项代码。
     *
     * 此方法不等待任何响应。远程端发送的子协商消息可以通过注册适当的用户来处理 TelnetOptionHandler。
     *
     * @param message 选项代码后跟子协商有效载荷
     * @throws IllegalArgumentException 如果code message的长度为零
     * @throws IOException              如果在写入消息时发生I/O错误
     */
    public func sendSubnegotiation(message: Array<Int64>) {
        if (message.size < 1) {
            throw IllegalArgumentException("zero length message")
        }
        _sendSubnegotiation(message)
    }

    /**
     * 设置读取器线程的状态。
     *
     * 启用后，将为新连接创建一个内部读取器线程，以便在传入数据到达时读取传入数据。
     * 这导致立即处理选项协商、通知等（至少在固定大小的内部缓冲区填满之前）。
     * 否则，不会创建任何线程，所有协商和选项处理都会被推迟，直到对读取输入流。
     * 必须启用读取器线程才能支持 TelnetInputListener。
     * 当调用此方法时，读取器线程状态将应用于所有后续连接；当前连接（如果有的话）不受影响。
     *
     * @param flag true表示启用读取器线程，false表示禁用
     */
    public func setReaderThread(flag: Bool) {
        readerThread = flag
    }

    /**
     * 停止监视此TelnetClient。
     *
     */
    public func stopSpyStream() {
        super._stopSpyStream()
    }

    /**
     * 注销当前的 TelnetInputListener（如果有）。
     *
     */
    public func unregisterInputListener() {
        synchronized(lock){
            this.inputListener = None
        }
    }

    /**
     * 注销当前通知处理程序。
     *
     */
    public override func unregisterNotifHandler() {
        super.unregisterNotifHandler()
    }
}
