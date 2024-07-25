package hnu.commons.net.telnet

import hnu.commons.net.SocketClient
from std import io.*
from std import console.*
from std import sync.*
from std import time.*

public open class Telnet <: SocketClient {
    static let debug = false

    static let debugoptions =  false

    static let COMMAND_DO = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.DO )]

    static let COMMAND_DONT = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.DONT )]

    static let COMMAND_WILL = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.WILL )]

    static let COMMAND_WONT = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.WONT )]

    static let COMMAND_SB = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.SB )]

    static let COMMAND_SE = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.SE )]

    static let WILL_MASK = 0x01
    static let DO_MASK = 0x02
    static let REQUESTED_WILL_MASK = 0x04
    static let REQUESTED_DO_MASK = 0x08

    /* public */
    static let DEFAULT_PORT: UInt16 = 23

    /* TERMINAL-TYPE option (start) */
    /**
     * Terminal type option
     */
    protected static let TERMINAL_TYPE = 24
    /**
     * Send (for subnegotiation)
     */
    protected static let TERMINAL_TYPE_SEND = 1
    /**
     * Is (for subnegotiation)
     */
    protected static let TERMINAL_TYPE_IS = 0

    /**
     * Is sequence (for subnegotiation)
     */
    static let COMMAND_IS = [ UInt8( TERMINAL_TYPE ), UInt8( TERMINAL_TYPE_IS )]

    /* Code Section added for supporting AYT (start) */
    /**
     * AYT sequence
     */
    static let COMMAND_AYT = [ UInt8( TelnetCommand.IAC ), UInt8( TelnetCommand.AYT )]

    private var doResponse: Array<Int64>

    private var willResponse: Array<Int64>

    private var options: Array<Int64>

    protected var _input_: ?InputStream

    protected var _output_: ?OutputStream

    protected let lock = ReentrantMutex()
    /**
     * Terminal type
     */
    private var terminalType: String
    /* TERMINAL-TYPE option (end) */

    /* open TelnetOptionHandler functionality (end) */

    /* open TelnetOptionHandler functionality (start) */
    /**
     * Array of option handlers
     */
    private var optionHandlers: Array<?TelnetOptionHandler>

    /**
     * monitor to wait for AYT
     */
    private var aytMonitor = Monitor()

    /**
     * flag for AYT
     */
    // volatile
    private var aytFlag = true
    /* Code Section added for supporting AYT (end) */

    /**
     * The stream on which to spy
     */
     // volatile
    private var spyStream: ?OutputStream

    /**
     * The notification handler
     */
    private var notifhand: ?TelnetNotificationHandler

    /**
     * Empty Constructor
     */
    public init() {
        _defaultPort_ = DEFAULT_PORT
        doResponse = Array<Int64>(TelnetOption.MAX_OPTION_VALUE + 1, item: 0)
        willResponse = Array<Int64>(TelnetOption.MAX_OPTION_VALUE + 1, item: 0)
        options = Array<Int64>(TelnetOption.MAX_OPTION_VALUE + 1, item: 0)
        optionHandlers = Array<?TelnetOptionHandler>(TelnetOption.MAX_OPTION_VALUE + 1, item: None)
        notifhand = None
        spyStream = None
        terminalType = ""
        _input_ = None
        _output_ = None
    }

    /* TERMINAL-TYPE option (start) */
    /**
     * This constructor lets you specify the terminal type.
     *
     * @param termtype - terminal type to be negotiated (ej. VT100)
     */
    public init(termtype: String) {
        _defaultPort_ = DEFAULT_PORT
        doResponse = Array<Int64>(TelnetOption.MAX_OPTION_VALUE + 1, item: 0)
        willResponse = Array<Int64>(TelnetOption.MAX_OPTION_VALUE + 1, item: 0)
        options = Array<Int64>(TelnetOption.MAX_OPTION_VALUE + 1, item: 0)
        terminalType = termtype
        optionHandlers = Array<?TelnetOptionHandler>(TelnetOption.MAX_OPTION_VALUE + 1, item: None)
        notifhand = None
        spyStream = None
        _input_ = None
        _output_ = None
    }
    /* TERMINAL-TYPE option (end) */

    /**
     * Called upon connection.
     *
     * @throws IOException - Exception in I/O.
     */
    protected override open func _connectAction_(): Unit {
        /* (start). BUGFIX: clean the option info for each connection */
        for (ii in 0..TelnetOption.MAX_OPTION_VALUE + 1) {
            doResponse[ii] = 0
            willResponse[ii] = 0
            options[ii] = 0
            if (optionHandlers[ii].isSome()) {
                optionHandlers[ii].getOrThrow().setDo(false)
                optionHandlers[ii].getOrThrow().setWill(false)
            }
        }
        /* (end). BUGFIX: clean the option info for each connection */

        super._connectAction_()
        _input_ = BufferedInputStream(_socket_.getOrThrow())
        _output_ = BufferedOutputStream(_socket_.getOrThrow())

        /* open TelnetOptionHandler functionality (start) */
        for (ii in 0..TelnetOption.MAX_OPTION_VALUE + 1) {
            if (optionHandlers[ii].isSome()) {
                if (optionHandlers[ii].getOrThrow().getInitLocal()) {
                    requestWill(optionHandlers[ii].getOrThrow().getOptionCode())
                }

                if (optionHandlers[ii].getOrThrow().getInitRemote()) {
                    requestDo(optionHandlers[ii].getOrThrow().getOptionCode())
                }
            }
        }
        /* open TelnetOptionHandler functionality (end) */
    }

    /* Code Section added for supporting spystreams (start) */
    /**
     * Registers an OutputStream for spying what's going on in the Telnet session.
     *
     * @param spystream - OutputStream on which session activity will be echoed.
     */
    func _registerSpyStream(spystream: OutputStream): Unit {
        spyStream = spystream
    }

    /* Code Section added for supporting AYT (start) */
    /**
     * Sends an {@code Are You There (AYT)} sequence and waits for the result.
     *
     * @param timeout - Time to wait for a response.
     * @throws IOException              - Exception in I/O.
     * @throws IllegalArgumentException - Illegal argument
     * @throws InterruptedException     - Interrupted during wait.
     * @return true if AYT received a response, false otherwise
     **/
    func _sendAYT(_timeout: Duration): Bool {
        var retValue = false
        synchronized (aytMonitor) {
            synchronized (lock) {
                aytFlag = false;
                _output_.getOrThrow().write(COMMAND_AYT)
                _output_.getOrThrow().flush()
            }
            aytMonitor.wait(timeout: _timeout)
            if (!aytFlag) {
                aytFlag = true;
            } else {
                retValue = true;
            }
        }

        return retValue;
    }
    /* Code Section added for supporting AYT (end) */

    /**
     * Sends a command, automatically adds IAC prefix and flushes the output.
     *
     * @param cmd - command data to be sent
     * @throws IOException - Exception in I/O.
     * @since 3.0
     */
    func _sendCommand(cmd: Byte): Unit {
        synchronized(lock){
            _output_.getOrThrow().write(UInt8(TelnetCommand.IAC))
            _output_.getOrThrow().write(cmd)
            _output_.getOrThrow().flush()
        }
    }

    /* open TelnetOptionHandler functionality (start) */
    /**
     * Manages subnegotiation for Terminal Type.
     *
     * @param subn - subnegotiation data to be sent
     * @throws IOException - Exception in I/O.
     **/
    func _sendSubnegotiation(subn: Array<Int64>): Unit {
        synchronized(lock){
            if (debug) {
                Console.stdErr.writeln("SEND SUBNEGOTIATION: ")
                if (!subn.isEmpty()) {
                    Console.stdErr.writeln(subn.toString())
                }
            }
            if (!subn.isEmpty()) {
                _output_.getOrThrow().write(COMMAND_SB);
                // Note _output_ is buffered, so might as well simplify by writing single bytes
                for (element in subn) {
                    let b = UInt8(element)
                    if (b == UInt8(TelnetCommand.IAC)) { // cast is necessary because IAC is outside the signed byte range
                        _output_.getOrThrow().write(b) // double any IAC bytes
                    }
                    _output_.getOrThrow().write(b)
                }
                _output_.getOrThrow().write(COMMAND_SE)

                /* Code Section added for sending the negotiation ASAP (start) */
                _output_.getOrThrow().flush()
                /* Code Section added for sending the negotiation ASAP (end) */
            }
        }
    }
    /* open TelnetOptionHandler functionality (end) */

    /**
     * Stops spying this Telnet.
     *
     */
    func _stopSpyStream(): Unit{
        spyStream = None
    }

    /**
     * Registers a new TelnetOptionHandler for this telnet to use.
     *
     * @param opthand - option handler to be registered.
     * @throws InvalidTelnetOptionException - The option code is invalid.
     * @throws IOException                  on error
     **/
    public open func addOptionHandler(opthand: TelnetOptionHandler): Unit {
        let optcode = opthand.getOptionCode()
        if (!TelnetOption.isValidOption(optcode)) {
            throw InvalidTelnetOptionException("Invalid Option Code", optcode)
        }
        if (optionHandlers[optcode].isSome()) {
            throw InvalidTelnetOptionException("Already registered option", optcode)
        }
        optionHandlers[optcode] = opthand;
        if (isConnected()) {
            if (opthand.getInitLocal()) {
                requestWill(optcode)
            }

            if (opthand.getInitRemote()) {
                requestDo(optcode)
            }
        }
    }

    /**
     * Unregisters a TelnetOptionHandler.
     *
     * @param optcode - Code of the option to be unregistered.
     * @throws InvalidTelnetOptionException - The option code is invalid.
     * @throws IOException                  on error
     **/
    public open func deleteOptionHandler(optcode: Int64): Unit {
        if (!TelnetOption.isValidOption(optcode)) {
            throw InvalidTelnetOptionException("Invalid Option Code", optcode)
        }
        if (optionHandlers[optcode].isNone()) {
            throw InvalidTelnetOptionException("Unregistered option", optcode)
        }
        let opthand = optionHandlers[optcode].getOrThrow()
        optionHandlers[optcode] = None

        if (opthand.getWill()) {
            requestWont(optcode)
        }

        if (opthand.getDo()) {
            requestDont(optcode)
        }
    }
    /* open TelnetOptionHandler functionality (end) */

    /* Code Section added for supporting AYT (start) */
    /**
     * Processes the response of an AYT
     */
    func processAYTResponse(): Unit {
        synchronized(lock){
            if (!aytFlag) {
                synchronized(aytMonitor) {
                    aytFlag = true
                    aytMonitor.notifyAll()
                }
            }
        }
    }
    /* Code Section added for supporting AYT (end) */

    /**
     * Processes a COMMAND.
     *
     * @param command - option code to be set.
     **/
    func processCommand(command: Int64): Unit {
        if (debugoptions) {
            Console.stdErr.writeln("RECEIVED COMMAND: " + command.toString())
        }

        if (notifhand.isSome()) {
            notifhand.getOrThrow().receivedNegotiation(TelnetNotificationHandler.RECEIVED_COMMAND, command)
        }
    }

    /**
     * Processes a {@code DO} request.
     *
     * @param option - option code to be set.
     * @throws IOException - Exception in I/O.
     **/
    func processDo(option: Int64): Unit {
        if (debugoptions) {
            Console.stdErr.writeln("RECEIVED DO: " + TelnetOption.getOption(option))
        }

        if (notifhand.isSome()) {
            notifhand.getOrThrow().receivedNegotiation(TelnetNotificationHandler.RECEIVED_DO, option)
        }

        var acceptNewState = false

        /* open TelnetOptionHandler functionality (start) */
        if (optionHandlers[option].isSome()) {
            acceptNewState = optionHandlers[option].getOrThrow().getAcceptLocal()
        } else if (option == TERMINAL_TYPE && !terminalType.isEmpty()) {
            acceptNewState = true;
        }
        /* TERMINAL-TYPE option (end) */
        /* open TelnetOptionHandler functionality (start) */

        if (willResponse[option] > 0) {
            willResponse[option] = willResponse[option] - 1
            if (willResponse[option] > 0 && stateIsWill(option)) {
                willResponse[option] = willResponse[option] - 1
            }
        }

        if (willResponse[option] == 0) {
            if (requestedWont(option)) {

                if (acceptNewState) {
                    setWantWill(option)
                    sendWill(option)
                } else {
                    willResponse[option] = willResponse[option] + 1
                    sendWont(option)
                }
            } else {
                // Other end has acknowledged option.

            }
        }

        setWill(option);
    }

    /**
     * Processes a {@code DONT} request.
     *
     * @param option - option code to be set.
     * @throws IOException - Exception in I/O.
     **/
    func processDont(option: Int64): Unit {
        if (debugoptions) {
            Console.stdErr.writeln("RECEIVED DONT: " + TelnetOption.getOption(option))
        }
        if (notifhand.isSome()) {
            notifhand.getOrThrow().receivedNegotiation(TelnetNotificationHandler.RECEIVED_DONT, option)
        }
        if (willResponse[option] > 0) {
            willResponse[option] = willResponse[option] - 1
            if (willResponse[option] > 0 && stateIsWont(option)) {
                willResponse[option] = willResponse[option] - 1
            }
        }

        if (willResponse[option] == 0 && requestedWill(option)) {

            /* FIX for a BUG in the negotiation (start) */
            if (stateIsWill(option) || requestedWill(option)) {
                sendWont(option);
            }

            setWantWont(option);
            /* FIX for a BUG in the negotiation (end) */
        }

        setWont(option);
    }

    /* TERMINAL-TYPE option (start) */
    /**
     * Processes a suboption negotiation.
     *
     * @param suboption       - subnegotiation data received
     * @param suboptionLength - length of data received
     * @throws IOException - Exception in I/O.
     **/
    func processSuboption(suboption: Array<Int64>, suboptionLength: Int64): Unit {
        if (debug) {
            Console.stdErr.writeln("PROCESS SUBOPTION.")
        }

        /* open TelnetOptionHandler functionality (start) */
        if (suboptionLength > 0) {
            if (optionHandlers[suboption[0]].isSome()) {
                let responseSuboption = optionHandlers[suboption[0]].getOrThrow().answerSubnegotiation(suboption, suboptionLength)
                _sendSubnegotiation(responseSuboption.getOrThrow())
            } else if (suboptionLength > 1) {
                if (debug) {
                    for (ii in 0..suboptionLength) {
                        Console.stdErr.writeln("SUB[" + ii.toString() + "]: " + suboption[ii].toString())
                    }
                }
                if (suboption[0] == TERMINAL_TYPE && suboption[1] == TERMINAL_TYPE_SEND) {
                    sendTerminalType()
                }
            }
        }
        /* open TelnetOptionHandler functionality (end) */
    }

    /**
     * Processes a {@code WILL} request.
     *
     * @param option - option code to be set.
     * @throws IOException - Exception in I/O.
     **/
    func processWill(option: Int64): Unit {
        if (debugoptions) {
            Console.stdErr.writeln("RECEIVED WILL: " + TelnetOption.getOption(option))
        }

        if (notifhand.isSome()) {
            notifhand.getOrThrow().receivedNegotiation(TelnetNotificationHandler.RECEIVED_WILL, option)
        }

        var acceptNewState = false

        /* open TelnetOptionHandler functionality (start) */
        if (optionHandlers[option].isSome()) {
            acceptNewState = optionHandlers[option].getOrThrow().getAcceptRemote()
        }
        /* open TelnetOptionHandler functionality (end) */

        if (doResponse[option] > 0) {
            doResponse[option] = doResponse[option] - 1
            if (doResponse[option] > 0 && stateIsDo(option)) {
                doResponse[option] = doResponse[option] - 1
            }
        }

        if (doResponse[option] == 0 && requestedDont(option)) {

            if (acceptNewState) {
                setWantDo(option);
                sendDo(option);
            } else {
                doResponse[option] = doResponse[option] + 1
                sendDont(option);
            }
        }

        setDo(option);
    }

    /**
     * Processes a {@code WONT} request.
     *
     * @param option - option code to be set.
     * @throws IOException - Exception in I/O.
     **/
    func processWont(option: Int64): Unit {
        if (debugoptions) {
            Console.stdErr.writeln("RECEIVED WONT: " + TelnetOption.getOption(option))
        }

        if (notifhand.isSome()) {
            notifhand.getOrThrow().receivedNegotiation(TelnetNotificationHandler.RECEIVED_WONT, option)
        }

        if (doResponse[option] > 0) {
            doResponse[option] = doResponse[option] - 1
            if (doResponse[option] > 0 && stateIsDont(option)) {
                doResponse[option] = doResponse[option] - 1
            }
        }

        if (doResponse[option] == 0 && requestedDo(option)) {

            /* FIX for a BUG in the negotiation (start) */
            if (stateIsDo(option) || requestedDo(option)) {
                sendDont(option);
            }

            setWantDont(option);
            /* FIX for a BUG in the negotiation (end) */
        }

        setDont(option);
    }

    /**
     * Registers a notification handler to which will be sent notifications of received telnet option negotiation commands.
     *
     * @param notifhand - TelnetNotificationHandler to be registered
     */
    public open func registerNotifHandler(notifhand: TelnetNotificationHandler): Unit {
        this.notifhand = notifhand
    }

    /**
     * Requests a DO.
     *
     * @param option - Option code.
     * @throws IOException - Exception in I/O.
     **/
    func requestDo(option: Int64): Unit {
        synchronized(lock){
            if (doResponse[option] == 0 && stateIsDo(option) || requestedDo(option)) {
                return;
            }
            setWantDo(option)
            doResponse[option] = doResponse[option] + 1
            sendDo(option)
        }
    }

    /**
     * Requests a {@code DONT}.
     *
     * @param option - Option code.
     * @throws IOException - Exception in I/O.
     **/
    func requestDont(option: Int64): Unit {
        synchronized(lock){
            if (doResponse[option] == 0 && stateIsDont(option) || requestedDont(option)) {
                return
            }
            setWantDont(option)
            doResponse[option] = doResponse[option] + 1
            sendDont(option)
        }
    }

    /**
     * Looks for the state of the option.
     *
     * @return returns true if a {@code DO} has been requested.
     *
     * @param option - option code to be looked up.
     */
    func requestedDo(option: Int64): Bool {
        return (options[option] & REQUESTED_DO_MASK) != 0;
    }

    /**
     * Looks for the state of the option.
     *
     * @return returns true if a {@code DONT} has been requested
     *
     * @param option - option code to be looked up.
     */
    func requestedDont(option: Int64): Bool {
        return !requestedDo(option);
    }

    /**
     * Looks for the state of the option.
     *
     * @return returns true if a {@code WILL} has been requested
     *
     * @param option - option code to be looked up.
     */
    func requestedWill(option: Int64): Bool {
        return (options[option] & REQUESTED_WILL_MASK) != 0;
    }

    /**
     * Looks for the state of the option.
     *
     * @return returns true if a {@code WONT} has been requested
     *
     * @param option - option code to be looked up.
     */
    func requestedWont(option: Int64): Bool {
        return !requestedWill(option);
    }

    /**
     * Requests a {@code WILL}.
     *
     * @param option - Option code.
     * @throws IOException - Exception in I/O.
     **/
    func requestWill(option: Int64): Unit {
        synchronized(lock){       
            if (willResponse[option] == 0 && stateIsWill(option) || requestedWill(option)) {
                return;
            }
            setWantWill(option);
            doResponse[option] = doResponse[option] + 1
            sendWill(option);
        }
    }

    /* TERMINAL-TYPE option (end) */

    /**
     * Requests a {@code WONT}.
     *
     * @param option - Option code.
     * @throws IOException - Exception in I/O.
     **/
    func requestWont(option: Int64): Unit {
        synchronized(lock){
            if (willResponse[option] == 0 && stateIsWont(option) || requestedWont(option)) {
                return;
            }
            setWantWont(option)
            doResponse[option] = doResponse[option] + 1
            sendWont(option)
        }
    }

    /**
     * Sends a byte.
     *
     * @param b - byte to send
     * @throws IOException - Exception in I/O.
     **/
    func sendByte(b: UInt8): Unit {
        synchronized(lock){
            _output_.getOrThrow().write(b)

            /* Code Section added for supporting spystreams (start) */
            spyWrite(b)
            /* Code Section added for supporting spystreams (end) */
        }
    }

    /**
     * Sends a {@code DO}.
     *
     * @param option - Option code.
     * @throws IOException - Exception in I/O.
     **/
    func sendDo(option: Int64): Unit {
        synchronized(lock){
            if (debug || debugoptions) {
                Console.stdErr.writeln("DO: " + TelnetOption.getOption(option))
            }
            _output_.getOrThrow().write(COMMAND_DO)
            _output_.getOrThrow().write(UInt8(option))

            /* Code Section added for sending the negotiation ASAP (start) */
            _output_.getOrThrow().flush()
            /* Code Section added for sending the negotiation ASAP (end) */
        }
    }

    /**
     * Sends a {@code DONT}.
     *
     * @param option - Option code.
     * @throws IOException - Exception in I/O.
     **/
    func sendDont(option: Int64): Unit {
        synchronized(lock){
            if (debug || debugoptions) {
                Console.stdErr.writeln("DONT: " + TelnetOption.getOption(option))
            }
            _output_.getOrThrow().write(COMMAND_DONT);
            _output_.getOrThrow().write(UInt8(option));

            /* Code Section added for sending the negotiation ASAP (start) */
            _output_.getOrThrow().flush();
            /* Code Section added for sending the negotiation ASAP (end) */
        }
    }

    /**
     * Sends terminal type information.
     *
     * @throws IOException - Exception in I/O.
     */
    func sendTerminalType(): Unit {
        synchronized(lock){
            if (debug) {
                Console.stdErr.writeln("SEND TERMINAL-TYPE: " + terminalType)
            }
            if (!terminalType.isEmpty()) {
                _output_.getOrThrow().write(COMMAND_SB)
                _output_.getOrThrow().write(COMMAND_IS)
                _output_.getOrThrow().write(terminalType.toArray())
                _output_.getOrThrow().write(COMMAND_SE)
                _output_.getOrThrow().flush()
            }
        }
    }

    /**
     * Sends a {@code WILL}.
     *
     * @param option - Option code.
     * @throws IOException - Exception in I/O.
     **/
    func sendWill(option: Int64): Unit {
        synchronized(lock){
            if (debug || debugoptions) {
                Console.stdErr.writeln("WILL: " + TelnetOption.getOption(option))
            }
            _output_.getOrThrow().write(COMMAND_WILL)
            _output_.getOrThrow().write(UInt8(option))

            /* Code Section added for sending the negotiation ASAP (start) */
            _output_.getOrThrow().flush()
            /* Code Section added for sending the negotiation ASAP (end) */
        }
    }

    /**
     * Sends a {@code WONT}.
     *
     * @param option - Option code.
     * @throws IOException - Exception in I/O.
     **/
    func sendWont(option: Int64): Unit {
        synchronized(lock){
            if (debug || debugoptions) {
                Console.stdErr.writeln("WONT: " + TelnetOption.getOption(option))
            }
            _output_.getOrThrow().write(COMMAND_WONT)
            _output_.getOrThrow().write(UInt8(option))

            /* Code Section added for sending the negotiation ASAP (start) */
            _output_.getOrThrow().flush()
            /* Code Section added for sending the negotiation ASAP (end) */
        }
    }

    /**
     * Sets the state of the option.
     *
     * @param option - option code to be set.
     * @throws IOException
     */
    func setDo(option: Int64): Unit {
        options[option] |= DO_MASK

        /* open TelnetOptionHandler functionality (start) */
        if (requestedDo(option) && optionHandlers[option].isSome()) {
            optionHandlers[option].getOrThrow().setDo(true)

            let subneg = optionHandlers[option].getOrThrow().startSubnegotiationRemote()

            if (subneg.isSome()) {
                _sendSubnegotiation(subneg.getOrThrow())
            }
        }
        /* open TelnetOptionHandler functionality (end) */
    }

    /**
     * Sets the state of the option.
     *
     * @param option - option code to be set.
     */
    func setDont(option: Int64): Unit {
        options[option] &= !DO_MASK

        /* open TelnetOptionHandler functionality (start) */
        if (optionHandlers[option].isSome()) {
            optionHandlers[option].getOrThrow().setDo(false)
        }
        /* open TelnetOptionHandler functionality (end) */
    }

    /**
     * Sets the state of the option.
     *
     * @param option - option code to be set.
     */
    func setWantDo(option: Int64): Unit {
        options[option] |= REQUESTED_DO_MASK
    }

    /**
     * Sets the state of the option.
     *
     * @param option - option code to be set.
     */
    func setWantDont(option: Int64): Unit {
        options[option] &= !REQUESTED_DO_MASK
    }

    /**
     * Sets the state of the option.
     *
     * @param option - option code to be set.
     */
    func setWantWill(option: Int64): Unit {
        options[option] |= REQUESTED_WILL_MASK
    }

    /**
     * Sets the state of the option.
     *
     * @param option - option code to be set.
     */
    func setWantWont(option: Int64): Unit {
        options[option] &= !REQUESTED_WILL_MASK
    }

    /**
     * Sets the state of the option.
     *
     * @param option - option code to be set.
     * @throws IOException
     */
    func setWill(option: Int64): Unit {
        options[option] |= WILL_MASK

        /* open TelnetOptionHandler functionality (start) */
        if (requestedWill(option) && optionHandlers[option].isSome()) {
            optionHandlers[option].getOrThrow().setWill(true)

            let subneg = optionHandlers[option].getOrThrow().startSubnegotiationLocal()

            if (subneg.isSome()) {
                _sendSubnegotiation(subneg.getOrThrow())
            }
        }
        /* open TelnetOptionHandler functionality (end) */
    }

    /* open TelnetOptionHandler functionality (start) */

    /**
     * Sets the state of the option.
     *
     * @param option - option code to be set.
     */
    func setWont(option: Int64): Unit {
        options[option] &= !WILL_MASK

        /* open TelnetOptionHandler functionality (start) */
        if (optionHandlers[option].isSome()) {
            optionHandlers[option].getOrThrow().setWill(false)
        }
        /* open TelnetOptionHandler functionality (end) */
    }

    /**
     * Sends a read char on the spy stream.
     *
     * @param ch - character read from the session
     */
    func spyRead(ch: UInt8): Unit {
        var spy = spyStream
        if (spy.isSome()) {
            try {
                if (ch != b'\r') // never write '\r' on its own
                {
                    if (ch == b'\n') {
                        spy.getOrThrow().write(b'\r') // add '\r' before '\n'
                    }
                    spy.getOrThrow().write(ch) // write original character
                    spy.getOrThrow().flush()
                }
            } catch (e: IOException) {
                spyStream = None
            }
        }
    }

    /**
     * Sends a written char on the spy stream.
     *
     * @param ch - character written to the session
     */
   func spyWrite(ch: UInt8): Unit {
        if (!(stateIsDo(TelnetOption.ECHO) && requestedDo(TelnetOption.ECHO))) {
            var spy = spyStream
            if (spy.isSome()) {
                try {
                    spy.getOrThrow().write(ch)
                    spy.getOrThrow().flush()
                } catch (e: IOException) {
                    spyStream = None
                }
            }
        }
    }
    /* Code Section added for supporting spystreams (end) */

    /**
     * Looks for the state of the option.
     *
     * @return returns true if a {@code DO} has been acknowledged.
     *
     * @param option - option code to be looked up.
     */
    func stateIsDo(option: Int64): Bool {
        return (options[option] & DO_MASK) != 0
    }

    /**
     * Looks for the state of the option.
     *
     * @return returns true if a {@code DONT} has been acknowledged
     *
     * @param option - option code to be looked up.
     */
    func stateIsDont(option: Int64): Bool {
        return !stateIsDo(option)
    }

    /**
     * Looks for the state of the option.
     *
     * @return returns true if a {@code WILL} has been acknowledged
     *
     * @param option - option code to be looked up.
     */
    func stateIsWill(option: Int64): Bool {
        return (options[option] & WILL_MASK) != 0
    }

    /**
     * Looks for the state of the option.
     *
     * @return returns true if a {@code WONT} has been acknowledged
     *
     * @param option - option code to be looked up.
     */
    func stateIsWont(option: Int64): Bool {
        return !stateIsWill(option)
    }

    /**
     * Unregisters the current notification handler.
     *
     */
    public open func unregisterNotifHandler(): Unit {
        this.notifhand = None
    }
}
