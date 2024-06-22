package hnu.commons.net.pop3

import hnu.commons.net.MalformedServerReplyException
import hnu.commons.net.SocketClient
import hnu.commons.net.io.CRLFLineReader
import hnu.commons.net.util.NetConstants
import hnu.commons.net.ProtocolCommandListener
from std import collection.ArrayList
from std import io.*
from std import socket.StreamingSocket

/**
 * The POP3 class is not meant to be used by itself and is provided only so that you may easily implement your own POP3 client if you so desire. If you have no
 * need to perform your own implementation, you should use {@link org.apache.commons.net.pop3.POP3Client}.
 * <p>
 * Rather than list it separately for each method, we mention here that every method communicating with the server and throwing an IOException can also throw a
 * {@link org.apache.commons.net.MalformedServerReplyException} , which is a subclass of IOException. A MalformedServerReplyException will be thrown when the
 * reply received from the server deviates enough from the protocol specification that it cannot be interpreted in a useful manner despite attempts to be as
 * lenient as possible.
 *
 *
 * @see POP3Client
 * @see org.apache.commons.net.MalformedServerReplyException
 */

public open class POP3 <: SocketClient {
    /** The default POP3 port. Set to 110 according to RFC 1288. */
    public static let DEFAULT_PORT: UInt16 = 110
    /**
     * A constant representing the state where the client is not yet connected to a POP3 server.
     */
    public static let DISCONNECTED_STATE: Int64 = -1
    /** A constant representing the POP3 authorization state. */
    public static let AUTHORIZATION_STATE: Int64 = 0
    /** A constant representing the POP3 transaction state. */
    public static let TRANSACTION_STATE: Int64 = 1
    /** A constant representing the POP3 update state. */
    public static let UPDATE_STATE: Int64 = 2

    static let OK: String = "+OK"
    // The reply indicating intermediate response to a command.
    static let OK_INT: String = "+ "
    static let ERROR: String = "-ERR"

    // We have to ensure that the protocol communication is in ASCII,
    // but we use ISO-8859-1 just in case 8-bit characters cross
    // the wire.

    // static final Charset DEFAULT_ENCODING = StandardCharsets.ISO_8859_1;
    static let DEFAULT_ENCODING: StringEncoding = UTF8

    private var popState: Int64

    var writer: ?StringWriter<StreamingSocket>
    var reader: ?StringReader<StreamingSocket>

    var replyCode: ?Int64
    var lastReplyLine: ?String
    var replyLines: ArrayList<String>

    /**
     * The default POP3Client constructor. Initializes the state to <code>DISCONNECTED_STATE</code>.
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
     * Performs connection initialization and sets state to <code> AUTHORIZATION_STATE </code>.
     */
    protected open override func _connectAction_(): Unit {
        super._connectAction_()
        reader = StringReader(_socket_.getOrThrow())
        writer = StringWriter(_socket_.getOrThrow(), encoding: DEFAULT_ENCODING)
        getReply()
        setState(AUTHORIZATION_STATE)
    }

    /**
     * Disconnects the client from the server, and sets the state to <code> DISCONNECTED_STATE </code>. The reply text information from the last issued command
     * is voided to allow garbage collection of the memory used to store that information.
     *
     * @throws IOException If there is an error in disconnecting.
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
     * Retrieves the additional lines of a multi-line server reply.
     *
     * @throws IOException on error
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
     * Provide command support to super-class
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
     * Returns the reply to the last command sent to the server. The value is a single string containing all the reply lines including newlines. If the reply is
     * a single line, but its format ndicates it should be a multiline reply, then you must call {@link #getAdditionalReply getAdditionalReply() } to fetch the
     * rest of the reply, and then call <code>getReplyString</code> again. You only have to worry about this if you are implementing your own client using the
     * {@link #sendCommand sendCommand } methods.
     *
     * @return The last server response.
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
     * Returns an array of lines received as a reply to the last command sent to the server. The lines have end of lines truncated. If the reply is a single
     * line, but its format ndicates it should be a multiline reply, then you must call {@link #getAdditionalReply getAdditionalReply() } to fetch the rest of
     * the reply, and then call <code>getReplyStrings</code> again. You only have to worry about this if you are implementing your own client using the
     * {@link #sendCommand sendCommand } methods.
     *
     * @return The last server response.
     */
    public func getReplyStrings(): Array<String> {
        return replyLines.toArray()
    }

    /**
     * Returns the current POP3 client state.
     *
     * @return The current POP3 client state.
     */
    public func getState(): Int64 {
        return popState
    }

    /**
     * Removes a ProtocolCommandListener.
     *
     * Delegates this incorrectly named method - removeProtocolCommandistener (note the missing "L")- to the correct method
     * {@link SocketClient#removeProtocolCommandListener}
     *
     * @param listener The ProtocolCommandListener to remove
     */
    public func removeProtocolCommandistener(listener: ProtocolCommandListener): Unit {
        removeProtocolCommandListener(listener)
    }

    /**
     * Sends a command with no arguments to the server and returns the reply code.
     *
     * @param command The POP3 command to send (one of the POP3Command constants).
     * @return The server reply code (either {@code POP3Reply.OK}, {@code POP3Reply.ERROR} or {@code POP3Reply.OK_INT}).
     * @throws IOException on error
     */
    public func sendCommand(command: Int64): Int64 {
        return sendCommand(POP3Command.commands[command], None)
    }

    /**
     * Sends a command an arguments to the server and returns the reply code.
     *
     * @param command The POP3 command to send (one of the POP3Command constants).
     * @param args    The command arguments.
     * @return The server reply code (either {@code POP3Reply.OK}, {@code POP3Reply.ERROR} or {@code POP3Reply.OK_INT}).
     * @throws IOException on error
     */
    public func sendCommand(command: Int64, args: ?String): Int64 {
        return sendCommand(POP3Command.commands[command], args.getOrThrow())
    }

    /**
     * Sends a command with no arguments to the server and returns the reply code.
     *
     * @param command The POP3 command to send.
     * @return The server reply code (either {@code POP3Reply.OK}, {@code POP3Reply.ERROR} or {@code POP3Reply.OK_INT}).
     * @throws IOException on error
     */
    public func sendCommand(command: String): Int64 {
        return sendCommand(command, None)
    }

    /**
     * Sends a command an arguments to the server and returns the reply code.
     *
     * @param command The POP3 command to send.
     * @param args    The command arguments.
     * @return The server reply code (either {@code POP3Reply.OK}, {@code POP3Reply.ERROR} or {@code POP3Reply.OK_INT}).
     * @throws IOException on error
     */
    public func sendCommand(command: String, args: ?String): Int64 {
        if (writer.isNone()) {
            throw IllegalStateException("Socket is not connected")
        }
        let __commandBuffer = StringBuilder()
        __commandBuffer.append(command)

        if (!args.getOrThrow().isEmpty()) {
            __commandBuffer.append(' ')
            __commandBuffer.append(args.getOrThrow())
        }
        __commandBuffer.append(SocketClient.NETASCII_EOL)

        let message: String = __commandBuffer.toString()
        writer.getOrThrow().write(message)
        writer.getOrThrow().flush()

        fireCommandSent(command, message)

        getReply()
        return replyCode.getOrThrow()
    }

    /**
     * Sets the internal POP3 state.
     *
     * @param state the new state. This must be one of the <code>_STATE</code> constants.
     */
    public func setState(state: Int64):Unit {
        popState = state
    }
}
