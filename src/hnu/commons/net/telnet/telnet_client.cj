package hnu.commons.net.telnet

from std import io.*
import hnu.commons.net.util.EventListener

/**
 * The TelnetClient class implements the simple network virtual terminal (NVT) for the Telnet protocol according to RFC 854. It does not implement any of the
 * extra Telnet options because it is meant to be used within a Java program providing automated access to Telnet accessible resources.
 * <p>
 * The class can be used by first connecting to a server using the SocketClient {@link org.apache.commons.net.SocketClient#connect connect} method. Then an
 * InputStream and OutputStream for sending and receiving data over the Telnet connection can be obtained by using the {@link #getInputStream getInputStream() }
 * and {@link #getOutputStream getOutputStream() } methods. When you finish using the streams, you must call {@link #disconnect disconnect } rather than simply
 * closing the streams.
 * </p>
 */
public class TelnetClient <: Telnet {
    private static let DEFAULT_MAX_SUBNEGOTIATION_LENGTH = 512;

    var maxSubnegotiationLength: Int64
    private var input: ?InputStream
    private var output: ?OutputStream
    protected var readerThread = true
    private var inputListener: ?TelnetInputListener = None

    /**
     * Default TelnetClient constructor, sets terminal-type {@code VT100}.
     */
    public init() {
        this("VT100", DEFAULT_MAX_SUBNEGOTIATION_LENGTH)
    }

    /**
     * Construct an instance with the specified max subnegotiation length and the default terminal-type {@code VT100}
     *
     * @param maxSubnegotiationLength the size of the subnegotiation buffer
     */
    public init(maxSubnegotiationLength: Int64) {
        this("VT100", maxSubnegotiationLength)
    }

    /**
     * Construct an instance with the specified terminal type.
     *
     * @param termtype the terminal type to use, e.g. {@code VT100}
     */
    public init(termtype: String) {
        this(termtype, DEFAULT_MAX_SUBNEGOTIATION_LENGTH);
    }

    /**
     * Construct an instance with the specified terminal type and max subnegotiation length
     *
     * @param termtype                the terminal type to use, e.g. {@code VT100}
     * @param maxSubnegotiationLength the size of the subnegotiation buffer
     */
    public init(termtype: String, maxSubnegotiationLength: Int64) {
        /* TERMINAL-TYPE option (start) */
        super(termtype);
        /* TERMINAL-TYPE option (end) */
        this.input = None
        this.output = None
        this.maxSubnegotiationLength = maxSubnegotiationLength
    }

    /**
     * Handles special connection requirements.
     *
     * @throws IOException If an error occurs during connection setup.
     */
    protected override func _connectAction_(): Unit {
        super._connectAction_()
        let tmp = TelnetInputStream(_input_.getOrThrow(), this, readerThread)
        if (readerThread) {
            tmp.start()
        }
        // __input CANNOT refer to the TelnetInputStream. We run into
        // blocking problems when some classes use TelnetInputStream, so
        // we wrap it with a BufferedInputStream which we know is safe.
        // This blocking behavior requires further investigation, but right
        // now it looks like classes like InputStreamReader are not implemented
        // in a safe manner.
        input = BufferedInputStream(tmp)
        output = TelnetOutputStream(this)
    }

    /**
     * Registers a new TelnetOptionHandler for this telnet client to use.
     *
     * @param opthand - option handler to be registered.
     *
     * @throws InvalidTelnetOptionException on error
     * @throws IOException                  on error
     */
    public override func addOptionHandler(opthand: TelnetOptionHandler): Unit {
        super.addOptionHandler(opthand)
    }
    /* open TelnetOptionHandler functionality (end) */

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
     * Unregisters a TelnetOptionHandler.
     *
     * @param optcode - Code of the option to be unregistered.
     *
     * @throws InvalidTelnetOptionException on error
     * @throws IOException                  on error
     */
    public override func deleteOptionHandler(optcode: Int64): Unit {
        super.deleteOptionHandler(optcode)
    }

    /**
     * Disconnects the telnet session, closing the input and output streams as well as the socket. If you have references to the input and output streams of the
     * telnet connection, you should not close them yourself, but rather call disconnect to properly close the connection.
     */
    public override func disconnect() {
        try {
            if (input.isSome()) {
                (input.getOrThrow() as Resource)?.close()
            }
            if (output.isSome()) {
                (output.getOrThrow() as Resource)?.close()
            }
        } finally { // NET-594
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
     * Returns the telnet connection input stream. You should not close the stream when you finish with it. Rather, you should call {@link #disconnect
     * disconnect }.
     *
     * @return The telnet connection input stream.
     */
    public func getInputStream(): ?InputStream {
        return input
    }

    /**
     * Returns the state of the option on the local side.
     *
     * @param option - Option to be checked.
     *
     * @return The state of the option on the local side.
     */
    public func getLocalOptionState(option: Int64): Bool {
        /* BUG (option active when not already acknowledged) (start) */
        return stateIsWill(option) && requestedWill(option)
        /* BUG (option active when not already acknowledged) (end) */
    }

    /* Code Section added for supporting AYT (start) */

    /**
     * Returns the telnet connection output stream. You should not close the stream when you finish with it. Rather, you should call {@link #disconnect
     * disconnect }.
     *
     * @return The telnet connection output stream.
     */
    public func getOutputStream(): ?OutputStream {
        return output
    }

    /**
     * Gets the status of the reader thread.
     *
     * @return true if the reader thread is enabled, false otherwise
     */
    public func getReaderThread(): Bool {
        return readerThread
    }

    /**
     * Returns the state of the option on the remote side.
     *
     * @param option - Option to be checked.
     *
     * @return The state of the option on the remote side.
     */
    public func getRemoteOptionState(option: Int64): Bool {
        /* BUG (option active when not already acknowledged) (start) */
        return stateIsDo(option) && requestedDo(option)
        /* BUG (option active when not already acknowledged) (end) */
    }
    /* open TelnetOptionHandler functionality (end) */

    /* open TelnetOptionHandler functionality (start) */

    // Notify input listener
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
     * Register a listener to be notified when new incoming data is available to be read on the {@link #getInputStream input stream}. Only one listener is
     * supported at a time.
     *
     * <p>
     * More precisely, notifications are issued whenever the number of bytes available for immediate reading (i.e., the value returned by
     * {@link InputStream#available}) transitions from zero to non-zero. Note that (in general) multiple reads may be required to empty the buffer and reset
     * this notification, because incoming bytes are being added to the internal buffer asynchronously.
     * </p>
     *
     * <p>
     * Notifications are only supported when a {@link #setReaderThread reader thread} is enabled for the connection.
     * </p>
     *
     * @param listener listener to be registered; replaces any previous
     * @since 3.0
     */
    public func registerInputListener(listener: TelnetInputListener) {
        synchronized(lock){
            this.inputListener = listener
        }
    }

    /**
     * Registers a notification handler to which will be sent notifications of received telnet option negotiation commands.
     *
     * @param notifhand - TelnetNotificationHandler to be registered
     */
    public override func registerNotifHandler(notifhand: TelnetNotificationHandler) {
        super.registerNotifHandler(notifhand)
    }

    /* Code Section added for supporting spystreams (start) */
    /**
     * Registers an OutputStream for spying what's going on in the TelnetClient session.
     *
     * @param spystream - OutputStream on which session activity will be echoed.
     */
    public func registerSpyStream(spystream: OutputStream) {
        super._registerSpyStream(spystream)
    }

    /**
     * Sends an {@code Are You There (AYT)} sequence and waits for the result.
     *
     * @param timeout - Time to wait for a response.
     *
     * @return true if AYT received a response, false otherwise.
     *
     * @throws InterruptedException     on error
     * @throws IllegalArgumentException on error
     * @throws IOException              on error
     * @since 3.10.0
     */
    public func sendAYT(timeout: Duration): Bool {
        return _sendAYT(timeout)
    }

    /* Code Section added for supporting AYT (start) */

    /**
     * Sends a command byte to the remote peer, adding the IAC prefix.
     *
     * <p>
     * This method does not wait for any response. Messages sent by the remote end can be handled by registering an approrpriate {@link TelnetOptionHandler}.
     * </p>
     *
     * @param command the code for the command
     * @throws IOException              if an I/O error occurs while writing the message
     * @throws IllegalArgumentException on error
     * @since 3.0
     */
    public func sendCommand(command: UInt8) {
        _sendCommand(command)
    }

    /**
     * Sends a protocol-specific subnegotiation message to the remote peer. {@link TelnetClient} will add the IAC SB &amp; IAC SE framing bytes; the first byte
     * in {@code message} should be the appropriate telnet option code.
     *
     * <p>
     * This method does not wait for any response. Subnegotiation messages sent by the remote end can be handled by registering an approrpriate
     * {@link TelnetOptionHandler}.
     * </p>
     *
     * @param message option code followed by subnegotiation payload
     * @throws IllegalArgumentException if {@code message} has length zero
     * @throws IOException              if an I/O error occurs while writing the message
     * @since 3.0
     */
    public func sendSubnegotiation(message: Array<Int64>) {
        if (message.size < 1) {
            throw IllegalArgumentException("zero length message")
        }
        _sendSubnegotiation(message)
    }

    /**
     * Sets the status of the reader thread.
     *
     * <p>
     * When enabled, a seaparate internal reader thread is created for new connections to read incoming data as it arrives. This results in immediate handling
     * of option negotiation, notifications, etc. (at least until the fixed-size internal buffer fills up). Otherwise, no thread is created an all negotiation
     * and option handling is deferred until a read() is performed on the {@link #getInputStream input stream}.
     * </p>
     *
     * <p>
     * The reader thread must be enabled for {@link TelnetInputListener} support.
     * </p>
     *
     * <p>
     * When this method is invoked, the reader thread status will apply to all subsequent connections; the current connection (if any) is not affected.
     * </p>
     *
     * @param flag true to enable the reader thread, false to disable
     * @see #registerInputListener
     */
    public func setReaderThread(flag: Bool) {
        readerThread = flag
    }

    /**
     * Stops spying this TelnetClient.
     *
     */
    public func stopSpyStream() {
        super._stopSpyStream()
    }
    /* Code Section added for supporting spystreams (end) */

    /**
     * Unregisters the current {@link TelnetInputListener}, if any.
     *
     * @since 3.0
     */
    public func unregisterInputListener() {
        synchronized(lock){
            this.inputListener = None
        }
    }

    /**
     * Unregisters the current notification handler.
     *
     */
    public override func unregisterNotifHandler() {
        super.unregisterNotifHandler()
    }
}
