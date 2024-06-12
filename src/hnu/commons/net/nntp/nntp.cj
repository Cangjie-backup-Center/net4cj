package hnu.commons.net.nntp

from std import io.StringReader
from std import io.StringWriter
from std import socket.StreamingSocket
from std import convert.Parsable
import hnu.commons.net.SocketClient
import hnu.commons.net.ProtocolCommandSupport
import hnu.commons.net.io.CRLFLineReader
import hnu.commons.net.MalformedServerReplyException

/**
 * The NNTP class is not meant to be used by itself and is provided only so that you may easily implement your own NNTP client if you so desire. If you have no
 * need to perform your own implementation, you should use {@link org.apache.commons.net.nntp.NNTPClient}. The NNTP class is made public to provide access to
 * various NNTP constants and to make it easier for adventurous programmers (or those with special needs) to interact with the NNTP protocol and implement their
 * own clients. A set of methods with names corresponding to the NNTP command names are provided to facilitate this interaction.
 * <p>
 * You should keep in mind that the NNTP server may choose to prematurely close a connection if the client has been idle for longer than a given time period or
 * if the server is being shutdown by the operator or some other reason. The NNTP class will detect a premature NNTP server connection closing when it receives
 * a {@link org.apache.commons.net.nntp.NNTPReply#SERVICE_DISCONTINUED NNTPReply.SERVICE_DISCONTINUED } response to a command. When that occurs, the NNTP class
 * method encountering that reply will throw an {@link org.apache.commons.net.nntp.NNTPConnectionClosedException} . <code>NNTPConectionClosedException</code> is
 * a subclass of <code> IOException </code> and therefore need not be caught separately, but if you are going to catch it separately, its catch block must
 * appear before the more general <code> IOException </code> catch block. When you encounter an
 * {@link org.apache.commons.net.nntp.NNTPConnectionClosedException} , you must disconnect the connection with {@link #disconnect disconnect() } to properly
 * clean up the system resources used by NNTP. Before disconnecting, you may check the last reply code and text with {@link #getReplyCode getReplyCode } and
 * {@link #getReplyString getReplyString }.
 * </p>
 * <p>
 * Rather than list it separately for each method, we mention here that every method communicating with the server and throwing an IOException can also throw a
 * {@link org.apache.commons.net.MalformedServerReplyException} , which is a subclass of IOException. A MalformedServerReplyException will be thrown when the
 * reply received from the server deviates enough from the protocol specification that it cannot be interpreted in a useful manner despite attempts to be as
 * lenient as possible.
 * </p>
 *
 * @see NNTPClient
 * @see NNTPConnectionClosedException
 * @see org.apache.commons.net.MalformedServerReplyException
 */
public open class NNTP <: SocketClient {
    /** The default NNTP port. Its value is 119 according to RFC 977. */
    public static let DEFAULT_PORT: UInt16 = 119

    var _isAllowedToPost: Bool = false
    private var replyCode = -1
    private var replyString = ""

    /**
     * Wraps {@link SocketClient#_input_} to communicate with server. Initialized by {@link #_connectAction_}. All server reads should be done through this
     * variable.
     */
    protected var _reader_: ?CRLFLineReader<StreamingSocket> = None

    /**
     * Wraps {@link SocketClient#_output_} to communicate with server. Initialized by {@link #_connectAction_}. All server reads should be done through this
     * variable.
     */
    protected var _writer_: ?StringWriter<StreamingSocket> = None

    /**
     * A ProtocolCommandSupport object used to manage the registering of ProtocolCommandListeners and te firing of ProtocolCommandEvents.
     */
    protected var _commandSupport_: ?ProtocolCommandSupport = None

    /**
     * The default NNTP constructor. Sets the default port to <code>DEFAULT_PORT</code> and initializes internal data structures for saving NNTP reply
     * information.
     */
    public NNTP() {
        _defaultPort_ = DEFAULT_PORT
    }

    /**
     * Initiates control connections and gets initial reply, determining if the client is allowed to post to the server. Initializes {@link #_reader_} and
     * {@link #_writer_} to wrap {@link SocketClient#_input_} and {@link SocketClient#_output_}.
     */
    protected override func _connectAction_() {
        super._connectAction_()
        _reader_ = CRLFLineReader(StringReader(_socket_.getOrThrow()))
        _writer_ = StringWriter(_socket_.getOrThrow())
        getReply()

        _isAllowedToPost = replyCode == NNTPReply.SERVER_READY_POSTING_ALLOWED
    }

    /**
     * A convenience method to send the NNTP ARTICLE command to the server, receive the initial reply, and return the reply code.
     *
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func article() {
        return sendCommand(NNTPCommand.ARTICLE)
    }

    /**
     * A convenience method to send the NNTP ARTICLE command to the server, receive the initial reply, and return the reply code.
     *
     * @param articleNumber The number of the article to request from the currently selected newsgroup.
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func article(articleNumber: Int64) {
        return sendCommand(NNTPCommand.ARTICLE, articleNumber.toString())
    }

    /**
     * A convenience method to send the NNTP ARTICLE command to the server, receive the initial reply, and return the reply code.
     *
     * @param messageId The message identifier of the requested article, including the encapsulating &lt; and &gt; characters.
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func article(messageId: String) {
        return sendCommand(NNTPCommand.ARTICLE, messageId)
    }

    /**
     * A convenience method to send the AUTHINFO PASS command to the server, receive the reply, and return the reply code. If this step is required, it should
     * immediately follow the AUTHINFO USER command (See RFC 2980)
     *
     * @param password a valid password.
     * @return The reply code received from the server. The server should return a 281 or 502 for this command.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func authinfoPass(password: String) {
        let passParameter = "PASS " + password
        return sendCommand(NNTPCommand.AUTHINFO, passParameter)
    }

    /**
     * A convenience method to send the AUTHINFO USER command to the server, receive the reply, and return the reply code. (See RFC 2980)
     *
     * @param user A valid user name.
     * @return The reply code received from the server. The server should return a 381 or 281 for this command.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func authinfoUser(user: String) {
        let userParameter = "USER " + user
        return sendCommand(NNTPCommand.AUTHINFO, userParameter)
    }

    /**
     * A convenience method to send the NNTP BODY command to the server, receive the initial reply, and return the reply code.
     *
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func body() {
        return sendCommand(NNTPCommand.BODY)
    }

    /**
     * A convenience method to send the NNTP BODY command to the server, receive the initial reply, and return the reply code.
     *
     * @param articleNumber The number of the article to request from the currently selected newsgroup.
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func body(articleNumber: Int64) {
        return sendCommand(NNTPCommand.BODY, articleNumber.toString())
    }

    /**
     * A convenience method to send the NNTP BODY command to the server, receive the initial reply, and return the reply code.
     *
     * @param messageId The message identifier of the requested article, including the encapsulating &lt; and &gt; characters.
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func body(messageId: String) {
        return sendCommand(NNTPCommand.BODY, messageId)
    }

    /**
     * Closes the connection to the NNTP server and sets to null some internal data so that the memory may be reclaimed by the garbage collector. The reply text
     * and code information from the last command is voided so that the memory it used may be reclaimed.
     *
     * @throws IOException If an error occurs while disconnecting.
     */
    public override func disconnect() {
        super.disconnect()
        _reader_ = None
        _writer_ = None
        replyString = ""
        _isAllowedToPost = false
    }

    /**
     * Provide command support to super-class
     */
    protected override func getCommandSupport() {
        return _commandSupport_
    }

    /**
     * Fetches a reply from the NNTP server and returns the integer reply code. After calling this method, the actual reply text can be accessed from
     * {@link #getReplyString getReplyString }. Only use this method if you are implementing your own NNTP client or if you need to fetch a secondary response
     * from the NNTP server.
     *
     * @return The integer value of the reply code of the fetched NNTP reply. in response to the command.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while receiving the server reply.
     */
    public func getReply(): Int64 {
        if (let Some(line) <- _reader_.getOrThrow().readln()) {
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
     * Returns the integer value of the reply code of the last NNTP reply. You will usually only use this method after you connect to the NNTP server to check
     * that the connection was successful since <code> connect </code> is of type void.
     *
     * @return The integer value of the reply code of the last NNTP reply.
     */
    public func getReplyCode() {
        return replyCode
    }

    /**
     * Returns the entire text of the last NNTP server response exactly as it was received, not including the end of line marker.
     *
     * @return The entire text from the last NNTP response as a String.
     */
    public func getReplyString() {
        return replyString
    }

    /**
     * A convenience method to send the NNTP GROUP command to the server, receive the reply, and return the reply code.
     *
     * @param newsgroup The name of the newsgroup to select.
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func group(newsgroup: String) {
        return sendCommand(NNTPCommand.GROUP, newsgroup)
    }

    /**
     * A convenience method to send the NNTP HEAD command to the server, receive the initial reply, and return the reply code.
     *
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func head() {
        return sendCommand(NNTPCommand.HEAD)
    }

    /**
     * A convenience method to send the NNTP HEAD command to the server, receive the initial reply, and return the reply code.
     *
     * @param articleNumber The number of the article to request from the currently selected newsgroup.
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func head(articleNumber: Int64) {
        return sendCommand(NNTPCommand.HEAD, articleNumber.toString())
    }

    /**
     * A convenience method to send the NNTP HEAD command to the server, receive the initial reply, and return the reply code.
     *
     * @param messageId The message identifier of the requested article, including the encapsulating &lt; and &gt; characters.
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func head(messageId: String) {
        return sendCommand(NNTPCommand.HEAD, messageId)
    }

    /**
     * A convenience method to send the NNTP HELP command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func help() {
        return sendCommand(NNTPCommand.HELP)
    }

    /**
     * A convenience method to send the NNTP IHAVE command to the server, receive the reply, and return the reply code.
     *
     * @param messageId The article identifier, including the encapsulating &lt; and &gt; characters.
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func ihave(messageId: String) {
        return sendCommand(NNTPCommand.IHAVE, messageId)
    }

    /**
     * Indicates whether or not the client is allowed to post articles to the server it is currently connected to.
     *
     * @return True if the client can post articles to the server, false otherwise.
     */
    public func isAllowedToPost() {
        return _isAllowedToPost
    }

    /**
     * A convenience method to send the NNTP LAST command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func last() {
        return sendCommand(NNTPCommand.LAST)
    }

    /**
     * A convenience method to send the NNTP LIST command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func list() {
        return sendCommand(NNTPCommand.LIST)
    }

    /**
     * A convenience wrapper for the extended LIST command that takes an argument, allowing us to selectively list multiple groups.
     *
     * @param wildmat A wildmat (pseudo-regex) pattern. See RFC 2980 for details.
     * @return the reply code received from the server.
     * @throws IOException if the command fails
     */
    public func listActive(wildmat: String) {
        return sendCommand(NNTPCommand.LIST, "ACTIVE ${wildmat}")
    }

    /**
     * A convenience method to send the "NEWGROUPS" command to the server, receive the reply, and return the reply code.
     *
     * @param date          The date after which to check for new groups. Date format is YYMMDD
     * @param time          The time after which to check for new groups. Time format is HHMMSS using a 24-hour clock.
     * @param GMT           True if the time is in GMT, false if local server time.
     * @param distributions Comma-separated distribution list to check for new groups. Set to null if no distributions.
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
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
     * A convenience method to send the "NEWNEWS" command to the server, receive the reply, and return the reply code.
     *
     * @param newsgroups    A comma-separated list of newsgroups to check for new news.
     * @param date          The date after which to check for new news. Date format is YYMMDD
     * @param time          The time after which to check for new news. Time format is HHMMSS using a 24-hour clock.
     * @param GMT           True if the time is in GMT, false if local server time.
     * @param distributions Comma-separated distribution list to check for new news. Set to null if no distributions.
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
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
     * A convenience method to send the NNTP NEXT command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func next() {
        return sendCommand(NNTPCommand.NEXT)
    }

    /**
     * A convenience method to send the NNTP POST command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func post() {
        return sendCommand(NNTPCommand.POST)
    }

    /**
     * A convenience method to send the NNTP QUIT command to the server, receive the reply, and return the reply code.
     *
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func quit() {
        return sendCommand(NNTPCommand.QUIT)
    }

    /**
     * Sends an NNTP command with no arguments to the server, waits for a reply and returns the numerical response code. After invocation, for more detailed
     * information, the actual reply text can be accessed by calling {@link #getReplyString getReplyString }.
     *
     * @param command The text representation of the NNTP command to send.
     * @return The integer value of the NNTP reply code returned by the server in response to the command. in response to the command.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func sendCommand(command: String) {
        return sendCommand(command, None)
    }

    /**
     * Sends an NNTP command to the server, waits for a reply and returns the numerical response code. After invocation, for more detailed information, the
     * actual reply text can be accessed by calling {@link #getReplyString getReplyString }.
     *
     * @param command The text representation of the NNTP command to send.
     * @param args    The arguments to the NNTP command. If this parameter is set to null, then the command is sent with no argument.
     * @return The integer value of the NNTP reply code returned by the server in response to the command.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func sendCommand(command: String, args: ?String) {
        let __commandBuffer = StringBuilder()
        __commandBuffer.append(command)

        if (let Some(args) <- args) {
            __commandBuffer.append(' ')
            __commandBuffer.append(args)
        }
        __commandBuffer.append(SocketClient.NETASCII_EOL)

        let message = __commandBuffer.toString()
        _writer_.getOrThrow().write(message)
        _writer_.getOrThrow().flush()
        fireCommandSent(command, message)
        return getReply()
    }

    /**
     * A convenience method to send the NNTP STAT command to the server, receive the initial reply, and return the reply code.
     *
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func stat() {
        return sendCommand(NNTPCommand.STAT)
    }

    /**
     * A convenience method to send the NNTP STAT command to the server, receive the initial reply, and return the reply code.
     *
     * @param articleNumber The number of the article to request from the currently selected newsgroup.
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func stat(articleNumber: Int64) {
        return sendCommand(NNTPCommand.STAT, articleNumber.toString())
    }

    /**
     * A convenience method to send the NNTP STAT command to the server, receive the initial reply, and return the reply code.
     *
     * @param messageId The message identifier of the requested article, including the encapsulating &lt; and &gt; characters.
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func stat(messageId: String) {
        return sendCommand(NNTPCommand.STAT, messageId)
    }

    /**
     * A convenience method to send the NNTP XHDR command to the server, receive the reply, and return the reply code.
     *
     * @param header           a String naming a header line (e.g., "subject"). See RFC-1036 for a list of valid header lines.
     * @param selectedArticles a String representation of the range of article headers required. This may be an article number, or a range of article numbers in
     *                         the form "XXXX-YYYY", where XXXX and YYYY are valid article numbers in the current group. It also may be of the form "XXX-",
     *                         meaning "return XXX and all following articles" In this revision, the last format is not possible (yet).
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func xhdr(header: String, selectedArticles: String) {
        return sendCommand(NNTPCommand.XHDR, "${header} ${selectedArticles}")
    }

    /**
     * A convenience method to send the NNTP XOVER command to the server, receive the reply, and return the reply code.
     *
     * @param selectedArticles a String representation of the range of article headers required. This may be an article number, or a range of article numbers in
     *                         the form "XXXX-YYYY", where XXXX and YYYY are valid article numbers in the current group. It also may be of the form "XXX-",
     *                         meaning "return XXX and all following articles" In this revision, the last format is not possible (yet).
     * @return The reply code received from the server.
     * @throws NNTPConnectionClosedException If the NNTP server prematurely closes the connection as a result of the client being idle or some other reason
     *                                       causing the server to send NNTP reply code 400. This exception may be caught either as an IOException or
     *                                       independently as itself.
     * @throws IOException                   If an I/O error occurs while either sending the command or receiving the server reply.
     */
    public func xover(selectedArticles: String) {
        return sendCommand(NNTPCommand.XOVER, selectedArticles)
    }
}
