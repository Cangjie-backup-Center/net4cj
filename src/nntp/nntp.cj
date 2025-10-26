package commonsNet.nntp

import std.io.StringReader
import std.io.StringWriter
import std.io.InputStream
import std.net.StreamingSocket
import std.convert.Parsable
import commonsNet.SocketClient
import commonsNet.ProtocolCommandSupport
import commonsNet.MalformedServerReplyException
import commonsNet.io.CRLFLineReader

/**
 * NNTP的基本功能。
 *
 * NNTP类本身并不打算直接使用，提供它只是为了方便您在需要时实现自己的NNTP客户端。如果你不需要自己的实现，
 * 您应该使用NNTPClient。NNTP类提供各种NNTP常量，提供了一组名称与NNTP命令名称相对应的方法来便于交互。\n
 * 如果客户端空闲时间超过给定时间段，或者服务器被操作员或其他原因关闭，则NNTP服务器可能会选择提前关闭连接。
 * 当NNTP类接收到服务器连接对命令响应的NNTPReply.SERVICE_DISCONTINUED时，将检测到提前关闭的NNTP连接，
 * 遇到该回复的NNTP类方法将抛出NNTPConnectionClosedException。
 * 当遇到NNTPConnectionClosedException时，必须使用disconnect（）断开连接，以正确清理NNTP使用的系统资源。
 * 在断开连接之前，您可以使用getReplyCode和getReplyString检查最后的回复代码和文本。\n
 * 当从服务器接收到的回复与协议规范的偏离程度足以使其无法以有用的方式进行解释时，将抛出MalformedServerReplyException。
 *
 *
 * @see NNTPClient
 * @see NNTPConnectionClosedException
 * @see MalformedServerReplyException
 */
public open class NNTP <: SocketClient {
    /** NNTP默认端口 */
    public static let DEFAULT_PORT: UInt16 = 119

    var _isAllowedToPost: Bool = false
    private var replyCode = -1
    private var replyString = ""

    /**
     * 包装StreamingSocket以与服务器通信。由｛@link#_connectAction_｝初始化。所有从服务器读取都应该通过此变量完成。
     */
    protected var _reader_: ?StringReader<StreamingSocket> = None

    /**
     * 包装StreamingSocket以与服务器通信。由｛@link#_connectAction_｝初始化。所有向服务器写入都应该通过此变量完成。
     */
    protected var _writer_: ?StringWriter<StreamingSocket> = None

    /**
     * 默认的NNTP构造函数。将默认端口设置为<code>DEFAULT_PORT</code>。
     */
    public NNTP() {
        _defaultPort_ = DEFAULT_PORT
    }

    /**
     * 启动控制连接并获得初始回复，确定是否允许客户端发布到服务器。包装_socket_来初始化_reader_和_writer_。
     */
    protected override func _connectAction_() {
        super._connectAction_()
        _reader_ = StringReader(_socket_.getOrThrow())
        _writer_ = StringWriter(_socket_.getOrThrow())
        getReply()

        _isAllowedToPost = replyCode == NNTPReply.SERVER_READY_POSTING_ALLOWED
    }

    /**
     * 用于向服务器发送NNTP ARTICLE命令的便捷方法，接受响应并返回响应码。
     *
     * @return 从服务器收到的响应码。
     */
    public func article() {
        return sendCommand(NNTPCommand.ARTICLE)
    }

    /**
     * 用于向服务器发送NNTP ARTICLE命令的便捷方法，接受响应并返回响应码。
     *
     * @param articleNumber 要从当前选定的新闻组请求的文章编号。
     * @return 从服务器收到的响应码。
     */
    public func article(articleNumber: Int64) {
        return sendCommand(NNTPCommand.ARTICLE, articleNumber.toString())
    }

    /**
     * 用于向服务器发送NNTP ARTICLE命令的便捷方法，接受响应并返回响应码。
     *
     * @param messageId 所请求文章的消息标识符，包括闭合的&lt;和&gt;字符。
     * @return 从服务器收到的响应码。
     */
    public func article(messageId: String) {
        return sendCommand(NNTPCommand.ARTICLE, messageId)
    }

    /**
     * 用于向服务器发送AUTHINFO PASS命令的便捷方法，接受响应并返回响应码。此操作应该紧随AUTHINFO USER命令之后。
     *
     * @param password 有效的密码
     * @return 从服务器收到的响应码。服务器应该为此命令返回281或502。
     */
    public func authinfoPass(password: String) {
        let passParameter = "PASS " + password
        return sendCommand(NNTPCommand.AUTHINFO, passParameter)
    }

    /**
     * 用于向服务器发送AUTHINFO USER命令的便捷方法，接受响应并返回响应码。
     *
     * @param user 有效的用户名
     * @return 从服务器收到的响应码。服务器应该为此命令返回281或381。
     */
    public func authinfoUser(user: String) {
        let userParameter = "USER " + user
        return sendCommand(NNTPCommand.AUTHINFO, userParameter)
    }

    /**
     * 用于向服务器发送NNTP BODY命令的便捷方法，接受响应并返回响应码。
     *
     * @return 从服务器收到的响应码。
     */
    public func body() {
        return sendCommand(NNTPCommand.BODY)
    }

    /**
     * 用于向服务器发送NNTP BODY命令的便捷方法，接受响应并返回响应码。
     *
     * @param articleNumber 要从当前选定的新闻组请求的文章编号。
     * @return 从服务器收到的响应码。
     */
    public func body(articleNumber: Int64) {
        return sendCommand(NNTPCommand.BODY, articleNumber.toString())
    }

    /**
     * 用于向服务器发送NNTP BODY命令的便捷方法，接受响应并返回响应码。
     *
     * @param messageId 所请求文章的消息标识符，包括闭合的&lt;和&gt;字符。
     * @return 从服务器收到的响应码。
     */
    public func body(messageId: String) {
        return sendCommand(NNTPCommand.BODY, messageId)
    }

    /**
     * 关闭与NNTP服务器的连接，并将某些内部数据置空，以便可以回收空间。
     */
    public override func disconnect() {
        super.disconnect()
        _reader_ = None
        _writer_ = None
        replyString = ""
        _isAllowedToPost = false
    }

    /**
     * 从NNTP服务器获取回复并返回整数响应码。调用此方法后，可以从getReplySstring访问实际的响应文本。
     *
     * @return 服务器对该命令响应的响应代码的整数值。
     */
    public func getReply(): Int64 {
        if (let Some(line) <- _reader_.getOrThrow().readUntilCRLF()) {
            replyString = line
        } else {
            throw NNTPConnectionClosedException("Connection closed without indication.")
        }

        // In case we run into an anomaly we don't want fatal index exceptions
        // to be thrown.
        if (replyString.size < 3) {
            throw MalformedServerReplyException("Truncated server reply: " + replyString)
        }

        try {
            replyCode = Int64.parse(replyString[0..3])
        } catch (e: IllegalArgumentException) {
            throw MalformedServerReplyException("Could not parse response code.\nServer Reply: " + replyString)
        }

        fireReplyReceived(replyCode, replyString + SocketClient.NETASCII_EOL)

        if (replyCode == NNTPReply.SERVICE_DISCONTINUED) {
            throw NNTPConnectionClosedException("NNTP response 400 received.  Server closed connection.")
        }

        return replyCode
    }

    /**
     * 返回最后一个NNTP回复的回复代码的整数值。
     *
     * 通常只有在连接到NNTP服务器后使用此方法来检查连接是否成功，因为connect没有返回值。
     *
     * @return 最后一个NNTP回复的回复代码的整数值。
     */
    public func getReplyCode() {
        return replyCode
    }

    /**
     * 返回上一个NNTP服务器响应的完整文本（不包括行尾标记）。
     *
     * @return 上一个NNTP服务器响应的完整文本。
     */
    public func getReplyString() {
        return replyString
    }

    /**
     * 用于向服务器发送NNTP GROUP命令的便捷方法，接受响应并返回响应码。
     *
     * @param newsgroup 要选择的新闻组名称。
     * @return 从服务器收到的响应码。
     */
    public func group(newsgroup: String) {
        return sendCommand(NNTPCommand.GROUP, newsgroup)
    }

    /**
     * 用于向服务器发送NNTP HEAD命令的便捷方法，接受响应并返回响应码。
     *
     * @return 从服务器收到的响应码。
     */
    public func head() {
        return sendCommand(NNTPCommand.HEAD)
    }

    /**
     * 用于向服务器发送NNTP HEAD命令的便捷方法，接受响应并返回响应码。
     *
     * @param articleNumber 要从当前选定的新闻组请求的文章编号。
     * @return 从服务器收到的响应码。
     */
    public func head(articleNumber: Int64) {
        return sendCommand(NNTPCommand.HEAD, articleNumber.toString())
    }

    /**
     * 用于向服务器发送NNTP HEAD命令的便捷方法，接受响应并返回响应码。
     *
     * @param messageId 所请求文章的消息标识符，包括闭合的&lt;和&gt;字符。
     * @return 从服务器收到的响应码。
     */
    public func head(messageId: String) {
        return sendCommand(NNTPCommand.HEAD, messageId)
    }

    /**
     * 用于向服务器发送NNTP HELP命令的便捷方法，接受响应并返回响应码。
     *
     * @return 从服务器收到的响应码。
     */
    public func help() {
        return sendCommand(NNTPCommand.HELP)
    }

    /**
     * 用于向服务器发送NNTP IHAVE命令的便捷方法，接受响应并返回响应码。
     *
     * @param messageId 所请求文章的消息标识符，包括闭合的&lt;和&gt;字符。
     * @return 从服务器收到的响应码。
     */
    public func ihave(messageId: String) {
        return sendCommand(NNTPCommand.IHAVE, messageId)
    }

    /**
     * 表示是否允许客户端将文章发布到其当前连接的服务器。
     *
     * @return 如果客户端可以将文章发布到服务器，则为true，否则为false。
     */
    public func isAllowedToPost() {
        return _isAllowedToPost
    }

    /**
     * 用于向服务器发送NNTP LAST命令的便捷方法，接受响应并返回响应码。
     *
     * @return 从服务器收到的响应码。
     */
    public func last() {
        return sendCommand(NNTPCommand.LAST)
    }

    /**
     * 用于向服务器发送NNTP LIST命令的便捷方法，接受响应并返回响应码。
     *
     * @return 从服务器收到的响应码。
     */
    public func list() {
        return sendCommand(NNTPCommand.LIST)
    }

    /**
     * 扩展LIST命令的一个包装，它接受一个参数，允许我们选择性地列出多个组。
     *
     * @param wildmat 一种wildmat（伪正则表达式）模式。有关详细信息，请参阅RFC 2980。
     * @return 从服务器收到的响应码。
     */
    public func listActive(wildmat: String) {
        return sendCommand(NNTPCommand.LIST, "ACTIVE ${wildmat}")
    }

    /**
     * 用于向服务器发送 "NEWGROUPS" 命令的便捷方法，接受响应并返回响应码。
     *
     * @param date          要检查的新组的日期。格式为yyMMdd。
     * @param time          要检查的新组的时间。格式为HHmmss，24小时制。
     * @param GMT           如果时间为GMT，则为true；如果为服务器本地时间，则为false。
     * @param distributions 逗号分隔的distributions列表，用于检查新组。如果没有则设置为None。
     * @return 从服务器收到的响应码。
     */
    public func newgroups(date: String, time: String, GMT: Bool, distributions: ?String) {
        let buffer = StringBuilder()

        buffer.append(date)
        buffer.append(' ')
        buffer.append(time)

        if (GMT) {
            buffer.append(' ')
            buffer.append("GMT")
        }

        if (distributions.isSome()) {
            buffer.append(" <")
            buffer.append(distributions.getOrThrow())
            buffer.append('>')
        }

        return sendCommand(NNTPCommand.NEWGROUPS, buffer.toString())
    }

    /**
     * 用于向服务器发送 "NEWGROUPS" 命令的便捷方法，接受响应并返回响应码。
     *
     * @param date          要检查的新新闻的日期。格式为yyMMdd。
     * @param time          要检查的新新闻的时间。格式为HHmmss，24小时制。
     * @param GMT           如果时间为GMT，则为true；如果为服务器本地时间，则为false。
     * @param distributions 逗号分隔的distributions列表，用于检查新新闻。如果没有则设置为None。
     * @return 从服务器收到的响应码。
     */
    public func newnews(newsgroups: String, date: String, time: String, GMT: Bool, distributions: ?String) {
        let buffer = StringBuilder()

        buffer.append(newsgroups)
        buffer.append(' ')
        buffer.append(date)
        buffer.append(' ')
        buffer.append(time)

        if (GMT) {
            buffer.append(' ')
            buffer.append("GMT")
        }

        if (distributions.isSome()) {
            buffer.append(" <")
            buffer.append(distributions)
            buffer.append('>')
        }

        return sendCommand(NNTPCommand.NEWNEWS, buffer.toString())
    }

    /**
     * 用于向服务器发送NNTP NEXT命令的便捷方法，接受响应并返回响应码。
     *
     * @return 从服务器收到的响应码。
     */
    public func next() {
        return sendCommand(NNTPCommand.NEXT)
    }

    /**
     * 用于向服务器发送NNTP POST命令的便捷方法，接受响应并返回响应码。
     *
     * @return 从服务器收到的响应码。
     */
    public func post() {
        return sendCommand(NNTPCommand.POST)
    }

    /**
     * 用于向服务器发送NNTP QUIT命令的便捷方法，接受响应并返回响应码。
     *
     * @return 从服务器收到的响应码。
     */
    public func quit() {
        return sendCommand(NNTPCommand.QUIT)
    }

    /**
     * 向服务器发送不带参数的NNTP命令，等待答复并返回数字响应代码。
     *
     * 调用后，要了解更多详细信息，可以通过调用{@link#getReplyString getReplyString}来访问实际的回复文本。
     *
     * @param command 要发送的NNTP命令的文本表示形式。
     * @return 服务器对该命令响应的响应代码的整数值。
     */
    public func sendCommand(command: String) {
        return sendCommand(command, None)
    }

    /**
     * 向服务器发送NNTP命令，等待答复并返回数字响应代码。
     *
     * 调用后，要了解更多详细信息，可以通过调用{@link#getReplyString getReplyString}来访问实际的回复文本。
     *
     * @param command 要发送的NNTP命令的文本表示形式。
     * @param args    NNTP命令的参数，如果为None表示没有参数。
     * @return 服务器对该命令响应的响应代码的整数值。
     */
    public func sendCommand(command: String, args: ?String) {
        let message = if (let Some(args) <- args) {
            "${command} ${args}${SocketClient.NETASCII_EOL}"
        } else {
            "${command}${SocketClient.NETASCII_EOL}"
        }

        _writer_.getOrThrow().write(message)
        _writer_.getOrThrow().flush()
        fireCommandSent(command, message)
        return getReply()
    }

    /**
     * 用于向服务器发送NNTP STAT命令的便捷方法，接受响应并返回响应码。
     *
     * @return 从服务器收到的响应码。
     */
    public func stat() {
        return sendCommand(NNTPCommand.STAT)
    }

    /**
     * 用于向服务器发送NNTP STAT命令的便捷方法，接受响应并返回响应码。
     *
     * @param articleNumber 要从当前选定的新闻组请求的文章编号。
     * @return 从服务器收到的响应码。
     */
    public func stat(articleNumber: Int64) {
        return sendCommand(NNTPCommand.STAT, articleNumber.toString())
    }

    /**
     * 用于向服务器发送NNTP STAT命令的便捷方法，接受响应并返回响应码。
     *
     * @param messageId  所请求文章的消息标识符，包括闭合的&lt;和&gt;字符。
     * @return 从服务器收到的响应码。
     */
    public func stat(messageId: String) {
        return sendCommand(NNTPCommand.STAT, messageId)
    }

    /**
     * 用于向服务器发送NNTP XHDR命令的便捷方法，接受响应并返回响应码。
     *
     * @param header           信息头字符串，有关有效信息头，请参阅RFC-1036。
     * @param selectedArticles 所请求的文章范围的字符串形式。可以是一个文章编号，或者是"XXXX-YYYY"形式的字符串，其中XXXX和YYYY为当前组中合法的编号。
     * @return 从服务器收到的响应码。
     */
    public func xhdr(header: String, selectedArticles: String) {
        return sendCommand(NNTPCommand.XHDR, "${header} ${selectedArticles}")
    }

    /**
     * 用于向服务器发送NNTP XOVER命令的便捷方法，接受响应并返回响应码。
     *
     * @param selectedArticles 所请求的文章范围的字符串形式。可以是一个文章编号，或者是"XXXX-YYYY"形式的字符串，其中XXXX和YYYY为当前组中合法的编号。
     * @return 从服务器收到的响应码。
     */
    public func xover(selectedArticles: String) {
        return sendCommand(NNTPCommand.XOVER, selectedArticles)
    }
}
