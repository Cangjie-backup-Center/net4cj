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

public open class FTP <: SocketClient {
    public static let DEFAULT_PORT: UInt16 = 21
    public static let REPLY_CODE_LEN: Int64 = 3

    /**
     * A constant used to indicate the file(s) being transferred should be treated as ASCII. This is the default file type. All constants ending in
     * <code>FILE_TYPE</code> are used to indicate file types.
     */
    public static let ASCII_FILE_TYPE = 0

    /**
     * A constant used to indicate the file(s) being transferred should be treated as EBCDIC. Note however that there are several EBCDIC formats. All
     * constants ending in <code>FILE_TYPE</code> are used to indicate file types.
     */
    public static let EBCDIC_FILE_TYPE = 1

    /**
     * A constant used to indicate the file(s) being transferred should be treated as a binary image, i.e., no translations should be performed. All constants
     * ending in <code>FILE_TYPE</code> are used to indicate file types.
     */
    public static let BINARY_FILE_TYPE = 2

    /**
     * A constant used to indicate the file(s) being transferred should be treated as a local type. All constants ending in <code>FILE_TYPE</code> are used to
     * indicate file types.
     */
    public static let LOCAL_FILE_TYPE = 3

    /**
     * A constant used for text files to indicate a non-print text format. This is the default format. All constants ending in <code>TEXT_FORMAT</code> are used
     * to indicate text formatting for text transfers (both ASCII and EBCDIC).
     */
    public static let NON_PRINT_TEXT_FORMAT = 4

    /**
     * A constant used to indicate a text file contains format vertical format control characters. All constants ending in <code>TEXT_FORMAT</code> are used to
     * indicate text formatting for text transfers (both ASCII and EBCDIC).
     */
    public static let TELNET_TEXT_FORMAT = 5

    /**
     * A constant used to indicate a text file contains ASA vertical format control characters. All constants ending in <code>TEXT_FORMAT</code> are used to
     * indicate text formatting for text transfers (both ASCII and EBCDIC).
     */
    public static let CARRIAGE_CONTROL_TEXT_FORMAT = 6

    /**
     * A constant used to indicate a file is to be treated as a continuous sequence of bytes. This is the default structure. All constants ending in
     * <code>_STRUCTURE</code> are used to indicate file structure for file transfers.
     */
    public static let FILE_STRUCTURE = 7

    /**
     * A constant used to indicate a file is to be treated as a sequence of records. All constants ending in <code>_STRUCTURE</code> are used to indicate file
     * structure for file transfers.
     */
    public static let RECORD_STRUCTURE = 8

    /**
     * A constant used to indicate a file is to be treated as a set of independent indexed pages. All constants ending in <code>_STRUCTURE</code> are used to
     * indicate file structure for file transfers.
     */
    public static let PAGE_STRUCTURE = 9

    /**
     * A constant used to indicate a file is to be transferred as a stream of bytes. This is the default transfer mode. All constants ending in
     * <code>TRANSFER_MODE</code> are used to indicate file transfer modes.
     */
    public static let STREAM_TRANSFER_MODE = 10

    /**
     * A constant used to indicate a file is to be transferred as a series of blocks. All constants ending in <code>TRANSFER_MODE</code> are used to indicate
     * file transfer modes.
     */
    public static let BLOCK_TRANSFER_MODE = 11

    /**
     * A constant used to indicate a file is to be transferred as FTP compressed data. All constants ending in <code>TRANSFER_MODE</code> are used to indicate
     * file transfer modes.
     */
    public static let COMPRESSED_TRANSFER_MODE = 12

    private static let modes = "AEILNTCFRPSBC"

    protected var _replyCode: Int64
    protected var _newReplyString: Bool
    protected var _replyString: String
    protected let _replyLines: ArrayList<String>

    protected var _controlInput_: ?CRLFLineReader<InputStream>
    protected var _controlOutput_: ?StringWriter<OutputStream>

    private var _strictMultilineParsing: Bool = false
    private var _strictReplyParsing: Bool = true

    public init() {
        _replyCode = 0
        _replyString = ""
        _replyLines = ArrayList<String>()
        _newReplyString = false
        _controlInput_ = None
        _controlOutput_ = None
        _defaultPort_ = DEFAULT_PORT
    }

    public mut prop strictMultilineParsing: Bool {
        get() {
            _strictMultilineParsing
        }
        set(value) {
            _strictMultilineParsing = value
        }
    }

    public mut prop strictReplyParsing: Bool {
        get() {
            _strictReplyParsing
        }
        set(value) {
            _strictReplyParsing = value
        }
    }

    public func getReplyCode() {
        return _replyCode
    }

    public func getReplyString() {
        if (_newReplyString) {
            _replyString = String.join(_replyLines.toArray(), delimiter: SocketClient.NETASCII_EOL) + SocketClient.
                NETASCII_EOL
        }

        return _replyString
    }

    public func getReplyString(index: Int64) {
        return _replyLines.get(index)
    }
    public func getReplyStrings() {
        return _replyLines.toArray()
    }

    public func getReply(): Int64 {
        getReply(true)
    }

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

    private func buildMessage(command: String, args: ?String): String {
        if (let Some(args) <- args) {
            "${command} ${args}${SocketClient.NETASCII_EOL}"
        } else {
            "${command}${SocketClient.NETASCII_EOL}"
        }
    }

    public func sendCommand(command: String): Int64 {
        return sendCommand(command, None)
    }

    public func sendCommand(command: String, args: ?String): Int64 {
        let message = buildMessage(command, args)
        send(message)
        fireCommandSent(command, message)
        return getReply()
    }

    private func send(message: String): Unit {
        let output = _controlOutput_.getOrThrow()

        output.write(message)
        output.flush()
    }

    /**
     * Gets the reply, but don't pass it to command listeners. Used for keep-alive processing only.
     */
    protected func __getReplyNoReport(): Unit {
        getReply(false)
    }

    /**
     * Send a noop and get the reply without reporting to the command listener. Intended for use with keep-alive.
     */
    protected func __noop(): Unit {
        send(buildMessage(FTPCmd.NOOP, None))
        __getReplyNoReport() // This may time out
    }

    protected open override func _connectAction_(): Unit {
        _connectAction_(None)
    }

    protected open func _connectAction_(socketIsReader: ?InputStream): Unit {
        super._connectAction_()
        if (socketIsReader.isNone()) {
            _controlInput_ = CRLFLineReader(_socket_.getOrThrow())
        } else {
            _controlInput_ = CRLFLineReader(socketIsReader.getOrThrow())
        }
        _controlOutput_ = StringWriter<OutputStream>(_socket_.getOrThrow())
        getReply()
    }

    private func strictCheck(line: String, code: String): Bool {
        return !(line.startsWith(code) && Char(line[REPLY_CODE_LEN]) == ' ')
    }

    private func lenientCheck(line: String): Bool {
        return !(line.size > REPLY_CODE_LEN && Char(line[REPLY_CODE_LEN]) != '-' && Char(line[0]) >= '0' &&
            Char(line[0]) <= '9')
    }

    /**
     * A convenience method to send the FTP ABOR command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received from the server.
     */
    public func abor() {
        return sendCommand(FTPCmd.ABOR)
    }

    /**
     * A convenience method to send the FTP ACCT command to the server, receive the reply, and return the reply code.
     *
     * @param account The account name to access.
     * @return The reply code received from the server.
     */
    public func acct(account: String) {
        return sendCommand(FTPCmd.ACCT, account)
    }

    public func allo(bytes: Int32) {
        return sendCommand(FTPCmd.ALLO, bytes.toString())
    }

    public func allo(bytes: Int32, recordSize: Int32) {
        return sendCommand(FTPCmd.ALLO, "${bytes} R ${recordSize}")
    }
    /**
     * A convenience method to send the FTP ALLO command to the server, receive the reply, and return the reply code.
     *
     * @param bytes The number of bytes to allocate.
     * @return The reply code received from the server.
     */
    public func allo(bytes: Int64) {
        return sendCommand(FTPCmd.ALLO, bytes.toString())
    }

    /**
     * A convenience method to send the FTP ALLO command to the server, receive the reply, and return the reply code.
     *
     * @param bytes      The number of bytes to allocate.
     * @param recordSize The size of a record.
     * @return The reply code received from the server.
     */
    public func allo(bytes: Int64, recordSize: Int32) {
        return sendCommand(FTPCmd.ALLO, "${bytes} R ${recordSize}")
    }

    /**
     * A convenience method to send the FTP APPE command to the server, receive the reply, and return the reply code. Remember, it is up to you to manage the
     * data connection. If you don't need this low level of access, use {@link org.apache.commons.net.ftp.FTPClient} , which will handle all low level details
     * for you.
     *
     * @param pathname The pathname to use for the file when stored at the remote end of the transfer.
     * @return The reply code received from the server.
     */
    public func appe(pathname: ?String) {
        return sendCommand(FTPCmd.APPE, pathname)
    }

    /**
     * A convenience method to send the FTP CDUP command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received from the server.
     */
    public func cdup() {
        return sendCommand(FTPCmd.CDUP)
    }

    /**
     * A convenience method to send the FTP CWD command to the server, receive the reply, and return the reply code.
     *
     * @param directory The new working directory.
     * @return The reply code received from the server.
     */
    public func cwd(directory: String) {
        return sendCommand(FTPCmd.CWD, directory)
    }

    /**
     * A convenience method to send the FTP DELE command to the server, receive the reply, and return the reply code.
     *
     * @param pathname The pathname to delete.
     * @return The reply code received from the server.
     */
    public func dele(pathname: ?String) {
        return sendCommand(FTPCmd.DELE, pathname)
    }

    /**
     * A convenience method to send the FTP EPRT command to the server, receive the reply, and return the reply code.
     *
     * Examples:
     * <ul>
     * <li>EPRT |1|132.235.1.2|6275|</li>
     * <li>EPRT |2|1080::8:800:200C:417A|5282|</li>
     * </ul>
     *
     * @see "http://www.faqs.org/rfcs/rfc2428.html"
     *
     * @param address The address.
     * @return The reply code received from the server.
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
     * A convenience method to send the FTP EPSV command to the server, receive the reply, and return the reply code. Remember, it's up to you to interpret the
     * reply string containing the host/port information.
     *
     * @return The reply code received from the server.
     */
    public func epsv() {
        return sendCommand(FTPCmd.EPSV)
    }

    /**
     * A convenience method to send the FTP FEAT command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received by the server
     */
    public func feat() {
        return sendCommand(FTPCmd.FEAT)
    }

    /**
     * A convenience method to send the FTP HELP command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received from the server.
     */
    public func help() {
        return sendCommand(FTPCmd.HELP)
    }

    /**
     * A convenience method to send the FTP HELP command to the server, receive the reply, and return the reply code.
     *
     * @param command The command name on which to request help.
     * @return The reply code received from the server.
     */
    public func help(command: String) {
        return sendCommand(FTPCmd.HELP, command)
    }

    /**
     * A convenience method to send the FTP LIST command to the server, receive the reply, and return the reply code. Remember, it is up to you to manage the
     * data connection. If you don't need this low level of access, use {@link org.apache.commons.net.ftp.FTPClient} , which will handle all low level details
     * for you.
     *
     * @return The reply code received from the server.
     */
    public func list() {
        return sendCommand(FTPCmd.LIST)
    }

    /**
     * A convenience method to send the FTP LIST command to the server, receive the reply, and return the reply code. Remember, it is up to you to manage the
     * data connection. If you don't need this low level of access, use {@link org.apache.commons.net.ftp.FTPClient} , which will handle all low level details
     * for you.
     *
     * @param pathname The pathname to list, may be {@code null} in which case the command is sent with no parameters
     * @return The reply code received from the server.
     */
    public func list(pathname: ?String) {
        return sendCommand(FTPCmd.LIST, pathname)
    }

    /**
     * Sends the MDTM command for the given file.
     *
     * @param file name of file
     * @return the status
     **/
    public func mdtm(file: String) {
        return sendCommand(FTPCmd.MDTM, file)
    }

    /**
     * A convenience method to send the FTP MFMT command to the server, receive the reply, and return the reply code.
     *
     * @param pathname The pathname for which mtime is to be changed
     * @param timeval  Timestamp in <code>yyyyMMDDhhmmss</code> format
     * @return The reply code received from the server.
     * @see <a href="http://tools.ietf.org/html/draft-somers-ftp-mfxx-04">http://tools.ietf.org/html/draft-somers-ftp-mfxx-04</a>
     **/
    public func mfmt(pathname: ?String, timeval: String) {
        return sendCommand(FTPCmd.MFMT, timeval + " " + (pathname ?? ""))
    }

    /**
     * A convenience method to send the FTP MKD command to the server, receive the reply, and return the reply code.
     *
     * @param pathname The pathname of the new directory to create.
     * @return The reply code received from the server.
     */
    public func mkd(pathname: ?String) {
        return sendCommand(FTPCmd.MKD, pathname)
    }

    /**
     * A convenience method to send the FTP MLSD command to the server, receive the reply, and return the reply code. Remember, it is up to you to manage the
     * data connection. If you don't need this low level of access, use {@link org.apache.commons.net.ftp.FTPClient} , which will handle all low level details
     * for you.
     *
     * @return The reply code received from the server.
     */
    public func mlsd() {
        return sendCommand(FTPCmd.MLSD)
    }

    /**
     * A convenience method to send the FTP MLSD command to the server, receive the reply, and return the reply code. Remember, it is up to you to manage the
     * data connection. If you don't need this low level of access, use {@link org.apache.commons.net.ftp.FTPClient} , which will handle all low level details
     * for you.
     *
     * @param path the path to report on
     * @return The reply code received from the server, may be {@code null} in which case the command is sent with no parameters
     */
    public func mlsd(path: String) {
        return sendCommand(FTPCmd.MLSD, path)
    }

    /**
     * A convenience method to send the FTP MLST command to the server, receive the reply, and return the reply code. Remember, it is up to you to manage the
     * data connection. If you don't need this low level of access, use {@link org.apache.commons.net.ftp.FTPClient} , which will handle all low level details
     * for you.
     *
     * @return The reply code received from the server.
     */
    public func mlst() {
        return sendCommand(FTPCmd.MLST)
    }

    /**
     * A convenience method to send the FTP MLST command to the server, receive the reply, and return the reply code. Remember, it is up to you to manage the
     * data connection. If you don't need this low level of access, use {@link org.apache.commons.net.ftp.FTPClient} , which will handle all low level details
     * for you.
     *
     * @param path the path to report on
     * @return The reply code received from the server, may be {@code null} in which case the command is sent with no parameters
     */
    public func mlst(path: String) {
        return sendCommand(FTPCmd.MLST, path)
    }

    /**
     * A convenience method to send the FTP MODE command to the server, receive the reply, and return the reply code.
     *
     * @param mode The transfer mode to use (one of the <code>TRANSFER_MODE</code> constants).
     * @return The reply code received from the server.
     */
    public func mode(mode: Int64) {
        return sendCommand(FTPCmd.MODE, modes[mode..mode + 1])
    }

    /**
     * A convenience method to send the FTP NLST command to the server, receive the reply, and return the reply code. Remember, it is up to you to manage the
     * data connection. If you don't need this low level of access, use {@link org.apache.commons.net.ftp.FTPClient} , which will handle all low level details
     * for you.
     *
     * @return The reply code received from the server.
     */
    public func nlst() {
        return sendCommand(FTPCmd.NLST)
    }

    /**
     * A convenience method to send the FTP NLST command to the server, receive the reply, and return the reply code. Remember, it is up to you to manage the
     * data connection. If you don't need this low level of access, use {@link org.apache.commons.net.ftp.FTPClient} , which will handle all low level details
     * for you.
     *
     * @param pathname The pathname to list, may be {@code null} in which case the command is sent with no parameters
     * @return The reply code received from the server.
     */
    public func nlst(pathname: ?String) {
        return sendCommand(FTPCmd.NLST, pathname)
    }

    /**
     * A convenience method to send the FTP NOOP command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received from the server.
     */
    public func noop() {
        return sendCommand(FTPCmd.NOOP)
    }

    /**
     * A convenience method to send the FTP PASS command to the server, receive the reply, and return the reply code.
     *
     * @param password The plain text password of the user being logged into.
     * @return The reply code received from the server.
     */
    public func pass(password: String) {
        return sendCommand(FTPCmd.PASS, password)
    }

    /**
     * A convenience method to send the FTP PASV command to the server, receive the reply, and return the reply code. Remember, it's up to you to interpret the
     * reply string containing the host/port information.
     *
     * @return The reply code received from the server.
     */
    public func pasv() {
        return sendCommand(FTPCmd.PASV)
    }

    /**
     * A convenience method to send the FTP PORT command to the server, receive the reply, and return the reply code.
     *
     * @param address The address.
     * @return The reply code received from the server.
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
     * A convenience method to send the FTP PWD command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received from the server.
     */
    public func pwd() {
        return sendCommand(FTPCmd.PWD)
    }

    /**
     * A convenience method to send the FTP QUIT command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received from the server.
     */
    public func quit() {
        return sendCommand(FTPCmd.QUIT)
    }

    /**
     * A convenience method to send the FTP REIN command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received from the server.
     */
    public func rein() {
        return sendCommand(FTPCmd.REIN)
    }

    /**
     * A convenience method to send the FTP REST command to the server, receive the reply, and return the reply code.
     *
     * @param marker The marker at which to restart a transfer.
     * @return The reply code received from the server.
     */
    public func rest(marker: String) {
        return sendCommand(FTPCmd.REST, marker)
    }

    /**
     * A convenience method to send the FTP RETR command to the server, receive the reply, and return the reply code. Remember, it is up to you to manage the
     * data connection. If you don't need this low level of access, use {@link org.apache.commons.net.ftp.FTPClient} , which will handle all low level details
     * for you.
     *
     * @param pathname The pathname of the file to retrieve.
     * @return The reply code received from the server.
     */
    public func retr(pathname: ?String) {
        return sendCommand(FTPCmd.RETR, pathname)
    }

    /**
     * A convenience method to send the FTP RMD command to the server, receive the reply, and return the reply code.
     *
     * @param pathname The pathname of the directory to remove.
     * @return The reply code received from the server.
     */
    public func rmd(pathname: ?String) {
        return sendCommand(FTPCmd.RMD, pathname)
    }

    /**
     * A convenience method to send the FTP RNFR command to the server, receive the reply, and return the reply code.
     *
     * @param pathname The pathname to rename from.
     * @return The reply code received from the server.
     */
    public func rnfr(pathname: ?String) {
        return sendCommand(FTPCmd.RNFR, pathname)
    }

    /**
     * A convenience method to send the FTP RNTO command to the server, receive the reply, and return the reply code.
     *
     * @param pathname The pathname to rename to
     * @return The reply code received from the server.
     */
    public func rnto(pathname: ?String) {
        return sendCommand(FTPCmd.RNTO, pathname)
    }

    /**
     * A convenience method to send the FTP SITE command to the server, receive the reply, and return the reply code.
     *
     * @param parameters The site parameters to send.
     * @return The reply code received from the server.
     */
    public func site(parameters: String) {
        return sendCommand(FTPCmd.SITE, parameters)
    }

    /**
     * A convenience method to send the FTP SIZE command to the server, receive the reply, and return the reply code.
     *
     * @param parameters The site parameters to send.
     * @return The reply code received from the server.
     */
    public func size(parameters: String) {
        return sendCommand(FTPCmd.SIZE, parameters)
    }

    /**
     * A convenience method to send the FTP SMNT command to the server, receive the reply, and return the reply code.
     *
     * @param dir The directory name.
     * @return The reply code received from the server.
     */
    public func smnt(dir: String) {
        return sendCommand(FTPCmd.SMNT, dir)
    }

    /**
     * A convenience method to send the FTP STAT command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received from the server.
     */
    public func stat() {
        return sendCommand(FTPCmd.STAT)
    }

    /**
     * A convenience method to send the FTP STAT command to the server, receive the reply, and return the reply code.
     *
     * @param pathname A pathname to list.
     * @return The reply code received from the server.
     */
    public func stat(pathname: ?String) {
        return sendCommand(FTPCmd.STAT, pathname)
    }

    /**
     * A convenience method to send the FTP STOR command to the server, receive the reply, and return the reply code. Remember, it is up to you to manage the
     * data connection. If you don't need this low level of access, use {@link org.apache.commons.net.ftp.FTPClient} , which will handle all low level details
     * for you.
     *
     * @param pathname The pathname to use for the file when stored at the remote end of the transfer.
     * @return The reply code received from the server.
     */
    public func stor(pathname: ?String) {
        return sendCommand(FTPCmd.STOR, pathname)
    }

    /**
     * A convenience method to send the FTP STOU command to the server, receive the reply, and return the reply code. Remember, it is up to you to manage the
     * data connection. If you don't need this low level of access, use {@link org.apache.commons.net.ftp.FTPClient} , which will handle all low level details
     * for you.
     *
     * @return The reply code received from the server.
     */
    public func stou() {
        return sendCommand(FTPCmd.STOU)
    }

    /**
     * A convenience method to send the FTP STOU command to the server, receive the reply, and return the reply code. Remember, it is up to you to manage the
     * data connection. If you don't need this low level of access, use {@link org.apache.commons.net.ftp.FTPClient} , which will handle all low level details
     * for you.
     *
     * @param pathname The base pathname to use for the file when stored at the remote end of the transfer. Some FTP servers require this.
     * @return The reply code received from the server.
     */
    public func stou(pathname: ?String) {
        return sendCommand(FTPCmd.STOU, pathname)
    }

    /**
     * A convenience method to send the FTP STRU command to the server, receive the reply, and return the reply code.
     *
     * @param structure The structure of the file (one of the <code>_STRUCTURE</code> constants).
     * @return The reply code received from the server.
     */
    public func stru(structure: Int64) {
        return sendCommand(FTPCmd.STRU, modes[structure..structure + 1])
    }

    /**
     * A convenience method to send the FTP SYST command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received from the server.
     */
    public func syst() {
        return sendCommand(FTPCmd.SYST)
    }

    /**
     * A convenience method to send the FTP TYPE command to the server, receive the reply, and return the reply code.
     *
     * @param fileType The type of the file (one of the <code>FILE_TYPE</code> constants).
     * @return The reply code received from the server.
     */
    public func `type`(fileType: Int64) {
        return sendCommand(FTPCmd.TYPE, modes[fileType..fileType + 1])
    }

    /**
     * A convenience method to send the FTP TYPE command for text files to the server, receive the reply, and return the reply code.
     *
     * @param fileType         The type of the file (one of the <code>FILE_TYPE</code> constants).
     * @param formatOrByteSize The format of the file (one of the <code>_FORMAT</code> constants). In the case of <code>LOCAL_FILE_TYPE</code>, the byte size.
     * @return The reply code received from the server.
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
     * A convenience method to send the FTP USER command to the server, receive the reply, and return the reply code.
     *
     * @param user The user to login under.
     * @return The reply code received from the server.
     */
    public func user(user: String) {
        return sendCommand(FTPCmd.USER, user)
    }
}
