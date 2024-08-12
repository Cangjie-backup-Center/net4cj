package hnu.commons.net

from std import collection.ArrayList

/**
 * ProtocolCommandSupport类，用于管理ProtocolCommandListeners的注册和ProtocolCommandEvents的触发。
 */
public class ProtocolCommandSupport {
    /**
     * listener列表
     */
    private let listeners = ArrayList<ProtocolCommandListener>()

    /**
     * 已注册的listener数量
     */
    public prop listenerCount: Int64 {
        get() {
            return this.listeners.size
        }
    }

    /**
     * 添加ProtocolCommandListener
     *
     * @param listener 要添加的listener
     */
    public func addProtocolCommandListener(listener: ProtocolCommandListener) {
        this.listeners.append(listener)
    }

    /**
     * 移除ProtocolCommandListener
     *
     * @param listener 要移除的listener
     */
    public func removeProtocolCommandListener(listener: ProtocolCommandListener) {
        this.listeners.removeIf {
            l => refEq(l, listener)
        }
    }

    /**
     * 发送命令时，向监听器发送命令的详细信息。
     *
     * @param command 命令名称
     * @param message 完整的消息，包含命令名称
     */
    public func fireCommandSent(command: String, message: String) {
        let event = ProtocolCommandEvent(command, message)

        for (listener in this.listeners) {
            listener.protocolCommandSent(event)
        }
    }

    /**
     * 收到回复时，向监听器发送回复的详细信息。
     *
     * @param replyCode 从回复中提取的代码
     * @param reply     完整的回复文本
     */
    public func fireReplyReceived(replyCode: Int64, reply: String) {
        let event = ProtocolCommandEvent(replyCode, reply)

        for (listener in this.listeners) {
            listener.protocolReplyReceived(event)
        }
    }
}

/**
 * 包含发送的命令或者收到的回复的详细信息的事件类
 */
public class ProtocolCommandEvent {
    private let _replyCode: Int64
    private let _isCommand: Bool
    private let _message: ?String
    private let _command: ?String

    /**
     * 构造一个回复事件信息实例
     *
     * @param replyCode 从回复中提取的代码
     * @param reply 完整的回复文本
     */
    public init(replyCode: Int64, reply: ?String) {
        this._replyCode = replyCode
        this._message = reply
        this._isCommand = false
        this._command = None
    }

    /**
     * 构造一个命令发送事件信息实例
     *
     * @param command 命令名称
     * @param message 完整的消息，包含命令名称
     */
    public init(command: ?String, message: ?String) {
        this._replyCode = 0
        this._message = message
        this._isCommand = true
        this._command = command
    }

    /**
     * 获取收到的或发送的完整消息
     */
    public prop message: String {
        get() {
            _message ?? ""
        }
    }

    /**
     * 获取命令名称
     */
    public prop command: String {
        get() {
            _command ?? ""
        }
    }

    /**
     * 是否为发送的命令
     */
    public prop isCommand: Bool {
        get() {
            _isCommand
        }
    }

    /**
     * 是否为收到的回复
     */
    public prop isReply: Bool {
        get() {
            !_isCommand
        }
    }

    /**
     * 获取回复代码
     */
    public prop replyCode: Int64 {
        get() {
            _replyCode
        }
    }
}

/**
 * ProtocolCommandListener监听器类
 */
public abstract class ProtocolCommandListener {
    /**
     * 向服务器发送协议命令时调用此方法
     *
     * @param event 触发的ProtocolCommandEvent
     */
    public func protocolCommandSent(event: ProtocolCommandEvent): Unit

    /**
     * 收到服务器回复时调用此方法
     *
     * @param event 触发的ProtocolCommandEvent
     */
    public func protocolReplyReceived(event: ProtocolCommandEvent): Unit
}
