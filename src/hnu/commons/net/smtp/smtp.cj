package hnu.commons.net.smtp

from std import io.InputStream
from std import io.OutputStream
from std import io.BufferedInputStream
from std import io.BufferedOutputStream
from std import io.StringWriter
from std import io.StringReader
from std import collection.ArrayList
from std import convert.Parsable
from std import socket.StreamingSocket
import hnu.commons.net.SocketClient
import hnu.commons.net.ProtocolCommandSupport
import hnu.commons.net.ProtocolCommandListener
import hnu.commons.net.MalformedServerReplyException
import hnu.commons.net.io.CRLFLineReader
// import hnu.commons.net.util.NetConstants

/**
 * SMTP类提供实现SMTP客户端所需的基本功能，提供一组与命令名称对应的方法以便于实现SMTP客户端。
 * 没有特殊需要，应该使用SMTPClient类而不是直接使用SMTP类。\n
 *
 * SMTP服务器可能因为各种原因提前关闭连接，SMTP类的方法在检测到服务器响应的SMTPReply.SERVICE_NOT_AVAILABLE时，
 * 会抛出SMTPConnectionClosedException异常。\n
 *
 * 当遇到SMTPConnectionClosedException时，应该使用disconnect()断开连接，以正确清理SMTP使用的系统资源。
 * 在断开连接之前，您可以使用getReplyCode、getReplyString和getReplyStrings检查最后一个回复代码和文本。\n
 *
 * 当无法正确解析服务器响应的回复时，抛出MalformedServerReplyException异常。
 */
public open class SMTP <: SocketClient {

    /**
     * SMPT默认端口 25
     */
    public static let DEFAULT_PORT = 25

    var reader: ?StringReader<StreamingSocket> = None
    var writer: ?StringWriter<StreamingSocket> = None
    private var replyCode: Int64 = 0
    private var replyLines = ArrayList<String>()
    private var newReplyString: Bool = false
    private var replyString: String = ""

    /**
     * SMTP默认构造器，初始化默认端口
     */
    public init() {
        this._defaultPort_ = 25
    }

    protected open override func _connectAction_(): Unit {
        super._connectAction_()
        let socket = _socket_.getOrThrow()
        this.reader = StringReader(socket)
        this.writer = StringWriter(socket)
        this.getReply()
    }

    /**
     * 关闭与SMTP服务器的连接，并将某些内部数据设置为None。
     * 最后一个命令的回复文本和代码信息将被清空。
     */
    public func disconnect() {
        super.disconnect()
        this.reader = None
        this.writer = None
        this.replyString = ""
        this.replyLines.clear()
        this.newReplyString = false
    }

    /**
     * 向服务器发送命令，返回服务器响应的回复代码。
     *
     * @param command      要发送的命令（SMPTCommand中定义的整数）
     * @return 回复代码
     */
    public func sendCommand(command: Int64): Int64 {
        return this.sendCommand(command, "")
    }

    /**
     * 向服务器发送命令，返回服务器响应的回复代码。
     *
     * @param command      要发送的命令（SMPTCommand中定义的整数）
     * @param args         命令参数，可为None
     * @return 回复代码
     */
    public func sendCommand(command: Int64, args: ?String): Int64 {
        return this.sendCommand(SMTPCommand.getCommand(command), args)
    }

    /**
     * 向服务器发送命令，返回服务器响应的回复代码。
     *
     * @param command      要发送的命令（SMPTCommand中定义的整数）
     * @param args         命令参数，可为None
     * @param includeSpace 是否在命令和参数之间增加空格
     * @return 回复代码
     */
    private func sendCommand(command: Int64, args: ?String, includeSpace: Bool): Int64 {
        return this.sendCommand(SMTPCommand.getCommand(command), args, includeSpace)
    }

    /**
     * 向服务器发送命令，也可用于发送文本数据，返回服务器响应的回复代码。
     *
     * @param command      要发送的命令（纯文本形式）
     * @return 回复代码
     */
    public func sendCommand(command: String): Int64 {
        return this.sendCommand(command, None)
    }

    /**
     * 向服务器发送命令，也可用于发送文本数据，返回服务器响应的回复代码。
     *
     * @param command      要发送的命令（纯文本形式）
     * @param args         命令参数，可为None
     * @return 回复代码
     */
    public func sendCommand(command: String, args: ?String): Int64 {
        return this.sendCommand(command, args, true)
    }

    /**
     * 向服务器发送命令，也可用于发送文本数据，返回服务器响应的回复代码。
     *
     * @param command      要发送的命令（纯文本形式）
     * @param args         命令参数，可为None
     * @param includeSpace 是否在命令和参数之间增加空格
     * @return 回复代码
     */
    private func sendCommand(command: String, args: ?String, includeSpace: Bool): Int64 {
        let __commandBuffer = StringBuilder()
        __commandBuffer.append(command)
        if (args.isSome()) {
            if (includeSpace) {
                __commandBuffer.append(' ')
            }
            __commandBuffer.append(args.getOrThrow())
        }

        __commandBuffer.append(SocketClient.NETASCII_EOL)
        let message = __commandBuffer.toString()
        this.writer.getOrThrow().write(message)
        this.writer.getOrThrow().flush()
        this.fireCommandSent(command, message)
        return this.getReply()
    }

    /**
     * 从SMTP服务器获取回复并返回整数回复代码。调用此方法后，可以通过调用getReplyString或getReplyStrings来访问实际的回复文本。
     *
     * @return 获取的SMTP回复代码的整数值。
     */
    public func getReply(): Int64 {
        this.newReplyString = true
        this.replyLines.clear()

        let reader = this.reader.getOrThrow {SMTPConnectionClosedException("Connection closed without indication.")}

        var line = reader.readUntilCRLF().getOrThrow {
            SMTPConnectionClosedException("Connection closed without indication.")
        }
        let length = line.size

        if (length < 3) {
            throw MalformedServerReplyException("Truncated server reply: " + line)
        }

        try {
            replyCode = Int64.parse(line[0..3])
        } catch (e: IllegalArgumentException) {
            throw MalformedServerReplyException("Could not parse response code.\nServer Reply: " + line)
        }

        this.replyLines.append(line)
        if (length > 3 && line[3] == b'-') {
            do {
                line = reader.readUntilCRLF().getOrThrow {
                    SMTPConnectionClosedException("Connection closed without indication.")
                }
                this.replyLines.append(line)
            } while (!(line.size >= 4 && line[3] != b'-' && (line[0] >= b'0' && line[0] <= b'9')))
        }

        this.fireReplyReceived(this.replyCode, this.getReplyString())
        if (this.replyCode == SMTPReply.SERVICE_NOT_AVAILABLE) {
            throw SMTPConnectionClosedException("SMTP response 421 received.  Server closed connection.")
        }

        return this.replyCode
    }

    /**
     *
     * 返回上次SMTP响应的回复代码的整数值。通常只有在连接到服务器的时候用来检查连接状态，因为connect方法返回类型为Unit。
     *
     * @return 上次SMTP响应的回复代码的整数值。
     */
    public func getReplyCode(): Int64 {
        return this.replyCode
    }

    /**
     * 返回最后一个SMTP服务器响应的文本的数组形式，每个元素为一行。
     *
     * @return 最后一个SMTP服务器响应的文本的数组形式，每个元素为一行。
     */
    public func getReplyStrings(): Array<String> {
        return this.replyLines.toArray()
    }

    /**
     * 返回最后一个SMTP服务器响应的完整文本，包括NETASCII格式的所有行尾标记。
     *
     * @return 最后一个SMTP响应的完整文本，以字符串形式表示。
     */
    public func getReplyString(): String {
        if (newReplyString) {
            let sb = StringBuilder()
            for (line in replyLines) {
                sb.append(line)
                sb.append(SocketClient.NETASCII_EOL)
            }
            replyString = sb.toString()
        }

        return replyString
    }

    /**
     * 向服务器发送SMTP DATA命令，接受响应并返回回复代码。
     *
     * @return 服务器响应的回复代码
     */
    public func data() {
        return sendCommand(SMTPCommand.DATA)
    }

    /**
     * 向服务器发送SMTP EXPN命令，接受响应并返回回复代码。
     *
     * @param name 要扩展的名称。
     * @return 服务器响应的回复代码
     */
    public func expn(name: String) {
        return sendCommand(SMTPCommand.EXPN, name)
    }

    /**
     * 向服务器发送SMTP HELO命令，接受响应并返回回复代码。
     *
     * @param hostname 发送者的主机名。
     * @return 服务器响应的回复代码
     */
    public func helo(hostname: String) {
        return sendCommand(SMTPCommand.HELO, hostname)
    }

    /**
     * 向服务器发送SMTP HELP命令，接受响应并返回回复代码。
     *
     * @return 服务器响应的回复代码
     */
    public func help() {
        return sendCommand(SMTPCommand.HELP)
    }

    /**
     * 向服务器发送SMTP HELP命令，接受响应并返回回复代码。
     *
     * @param command 要获取帮助的命令名称。
     * @return 服务器响应的回复代码
     */
    public func help(command: String) {
        return sendCommand(SMTPCommand.HELP, command)
    }

    /**
     * 向服务器发送SMTP MAIL命令，接受响应并返回回复代码。
     *
     * @param reversePath 反向路径。
     * @return 服务器响应的回复代码
     */
    public func mail(reversePath: String) {
        return sendCommand(SMTPCommand.MAIL, reversePath, false)
    }

    /**
     * 向服务器发送SMTP NOOP命令，接受响应并返回回复代码。
     *
     * @return 服务器响应的回复代码
     */
    public func noop() {
        return sendCommand(SMTPCommand.NOOP)
    }

    /**
     * 向服务器发送SMTP QUIT命令，接受响应并返回回复代码。
     *
     * @return 服务器响应的回复代码
     */
    public func quit() {
        return sendCommand(SMTPCommand.QUIT)
    }

    /**
     * 向服务器发送SMTP RCPT命令，接受响应并返回回复代码。
     *
     * @param forwardPath The forward path.
     * @return 服务器响应的回复代码
     */
    public func rcpt(forwardPath: String) {
        return sendCommand(SMTPCommand.RCPT, forwardPath, false)
    }

    /**
     * 向服务器发送SMTP RSET命令，接受响应并返回回复代码。
     *
     * @return 服务器响应的回复代码
     */
    public func rset() {
        return sendCommand(SMTPCommand.RSET)
    }

    /**
     * 向服务器发送SMTP SAML命令，接受响应并返回回复代码。
     *
     * @param reversePath 反向路径。
     * @return 服务器响应的回复代码

     */
    public func saml(reversePath: String) {
        return sendCommand(SMTPCommand.SAML, reversePath)
    }

    /**
     * 向服务器发送SMTP SEND命令，接受响应并返回回复代码。
     *
     * @param reversePath 反向路径。
     * @return 服务器响应的回复代码
     */
    public func send(reversePath: String) {
        return sendCommand(SMTPCommand.SEND, reversePath)
    }

    /**
     * 向服务器发送SMTP SOML命令，接受响应并返回回复代码。
     *
     * @param reversePath 反向路径。
     * @return 服务器响应的回复代码
     */
    public func soml(reversePath: String) {
        return sendCommand(SMTPCommand.SOML, reversePath)
    }

    /**
     * 向服务器发送SMTP TURN命令，接受响应并返回回复代码。
     *
     * @return 服务器响应的回复代码
     */
    public func turn() {
        return sendCommand(SMTPCommand.TURN)
    }

    /**
     * 向服务器发送SMTP VRFY命令，接受响应并返回回复代码。
     *
     * @param user 要验证的用户地址。
     * @return 服务器响应的回复代码
     */
    public func vrfy(user: String) {
        return sendCommand(SMTPCommand.VRFY, user)
    }
}
