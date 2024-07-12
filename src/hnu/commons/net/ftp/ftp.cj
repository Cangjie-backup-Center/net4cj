package hnu.commons.net.ftp

import hnu.commons.net.SocketClient
import hnu.commons.net.ProtocolCommandSupport
import hnu.commons.net.MalformedServerReplyException
// import hnu.commons.net.io.Reader
import hnu.commons.net.io.CRLFLineReader
from std import io.InputStream
from std import io.OutputStream
from std import io.StringWriter
from std import socket.SocketAddress
from std import socket.SocketAddressKind
from std import collection.ArrayList
from std import convert.Parsable

/**
 * FTP 扩展了 SocketClient ，提供了实现 FTP 客户端所需的基本功能。\n
 * 从 FTP 派生的{@link FTPClient }类实现了 FTP 客户端所需的所有功能。\n
 * FTP 类供对了各种 FTP 常量的访问，并使具有特殊需求的程序员更容易与 FTP 协议交互并实现自己的客户端。 FTP 类中包含一组名称对应于 FTP 命令的方法，用于促进这种交互。\n
 * 如果客户端空闲时间超过给定的时间周期（通常为900秒）， FTP 服务器可能会选择提前关闭连接。
 * 当 FTP 类检测到 FTP 服务器过早关闭连接时，它将在接收到 {@link FTPReply#SERVICE_NOT_AVAILABLE FTPReply.SERVICE_NOT_AVAILABLE } 响应时抛出 {@link FTPConnectionClosedException} 。
 * 当您遇到 {@link FTPConnectionClosedException} 时，您必须使用 {@link #disconnect() disconnect()} 断开连接以正确清理系统资源。断开连接之前，可以使用 {@link #getReplyCode() getReplyCode()} ， {@link #getReplyString() getReplyString()} 和 {@link #getReplyStrings() getReplyStrings()} 检查最后回复代码和文本。\n
 * 另外，可以通过定期向服务器发送 NOOP 命令来避免在客户端空闲时断开服务器连接。
 *
 * @see FTPClient
 * @see FTPConnectionClosedException
 */
public open class FTP <: SocketClient {
    /**默认的FTP控制端口号*/
    public static let DEFAULT_PORT: UInt16 = 21

    /**FTP回复代码长度*/
    public static let REPLY_CODE_LEN: Int64 = 3

    /**文件类型常量：ASCII文件。默认文件类型。*/
    public static let ASCII_FILE_TYPE = 0

    /**文件类型常量：EBCDIC文件*/
    public static let EBCDIC_FILE_TYPE = 1

    /**文件类型常量：二进制图像文件*/
    public static let BINARY_FILE_TYPE = 2

    /**文件类型常量：本地类型文件*/
    public static let LOCAL_FILE_TYPE = 3

    /**文本格式常量：非打印文本格式*/
    public static let NON_PRINT_TEXT_FORMAT = 4

    /**文本格式常量：Telnet文本格式*/
    public static let TELNET_TEXT_FORMAT = 5

    /**文本格式常量：ASA垂直格式控制字符*/
    public static let CARRIAGE_CONTROL_TEXT_FORMAT = 6

    /**文件结构常量：字节序列文件*/
    public static let FILE_STRUCTURE = 7

    /**文件结构常量：记录序列文件*/
    public static let RECORD_STRUCTURE = 8

    /**文件结构常量：独立索引页面集合文件*/
    public static let PAGE_STRUCTURE = 9

    /**传输模式常量：字节流传输模式*/
    public static let STREAM_TRANSFER_MODE = 10

    /**传输模式常量：块传输模式*/
    public static let BLOCK_TRANSFER_MODE = 11

    /**传输模式常量：压缩传输模式*/
    public static let COMPRESSED_TRANSFER_MODE = 12

    /**文件类型的字符表示的集合*/
    private static let modes = "AEILNTCFRPSBC"

    /**FTP 响应码*/
    protected var _replyCode: Int64

    /**如果为 true ，表示有新的回复字符串。*/
    protected var _newReplyString: Bool

    /**FTP 回复字符串*/
    protected var _replyString: String

    /**FTP 回复行*/
    protected let _replyLines: ArrayList<String>

    /**
     * 用于从 FTP 控制连接中读取文本。
     * 此成员最初为 None ，在 {@link #_connectAction_()} 中初始化，并在 {@link #disconnect()} 中设置为 None 。
     */
    protected var _controlInput_: ?CRLFLineReader<StreamingSocket>

    /**
     * 用于将文本写入 FTP 控制连接中。
     * 此成员最初为 None ，在 {@link #_connectAction_()} 中初始化，并在 {@link #disconnect()} 中设置为 None 。
     */
    protected var _controlOutput_: ?StringWriter<StreamingSocket>

    /**如果为 true ，则以数字代码xxx开头的多行响应块必须由相同的数字代码xxx终止。*/
    private var _strictMultilineParsing: Bool = false

    /**如果为 true ，则非多行回复必须具有以下格式：3位数字代码<空格><文本>。如果为 false ，则3位数代码后面不需要跟空格。*/
    private var _strictReplyParsing: Bool = true

    /**构造一个默认的 FTP 对象实例。*/
    public init() {
        _replyCode = 0
        _replyString = ""
        _replyLines = ArrayList<String>()
        _newReplyString = false
        _controlInput_ = None
        _controlOutput_ = None
        _defaultPort_ = DEFAULT_PORT
    }

    /**
     * 封装了对成员 _strictMultilineParsing 的访问和修改。
     * @see _strictMultilineParsing
     */
    public mut prop strictMultilineParsing: Bool {
        get() {
            _strictMultilineParsing
        }
        set(value) {
            _strictMultilineParsing = value
        }
    }

    /**
     * 封装了对成员 _strictReplyParsing的访问和修改。
     * @see _strictReplyParsing
     */
    public mut prop strictReplyParsing: Bool {
        get() {
            _strictReplyParsing
        }
        set(value) {
            _strictReplyParsing = value
        }
    }

    /**
     * 获取 FTP 响应码。
     *
     * @return FTP响应码
     */
    public func getReplyCode() {
        return _replyCode
    }

    /**
     * 获取 FTP 回复字符串。
     *
     * @return FTP回复字符串
     */
    public func getReplyString() {
        if (_newReplyString) {
            _replyString = String.join(_replyLines.toArray(), delimiter: SocketClient.NETASCII_EOL) + SocketClient.
                NETASCII_EOL
        }

        return _replyString
    }

    /**
     * 返回上一次 FTP 服务器响应指定行的文本。每行的行结束标记都被剥离。
     *
     * @param index 要返回的行的索引，从0开始
     *
     * @return 上一次FTP响应的某一行的文本字符串
     */
    public func getReplyString(index: Int64) {
        return _replyLines.get(index)
    }

    /**
     * 获取 FTP 回复行。
     *
     * @return FTP 回复行对应的数组
     */
    public func getReplyStrings() {
        return _replyLines.toArray()
    }

    /**
     * 从FTP服务器获取回复并返回整数回复代码。
     * 在调用此方法后，可以调用 {@link #getReplyString() getReplyString()} 或 {@link #getReplyStrings() getReplyStrings()} 中访问实际的回复文本。
     *
     * @return 获取的 FTP 回复的回复代码的整数值。
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func getReply(): Int64 {
        getReply(true)
    }

    /**
     * 从FTP服务器获取回复并返回整数回复代码。
     *
     * @param reportReply 是否向监听器报告回复内容
     *
     * @return 获取的FTP回复的回复代码的整数值
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    private func getReply(reportReply: Bool): Int64 {
        var length: Int64

        _newReplyString = true
        _replyLines.clear()

        if (let Some(input) <- _controlInput_) {
            if (let Some(line) <- input.readln()) {
                length = line.size

                var code: String
                code = line[0..REPLY_CODE_LEN]
                if (let Some(code: Int64) <- Int64.tryParse(code)) {
                    _replyCode = code
                } else {
                    throw MalformedServerReplyException("Could not parse response code.\nServer Reply: " + line)
                }

                _replyLines.append(line)

                if (length > REPLY_CODE_LEN) {
                    let sep = line[REPLY_CODE_LEN]
                    if (sep == b'-') {
                        var line: String = ""
                        do {
                            if (let Some(s) <- input.readln()) {
                                line = s
                            } else {
                                throw FTPConnectionClosedException("Connection closed without indication.")
                            }
                            _replyLines.append(line)
                        } while (if (strictMultilineParsing) {
                            strictCheck(line, code)
                        } else {
                            lenientCheck(line)
                        })
                    } else if (strictReplyParsing) {
                        if (length == REPLY_CODE_LEN + 1) { // expecting some text
                            throw MalformedServerReplyException("Truncated server reply: '${line}'")
                        }
                        if (Char(sep) != ' ') {
                            throw MalformedServerReplyException("Invalid server reply: '${line}'")
                        }
                    }
                } else if (strictReplyParsing) {
                    throw MalformedServerReplyException("Invalid server reply: '${line}'")
                }
            } else {
                throw FTPConnectionClosedException("Connection closed without indication.")
            }
        } else {
            throw FTPConnectionClosedException("Connection closed without indication.")
        }
        if (reportReply) {
            fireReplyReceived(_replyCode, getReplyString())
        }

        if (_replyCode == FTPReply.SERVICE_NOT_AVAILABLE) {
            throw FTPConnectionClosedException("FTP response 421 received.  Server closed connection.")
        }
        return _replyCode
    }

    /**
     * 创建向 FTP 服务器端发送的消息。
     *
     * @param command 向 FTP 服务器端发送的命令
     * @param args 命令相关参数
     * @return 构建好的消息字符串
     */
    private func buildMessage(command: String, args: ?String): String {
        if (let Some(args) <- args) {
            "${command} ${args}${SocketClient.NETASCII_EOL}"
        } else {
            "${command}${SocketClient.NETASCII_EOL}"
        }
    }

    /**
     * 向 FTP 服务器端发送命令(无参数)。
     *
     * @param command 向 FTP 服务器端发送的命令
     *
     * @return FTP服务器端回复的整数回复代码
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func sendCommand(command: String): Int64 {
        return sendCommand(command, None)
    }

    /**
     * 向 FTP 服务器端发送命令。
     *
     * @param command 向 FTP 服务器端发送的命令
     * @param args 命令相关参数，可以为 None
     *
     * @return FTP服务器端回复的整数回复代码
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func sendCommand(command: String, args: ?String): Int64 {
        let message = buildMessage(command, args)
        send(message)
        fireCommandSent(command, message)
        return getReply()
    }

    /**
     * 向 FTP 服务器端发送消息。
     *
     * @param message 需要发送的消息
     * @throws NoneValueException {@link #_controlOutput_} 未初始化，为None
     */
    private func send(message: String): Unit {
        let output = _controlOutput_.getOrThrow()

        output.write(message)
        output.flush()
    }

    /**获取 FTP 服务器响应内容，但是不报告给监听器。*/
    protected func __getReplyNoReport(): Unit {
        getReply(false)
    }

    /**发送 noop 指令并获得回复，而无需向命令监听器报告。 */
    protected func __noop(): Unit {
        send(buildMessage(FTPCmd.NOOP, None))
        __getReplyNoReport() // This may time out
    }

    /**
     * 初始化控制连接并获取初始回复。初始化 {@link #_controlInput_} 和 {@link #_controlOutput_} 。
     */
    protected open override func _connectAction_(): Unit {
        _connectAction_(None)
    }

    /**
     * 初始化控制连接并获取初始回复。初始化 {@link #_controlInput_} 和 {@link #_controlOutput_} 。
     *
     * @param socketIsReader 要重用的读取器，可以为 None
     */
    protected open func _connectAction_(socketIsReader: ?StringReader<StreamingSocket>): Unit {
        super._connectAction_()
        if (socketIsReader.isNone()) {
            _controlInput_ = CRLFLineReader(StringReader(_socket_.getOrThrow()))
        } else {
            _controlInput_ = CRLFLineReader(socketIsReader.getOrThrow())
        }
        _controlOutput_ = StringWriter(_socket_.getOrThrow())
        getReply()
    }

    /**
     * RFC规范的多行终止检查。
     * 根据RFC规范，如果 FTP 服务器响应的行不以响应码开头，后面跟着一个空格字符，则继续多行响应。
     *
     * @param line 要检查的来自 FTP 服务器的文本行
     * @param code 要比较的 FTP 服务器响应码
     * @return 如果该行指示多行响应应继续，则返回 true ；否则返回 false 。
     */
    private func strictCheck(line: String, code: String): Bool {
        return !(line.startsWith(code) && Char(line[REPLY_CODE_LEN]) == ' ')
    }

    /**
     * 相对宽松地检查 FTP 服务器响应的行是否以数字开头，以判断是否应继续多行响应。
     * @param line FTP响应的某行内容
     * @return 如果该行满足宽松条件，则返回true；否则返回false。
     *
     * @see #strictCheck()
     */
    private func lenientCheck(line: String): Bool {
        return !(line.size > REPLY_CODE_LEN && Char(line[REPLY_CODE_LEN]) != '-' && Char(line[0]) >= '0' &&
            Char(line[0]) <= '9')
    }

    /**
     * 将 FTP ABOR 命令发送到服务器，接收回复并返回回复代码。
     * @return FTP 服务器端回复的整数回复代码
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func abor() {
        return sendCommand(FTPCmd.ABOR)
    }

    /**
     * 将 FTP ACCT 命令发送到服务器，接收回复并返回回复代码。
     * @param account 账户名称
     * @return FTP 服务器端回复的整数回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func acct(account: String) {
        return sendCommand(FTPCmd.ACCT, account)
    }

    /**
     * 将 FTP ALLO 命令发送到服务器，接收回复并返回回复代码。
     * @param bytes 分配的字节数
     * @return FTP 服务器端回复的整数回复代码
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func allo(bytes: Int64) {
        return sendCommand(FTPCmd.ALLO, bytes.toString())
    }

    /**
     * 将 FTP ALLO 命令发送到服务器，接收回复并返回回复代码。
     * @param bytes 分配的字节数
     * @param recordSize 每条记录的字节数
     * @return FTP 服务器端回复的整数回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func allo(bytes: Int64, recordSize: Int64) {
        return sendCommand(FTPCmd.ALLO, "${bytes} R ${recordSize}")
    }

    /**
     * 将 FTP APPE 命令发送到服务器，接收回复并返回回复代码。
     * @param  pathname 在远程端存储文件的路径名
     * @return FTP 服务器端回复的整数回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func appe(pathname: ?String) {
        return sendCommand(FTPCmd.APPE, pathname)
    }

    /**
     * 发送 FTP CDUP 命令到服务器，接收回复并返回回复代码。
     *
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func cdup() {
        return sendCommand(FTPCmd.CDUP)
    }

    /**
     * 发送 FTP CWD 命令到服务器，接收回复并返回回复代码。
     *
     * @param directory 新的工作目录
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func cwd(directory: String) {
        return sendCommand(FTPCmd.CWD, directory)
    }

    /**
     * 发送 FTP DELE 命令到服务器，接收回复并返回回复代码。
     *
     * @param pathname 要删除的路径名
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func dele(pathname: ?String) {
        return sendCommand(FTPCmd.DELE, pathname)
    }

    /**
     * 发送 FTP EPRT 命令到服务器，接收回复并返回回复代码。更多信息参阅(http://www.faqs.org/rfcs/rfc2428.html)
     *
     * @param SocketAddress 使用的套接字地址
     *
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func eprt(address: SocketAddress) {
        var h = address.hostAddress
        if (let Some(idx) <- h.indexOf(b'%')) {
            h = h[..idx]
        }
        let t = if (address.kind == SocketAddressKind.IPv4) {
            "1"
        } else if (address.kind == SocketAddressKind.IPv6) {
            "2"
        } else {
            ""
        }
        return sendCommand(FTPCmd.EPRT, "|${t}|${h}|${address.port}")
    }

    /**
     * 发送 FTP EPSV 命令到服务器，接收回复并返回回复代码。
     *
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func epsv() {
        return sendCommand(FTPCmd.EPSV)
    }

    /**
     * 发送 FTP FEAT 命令到服务器，接收回复并返回回复代码
     *
     * @return 服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func feat() {
        return sendCommand(FTPCmd.FEAT)
    }

    /**
     * 发送 FTP HELP 命令到服务器，接收回复并返回回复代码。
     *
     * @return 服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func help() {
        return sendCommand(FTPCmd.HELP)
    }

    /**
     * 发送 FTP FEAT 命令到服务器，接收回复并返回回复代码。
     *
     * @param command 请求帮助的命令名称
     * @return 服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func help(command: String) {
        return sendCommand(FTPCmd.HELP, command)
    }

    /**
     * 发送 FTP LIST 命令到服务器，接收回复并返回回复代码。
     *
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func list() {
        return sendCommand(FTPCmd.LIST)
    }

    /**
     * 发送 FTP LIST 命令到服务器，接收回复并返回回复代码。
     * @param pathname 要列出的路径名，可以为 None，在这种情况下，命令将不带参数发送。
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func list(pathname: ?String) {
        return sendCommand(FTPCmd.LIST, pathname)
    }

    /**
     * 发送给定文件的 MDTM 命令。
     *
     * @param file 文件名
     * @return 服务器返回的状态码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func mdtm(file: String) {
        return sendCommand(FTPCmd.MDTM, file)
    }

    /**
     * 向服务器发送 FTP MFMT 命令，接收回复并返回回复代码。参阅(http://tools.ietf.org/html/draft-somers-ftp-mfxx-04)
     *
     * @param pathname 要更改 {@link mtime} 的路径名
     * @param timeval  格式为 yyyyMMDDhhmmss 的时间戳
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func mfmt(pathname: ?String, timeval: String) {
        return sendCommand(FTPCmd.MFMT, timeval + " " + (pathname ?? ""))
    }

    /**
     * 向服务器发送 FTP MKD 命令，接收回复并返回回复代码。
     *
     * @param pathname 要创建的新目录的路径名
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func mkd(pathname: ?String) {
        return sendCommand(FTPCmd.MKD, pathname)
    }

    /**
     * 向服务器发送 FTP MLSD 命令，接收回复并返回回复代码。
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func mlsd() {
        return sendCommand(FTPCmd.MLSD)
    }

    /**
     * 向服务器发送 FTP MLSD 命令，接收回复并返回回复代码。
     * @param path 执行命令的具体路径
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func mlsd(path: String) {
        return sendCommand(FTPCmd.MLSD, path)
    }

    /**
     * 向服务器发送 FTP MLST 命令，接收回复并返回回复代码。
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func mlst() {
        return sendCommand(FTPCmd.MLST)
    }

    /**
     * 向服务器发送 FTP MLST 命令，接收回复并返回回复代码。
     * @param path 执行命令的具体路径
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func mlst(path: String) {
        return sendCommand(FTPCmd.MLST, path)
    }

    /**
     * 向服务器发送 FTP MODE 命令，接收回复并返回回复代码。
     *
     * @param mode 要使用的传输模式（TRANSFER_MODE常量之一）
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func mode(mode: Int64) {
        return sendCommand(FTPCmd.MODE, modes[mode..mode + 1])
    }

    /**
     * 向服务器发送 FTP NLST 命令，接收回复并返回回复代码。
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func nlst() {
        return sendCommand(FTPCmd.NLST)
    }

    /**
     * 向服务器发送 FTP NLST 命令，接收回复并返回回复代码。
     *
     * @param pathname 要列出的路径名，可以为 None ，在这种情况下，命令将不带参数发送。
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func nlst(pathname: ?String) {
        return sendCommand(FTPCmd.NLST, pathname)
    }

    /**
     * 向服务器发送 FTP NOOP 命令，接收回复并返回回复代码。
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func noop() {
        return sendCommand(FTPCmd.NOOP)
    }

    /**
     * 向服务器发送 FTP PASS 命令，接收回复并返回回复代码。
     *
     * @param password 被登录用户的明文密码
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func pass(password: String) {
        return sendCommand(FTPCmd.PASS, password)
    }

    /**
     * 发送 FTP PASV 命令到服务器，接收回复并返回回复代码。
     *
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func pasv() {
        return sendCommand(FTPCmd.PASV)
    }

    /**
     * 发送 FTP PORT 命令到服务器，接收回复并返回回复代码。
     *
     * @param address 使用的套接字地址
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func port(address: SocketAddress) {
        let h = address.hostAddress.replace(".", ",")
        let hp = address.port >> 8
        let lp = address.port & 0xff
        return sendCommand(
            FTPCmd.PORT,
            "${h},${hp},${lp}"
        )
    }

    /**
     * 发送 FTP PWD 命令到服务器，接收回复并返回回复代码。
     *
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func pwd() {
        return sendCommand(FTPCmd.PWD)
    }

    /**
     * 发送 FTP QUIT 命令到服务器，接收回复并返回回复代码。
     *
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func quit() {
        return sendCommand(FTPCmd.QUIT)
    }

    /**
     * 发送 FTP REIN 命令到服务器，接收回复并返回回复代码。
     *
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func rein() {
        return sendCommand(FTPCmd.REIN)
    }

    /**
     * 发送 FTP REST 命令到服务器，接收回复并返回回复代码。
     *
     * @param marker 重新开始传输的标记
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func rest(marker: String) {
        return sendCommand(FTPCmd.REST, marker)
    }

    /**
     * 发送 FTP RETR 命令到服务器，接收回复并返回回复代码。
     *
     * @param pathname 要检索的文件的路径名
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func retr(pathname: ?String) {
        return sendCommand(FTPCmd.RETR, pathname)
    }

    /**
     * 发送 FTP RMD 命令到服务器，接收回复并返回回复代码。
     *
     * @param pathname 要删除的目录的路径名
     * @return 从服务器接收到的回复代码
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确S
     */
    public func rmd(pathname: ?String) {
        return sendCommand(FTPCmd.RMD, pathname)
    }

    /**
     * 发送 FTP RNFR 命令到服务器，接收回复并返回回复代码。
     *
     * @param pathname 要重命名的路径名
     * @return 从服务器接收到的回复代码
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func rnfr(pathname: ?String) {
        return sendCommand(FTPCmd.RNFR, pathname)
    }

    /**
     * 向服务器发送 FTP RNTO 命令，接收回复并返回回复代码。
     *
     * @param pathname 要重命名为的路径名
     * @return 从服务器接收到的回复代码
     *
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func rnto(pathname: ?String) {
        return sendCommand(FTPCmd.RNTO, pathname)
    }

    /**
     * 向服务器发送 FTP SITE 命令，接收回复并返回回复代码。
     *
     * @param parameters 要发送的站点参数
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func site(parameters: String) {
        return sendCommand(FTPCmd.SITE, parameters)
    }

    /**
     * 向服务器发送 FTP SIZE 命令，接收回复，并返回回复代码。
     *
     * @param parameters 要发送的站点参数
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func size(parameters: String) {
        return sendCommand(FTPCmd.SIZE, parameters)
    }

    /**
     * 向服务器发送 FTP SMNT 命令，接收回复，并返回回复代码。
     *
     * @param parameters 目录名称
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func smnt(dir: String) {
        return sendCommand(FTPCmd.SMNT, dir)
    }

    /**
     * 向服务器发送 FTP STAT 命令，接收回复，并返回回复代码。
     *
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func stat() {
        return sendCommand(FTPCmd.STAT)
    }

    /**
     * 向服务器发送 FTP STAT 命令，接收回复，并返回回复代码。
     *
     * @param pathname 要列出的路径名
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func stat(pathname: ?String) {
        return sendCommand(FTPCmd.STAT, pathname)
    }

    /**
     * 向服务器发送 FTP STOR 命令，接收回复并返回回复代码。
     *
     * @param pathname 在远程端存储文件时使用的路径名
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func stor(pathname: ?String) {
        return sendCommand(FTPCmd.STOR, pathname)
    }

    /**
     * 向服务器发送 FTP STOU 命令，接收回复并返回回复代码。
     *
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func stou() {
        return sendCommand(FTPCmd.STOU)
    }

    /**
     * 向服务器发送 FTP STOU 命令，接收回复并返回回复代码。
     *
     * @param pathname 服务器上存储文件的基本路径，可以为 None ，有些FTP服务器需要这个。
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func stou(pathname: ?String) {
        return sendCommand(FTPCmd.STOU, pathname)
    }

    /**
     * 向服务器发送 FTP STRU 命令，接收回复并返回回复代码。
     *
     * @param structure 文件的结构（_STRUCTURE常量之一）
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func stru(structure: Int64) {
        return sendCommand(FTPCmd.STRU, modes[structure..structure + 1])
    }

    /**
     * 向服务器发送 FTP SYST 命令，接收回复并返回回复代码。
     *
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func syst() {
        return sendCommand(FTPCmd.SYST)
    }

    /**
     * 发送 FTP TYPE 命令到服务器，接收回复并返回回复代码。
     *
     * @param fileType 文件类型（ _FILE_TYPE 常量之一）。
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func `type`(fileType: Int64) {
        return sendCommand(FTPCmd.TYPE, modes[fileType..fileType + 1])
    }

    /**
     * 发送 FTP TYPE 命令以将文本文件发送到服务器，接收回复并返回回复代码。
     *
     * @param fileType        文件类型（ _FILE_TYPE 常量之一）。
     * @param formatOrByteSize 文件格式（ _FORMAT 常量之一）。在文件类型为 LOCAL_FILE_TYPE 的情况下，表示为字节大小。
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func `type`(fileType: Int64, formatOrByteSize: Int64) {
        let arg = StringBuilder()

        arg.append(modes[fileType])
        arg.append(' ')
        if (fileType == LOCAL_FILE_TYPE) {
            arg.append(formatOrByteSize)
        } else {
            arg.append(modes[formatOrByteSize])
        }

        return sendCommand(FTPCmd.TYPE, arg.toString())
    }

    /**
     * 发送 FTP USER 命令到服务器，接收回复并返回回复代码。
     *
     * @param user 要登录的用户
     * @return 从服务器接收到的回复代码
     * @throws FTPConnectionClosedException 如果 FTP 服务器由于客户端空闲或其他原因导致发送 FTP 回复代码421而过早关闭连接
     * @throws MalformedServerReplyException 解析响应码时发生错误或回复文本格式不正确
     */
    public func user(user: String) {
        return sendCommand(FTPCmd.USER, user)
    }
}
