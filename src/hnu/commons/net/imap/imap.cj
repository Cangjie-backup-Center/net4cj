package hnu.commons.net.imap

import hnu.commons.net.SocketClient
import hnu.commons.net.io.CRLFLineReader
from std import io.StringReader
from std import io.StringWriter
from std import socket.StreamingSocket
from std import socket.SocketException
from std import collection.ArrayList

/**
 * IMAP类提供了实现IMAP客户端所需的基本功能。
 */
public open class IMAP <: SocketClient {

    /** IMAP默认端口 (RFC 3501). */
    public static let DEFAULT_PORT = 143u16

    /**
     * 只返回true，不进行其他操作的 IMAP chunk listener\n
     *
     * 这是为了与合适的ProtocolCommandListener一起使用。如果IMAP响应包含多行数据，则将为每个多行块调用协议侦听器。
     * 调用监听器后，累积的回复数据将被清除。如果响应很长，这可以显著降低内存需求。侦听器也将更早地开始接收响应数据，因为它不必等待读取整个响应。\n
     *
     * ProtocolCommandListener必须准备好接受部分响应。对于只记录输入的监听器来说，这应该不是问题。
     *
     */
    public static let TRUE_CHUNK_LISTENER: (IMAP) -> Bool = {_ => true}

    /**
     * 必要时为输入字符串添加引号。如果字符串被双引号括起来，则原封不动地返回。\n
     * 如果是空字符串，则返回""。如果输入字符串包含空格，则将其括在双引号中，反斜杠和双引号字符会进行转义。
     *
     * @param input 要加引号的字符串
     * @return 添加了引号的字符串
     */
    static func quoteMailboxName(input: String) {
        if (input.isEmpty()) {
            return "\"\""; // return the string ""
        }
        // Length check is necessary to ensure a lone double-quote is quoted
        if (input.size > 1 && input.startsWith("\"") && input.endsWith("\"")) {
            return input; // Assume already quoted
        }
        if (input.contains(" ")) {
            // quoted strings must escape \ and "
            return "\"" + Regex("([\\\\\"])").matcher(input).replaceAll("\\\\$1") + "\""
        }
        return input
    }

    private var state: IMAPState = IMAPState.DISCONNECTED_STATE

    protected var __writer: ?StringWriter<StreamingSocket> = None
    protected var _reader: ?StringReader<StreamingSocket> = None

    private var replyCode: Int64 = 0
    private let replyLines = ArrayList<String>()

    private var chunkListener: Option<(IMAP) -> Bool> = None

    private let initialID = [b'A', b'A', b'A', b'A']

    /**
     * 默认构造器，初始化默认端口，初始化状态为DISCONNECTED_STATE
     */
    public IMAP() {
        _defaultPort_ = DEFAULT_PORT
    }

    /**
     * 执行连接初始化并将状态设置为NOT_AUTH_STATE。
     */
    protected open override func _connectAction_() {
        super._connectAction_()
        _reader = StringReader(_socket_.getOrThrow())
        __writer = StringWriter(_socket_.getOrThrow())

        let tmo = readTimeout
        if (tmo.isNone()) { // none set currently
            readTimeout = connectTimeout // use connect timeout to ensure we don't block forever
        }
        getReply(false); // untagged response
        if (tmo.isNone()) {
            readTimeout = tmo // restore the original value
        }
        setState(IMAPState.NOT_AUTH_STATE);
    }

    /**
     * 断开客户端与服务器的连接，并将状态设置为DISCONNECTED_STATE。上次发出的命令中的回复文本信息将被清空。
     *
     */
    public override func disconnect() {
        super.disconnect()
        _reader = None
        __writer = None
        replyLines.clear()
        setState(IMAPState.DISCONNECTED_STATE)
    }

    /**
     * 向服务器发送命令并返回是否成功。
     *
     * @param command 要发送的IMAP命令
     * @return 如果命令成功返回true
     */
    public func doCommand(command: String) {
        return IMAPReply.isSuccess(sendCommand(command))
    }

    /**
     * 向服务器发送命令和参数，并返回是否成功。
     *
     * @param command 要发送的IMAP命令
     * @param args    命令参数
     * @return 如果命令成功返回true
     */
    public func doCommand(command: String, args: String) {
        return IMAPReply.isSuccess(sendCommand(command, args))
    }

    /**
     * 重写fireReplyReceived以避免在没有listener可以调用的时候创建响应字符串
     *
     * @param replyCode 传递给监听器的响应码
     */
    protected override func fireReplyReceived(replyCode: Int64, _: String) {
        if (getCommandSupport().isSome() && getCommandSupport().getOrThrow().listenerCount > 0) {
            getCommandSupport().getOrThrow().fireReplyReceived(replyCode, getReplyString())
        }
    }

    /**
     * 为命令生成新的命令ID（tag）。
     *
     * @return 新的命令ID（tag）。
     */
    protected func generateCommandID() {
        let res = String.fromUtf8(initialID)
        // "increase" the ID for the next call
        var carry = true; // want to increment initially
        var i = initialID.size - 1
        while (carry && i >= 0) {
            if (initialID[i] == b'Z') {
                initialID[i] = b'A'
            } else {
                initialID[i]++
                carry = false // did not wrap round
            }
            i--
        }
        return res
    }

    /**
     * 获取需要标记响应的命令的回复。
     *
     */
    private func getReply() {
        getReply(true) // tagged response
    }

    /**
     * 读取响应，获取命令的回复。
     *
     * @param wantTag 如果命令需要标记的响应，则为true。
     */
    private func getReply(wantTag: Bool) {
        replyLines.clear()
        let reader = _reader.getOrThrow {SocketException("Connection closed without indication.")}
        var line = reader.readUntilCRLF().getOrThrow {SocketException("Connection closed without indication.")}

        replyLines.append(line)

        if (wantTag) {
            while (IMAPReply.isUntagged(line)) {
                var literalCount = IMAPReply.literalCount(line)
                let isMultiLine = literalCount >= 0
                while (literalCount >= 0) {
                    line = reader.readUntilCRLF().getOrThrow {SocketException("Connection closed without indication.")}
                    replyLines.append(line)
                    literalCount -= line.size + 2 // Allow for CRLF
                }
                if (isMultiLine) {
                    if (let Some(il) <- chunkListener) {
                        let clear = il(this)
                        if (clear) {
                            fireReplyReceived(IMAPReply.PARTIAL, String.empty)
                            replyLines.clear()
                        }
                    }
                }
                line = reader.readUntilCRLF().getOrThrow {SocketException("Connection closed without indication.")} // get next chunk or final tag

                replyLines.append(line)
            }
            // check the response code on the last line
            replyCode = IMAPReply.getReplyCode(line)
        } else {
            replyCode = IMAPReply.getUntaggedReplyCode(line)
        }

        fireReplyReceived(replyCode, String.empty)
    }

    /**
     * 返回对发送到服务器的最后一个命令的回复。该值是一个包含所有回复行（包括换行）的字符串。
     *
     * @return 最后一个服务器响应。
     */
    public func getReplyString() {
        let buffer = StringBuilder(256)
        for (s in replyLines) {
            buffer.append(s)
            buffer.append(SocketClient.NETASCII_EOL)
        }

        return buffer.toString()
    }

    /**
     * 返回作为对发送到服务器的最后一个命令的回复而接收到的行数组。
     *
     * @return 最后一个服务器响应。
     */
    public func getReplyStrings() {
        return replyLines.toArray()
    }

    /**
     * 返回当前IMAP客户端状态。
     *
     * @return 当前IMAP客户端状态。
     */
    public func getState() {
        return state;
    }

    /**
     * 向服务器发送不带参数的命令，并返回回复代码。
     *
     * @param command 要发送的IMAP命令
     * @return 服务器回复代码（参考IMAPReply）。
     */
    public func sendCommand(command: String) {
        return sendCommand(command, None)
    }

    /**
     * 向服务器发送命令和参数，并返回回复代码。
     *
     * @param command 要发送的IMAP命令
     * @param args    命令参数
     * @return 服务器回复代码（参考IMAPReply）。
     */
    public func sendCommand(command: String, args: ?String) {
        return sendCommandWithID(generateCommandID(), command, args)
    }

    /**
     * 向服务器发送命令和参数，并返回回复代码。
     *
     * @param commandID 命令ID(tag)
     * @param command   要发送的IMAP命令
     * @param args      命令参数
     * @return 服务器回复代码(IMAPReply.OK,IMAPReply.NO,IMAPReply.BAD)
     */
    private func sendCommandWithID(commandID: ?String, command: String, args: ?String) {
        let __commandBuffer = StringBuilder()
        if (commandID.isSome()) {
            __commandBuffer.append(commandID.getOrThrow())
            __commandBuffer.append(' ')
        }
        __commandBuffer.append(command)

        if (args.isSome()) {
            __commandBuffer.append(' ')
            __commandBuffer.append(args.getOrThrow())
        }
        __commandBuffer.append(SocketClient.NETASCII_EOL)

        let message = __commandBuffer.toString()
        __writer.getOrThrow().write(message)
        __writer.getOrThrow().flush()

        fireCommandSent(command, message)

        getReply()
        return replyCode
    }

    /**
     * 将数据发送到服务器并返回回复代码。
     *
     * @param data 要发送的数据
     * @return 服务器回复代码（参考IMAPReply）
     */
    public func sendData(data: String) {
        return sendCommandWithID(None, data, None)
    }

    /**
     * 设置当前块侦听器。如果已注册侦听器并且实现返回true，则任何已注册的PrintCommandListener侦听器实例将使用部分响应和状态IMAPReply.PARTIAL调用，以表示最终回复代码尚不清楚。
     *
     * @param 要使用的块监听器，或者None
     */
    public func setChunkListener(listener: Option<(IMAP) -> Bool>) {
        chunkListener = listener
    }

    /**
     * 设置IMAP客户端状态。这必须是IMAPState之一。
     *
     * @param state 新的状态
     */
    protected func setState(state: IMAPState) {
        this.state = state
    }
}

public enum IMAPState {
    /** 一个常数，表示客户端尚未连接到服务器的状态。 */
    DISCONNECTED_STATE
    |
        /** 表示“未验证”状态。 */
        NOT_AUTH_STATE
    |
        /** 表示“已认证”状态。 */
        AUTH_STATE
    |
        /** 表示“注销”状态的常数。 */
        LOGOUT_STATE
}
