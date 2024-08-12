package hnu.commons.net.pop3

import hnu.commons.net.MalformedServerReplyException
import hnu.commons.net.SocketClient
import hnu.commons.net.io.CRLFLineReader
// import hnu.commons.net.util.NetConstants
import hnu.commons.net.ProtocolCommandListener
from std import collection.ArrayList
from std import io.*
from std import socket.StreamingSocket

/**
 * POP3类本身并不打算使用，提供它只是为了方便您在需要时实现自己的POP3客户端。如果您不需要执行自己的实现，那么应该使用 pop3.POP3Client。
 */

public open class POP3 <: SocketClient {
    /** 默认POP3端口：根据RFC 1288设置为110。 */
    public static let DEFAULT_PORT: UInt16 = 110
    /**
     * 表示客户端尚未连接到POP3服务器的状态。
     */
    public static let DISCONNECTED_STATE: Int64 = -1
    /** 表示POP3授权状态。 */
    public static let AUTHORIZATION_STATE: Int64 = 0
    /** 表示POP3事务状态。 */
    public static let TRANSACTION_STATE: Int64 = 1
    /** 表示POP3更新状态。*/
    public static let UPDATE_STATE: Int64 = 2

    // 表示对命令的中间响应的应答。
    static let OK: String = "+OK"
    static let OK_INT: String = "+ "
    static let ERROR: String = "-ERR"

    // 使用仓颉默认的字符集 UTF8
    static let DEFAULT_ENCODING: StringEncoding = UTF8

    private var popState: Int64

    var writer: ?StringWriter<StreamingSocket>
    var reader: ?StringReader<StreamingSocket>

    var replyCode: ?Int64
    var lastReplyLine: ?String
    var replyLines: ArrayList<String>

    /**
     * 默认的POP3Client构造函数。将状态初始化为DISCONNECTED_state。
     */
    public init() {
        _defaultPort_ = DEFAULT_PORT
        popState = DISCONNECTED_STATE
        reader = None
        writer = None
        replyLines = ArrayList<String>()
        replyCode = None
        lastReplyLine = None
    }

    /**
     * 执行连接初始化并将状态设置为 AUTHORIZATION_state 。
     */
    protected open override func _connectAction_(): Unit {
        super._connectAction_()
        reader = StringReader(_socket_.getOrThrow())
        writer = StringWriter(_socket_.getOrThrow(), encoding: DEFAULT_ENCODING)
        getReply()
        setState(AUTHORIZATION_STATE)
    }

    /**
     * 断开客户端与服务器的连接，并将状态设置为 DISCONNECTED_state。
     * 最后发出的命令中的回复文本信息无效，以允许对用于存储该信息的内存进行垃圾回收。
     */
    public override func disconnect():Unit {
        super.disconnect()
        reader = None
        writer = None
        lastReplyLine = None
        replyLines.clear()
        setState(DISCONNECTED_STATE)
    }

    /**
     * 检索多行服务器答复的附加行。
     */
    public func getAdditionalReply(): Unit {
        var line: ?String

        line = reader.getOrThrow().readUntilCRLF()
        while (line != None) {
            replyLines.append(line.getOrThrow())
            if (line.getOrThrow() == ".") {
                break
            }
            line = reader.getOrThrow().readUntilCRLF()
        }
    }

    /**
     * 为超级类提供命令支持
     */
    private func getReply(): Unit {
        let line: ?String

        replyLines.clear()
        line = reader.getOrThrow().readUntilCRLF()

        if (line == None) {
            throw Exception("Connection closed without indication.")
        }

        if (line.getOrThrow().startsWith(OK)) {
            replyCode = POP3Reply.OK
        } else if (line.getOrThrow().startsWith(ERROR)) {
            replyCode = POP3Reply.ERROR
        } else if (line.getOrThrow().startsWith(OK_INT)) {
            replyCode = POP3Reply.OK_INT
        } else {
            throw MalformedServerReplyException("Received invalid POP3 protocol response from server." + line.getOrThrow())
        }

        replyLines.append(line.getOrThrow())
        lastReplyLine = line

        fireReplyReceived(replyCode.getOrThrow(), getReplyString())
    }

    /**
     * 返回对上次发送到服务器的命令的答复。该值是包含所有回复行（包括换行符）的单个字符串。
     * 如果答案是一行，但其格式指示它应该是多行回复，则必须调用getAdditionalReply来获取剩余的应答，然后再次调用getReplyString。
     * 如果使用sendCommand方法实现自己的客户端，则只需担心这一点
     * @return 最后一个服务器响应
     */
    public func getReplyString(): String {
        let buffer = StringBuilder(256)

        for (entry in replyLines) {
            buffer.append(entry)
            buffer.append(SocketClient.NETASCII_EOL)
        }

        return buffer.toString()
    }

    /**
     * 返回作为对发送到服务器的最后一个命令的答复而接收的行数组。这些行的行尾被截断。
     * 如果回复是单行，但其格式指示它应该是多行回复，则必须调用 getAdditionalReply 来获取回复的其余部分，然后再次调用 getReplyStrings 。
     * 如果使用 sendCommand 方法实现自己的客户端，那么您只需要担心这一点。
     * @return 最后一个服务器响应
     */
    public func getReplyStrings(): Array<String> {
        return replyLines.toArray()
    }

    /**
     * 返回当前POP3客户端状态。
     * @return 当前POP3客户端状态
     */
    public func getState(): Int64 {
        return popState
    }

    /**
     * 将不带参数的命令发送到服务器并返回回复代码。
     *
     * @param command 要发送的POP3命令（POP3命令常量之一）。
     * @return 服务器回复代码（POP3Reply.OK、POP3ReplY.ERROR 或 POP3Reply.OK_INT）。
     * @throws IOException
     */
    public func sendCommand(command: Int64): Int64 {
        return sendCommand(POP3Command.commands[command], None)
    }

    /**
     * 向服务器发送命令和参数，并返回回复代码。
     *
     * @param command 要发送的POP3命令。
     * @param args   命令参数
     * @return 服务器回复代码（POP3Reply.OK、POP3ReplY.ERROR 或 POP3Reply.OK_INT）。
     * @throws IOException 
     */
    public func sendCommand(command: Int64, args: ?String): Int64 {
        return sendCommand(POP3Command.commands[command], args.getOrThrow())
    }

    /**
     * 将不带参数的命令发送到服务器并返回回复代码。
     *
     * @param command 要发送的POP3命令。
     * @return 服务器回复代码（POP3Reply.OK、POP3ReplY.ERROR 或 POP3Reply.OK_INT）。
     * @throws IOException 
     */
    public func sendCommand(command: String): Int64 {
        return sendCommand(command, None)
    }

    /**
     * 向服务器发送命令和参数，并返回回复代码。
     *
     * @param command 要发送的POP3命令。
     * @param args    命令参数
     * @return 服务器回复代码（POP3Reply.OK、POP3ReplY.ERROR 或 POP3Reply.OK_INT）。
     * @throws IOException 
     */
    public func sendCommand(command: String, args: ?String): Int64 {
        if (writer.isNone()) {
            throw IllegalStateException("Socket is not connected")
        }
        let _commandBuffer = StringBuilder()
        _commandBuffer.append(command)

        if (args.isSome()) {
            _commandBuffer.append(' ')
            _commandBuffer.append(args.getOrThrow())
        }
        _commandBuffer.append(SocketClient.NETASCII_EOL)

        let message: String = _commandBuffer.toString()
        writer.getOrThrow().write(message)
        writer.getOrThrow().flush()

        fireCommandSent(command, message)

        getReply()
        return replyCode.getOrThrow()
    }

    /**
     * 设置内部POP3状态。
     *
     * @param state 新的状态: _STATE常量之一。
     */
    public func setState(state: Int64):Unit {
        popState = state
    }
}
