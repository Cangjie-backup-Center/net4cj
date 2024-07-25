package hnu.commons.net.telnet

from std import io.*
from std import socket.*

enum State {
    | DATA | IAC | WILL| WONT | DO | DONT| SB | SE | CR | IAC_SB
}

public class TelnetInputStream<T> <: InputStream where T<: InputStream{
    /** End of file has been reached */
    private static let EOF = -1

    /** Read would block */
    private static let WOULD_BLOCK = -2

    protected var hasReachedEOF: Bool // @GuardedBy("queue")
    protected var _isClosed: Bool
    private var readIsWaiting: Bool
    private var receiveState: State
    private var queueHead: Int64
    private var queueTail: Int64
    private var bytesAvailable: Int64

    private var queue: Array<Int64>
    protected var monitor: Monitor
    private var client: TelnetClient
    protected var thread: ?Future<Unit>
    private var ioException: ?IOException

    /* TERMINAL-TYPE option (start) */
    private var suboption: Array<Int64>
    private var suboptionCount: Int64 = 0
    protected let lock = ReentrantMutex()
    /* TERMINAL-TYPE option (end) */

    private var threaded: Bool

    private var _input: BufferedInputStream<T>

    public init(input: T, client: TelnetClient) {
        this(input, client, true)
    }

    public init(input: T, client: TelnetClient, readerThread: Bool) {
        this._input = BufferedInputStream(input)
        this.client = client
        this.receiveState = DATA
        this._isClosed = true
        this.hasReachedEOF = false
        this.queue = Array<Int64>(2049, item: 0)
        this.monitor = Monitor()
        this.queueHead = 0
        this.queueTail = 0
        this.suboption = Array<Int64>(client.maxSubnegotiationLength, item: 0)
        this.bytesAvailable = 0;
        this.ioException = None
        this.readIsWaiting = false
        this.threaded = false
        if (readerThread) {
            this.thread = Some(spawn{
                if (Thread.currentThread.hasPendingCancellation) {
                    return
                }
            })
        } else {
            this.thread = None
        }
    }

    public func available(): Int64 {
        // Critical section because run() may change bytesAvailable
        synchronized (lock) {
            if (threaded) { // Must not call super.available when running threaded: NET-466
                return bytesAvailable;
            }
            return bytesAvailable
        }
    }

    // // Cannot be synchronized. Will cause deadlock if run() is blocked
    // // in read because BufferedInputStream read() is synchronized.
    public func close(): Unit {
        // Completely disregard the fact thread may still be running.
        // We can't afford to block on this close by waiting for
        // thread to terminate because few if any JVM's will actually
        // interrupt a system read() from the interrupt() method.
        (_input as Resource)?.close()

        synchronized (lock) {
            hasReachedEOF = true
            _isClosed = true
            if (thread.isSome()) {
                thread.getOrThrow().cancel()
            }
            monitor.notifyAll()
        }

    }

    /** Returns false. Mark is not supported. */
    public func markSupported(): Bool {
        return false
    }

    // synchronized(client) critical sections are to protect against
    // TelnetOutputStream writing through the telnet client at same time
    // as a processDo/Will/etc. command invoked from TelnetInputStream
    // tries to write. Returns true if buffer was previously empty.
    private func processChar(ch: Int64): Bool {
        // Critical section because we're altering bytesAvailable,
        // queueTail, and the contents of _queue.
        var bufferWasEmpty: Bool
        synchronized (lock) {
            bufferWasEmpty = bytesAvailable == 0;
            while (bytesAvailable >= queue.size - 1) {
                // The queue is full. We need to wait before adding any more data to it. Hopefully the stream owner
                // will consume some data soon!
                if (!threaded) {
                    // We've been asked to add another character to the queue, but it is already full and there's
                    // no other thread to drain it. This should not have happened!
                    throw Exception("Queue is full! Cannot process another character.");
                }
                monitor.notify()
                try {
                    monitor.wait()
                } catch (e: Exception) {
                    throw e
                }
            }

            // Need to do this in case we're not full, but block on a read
            if (readIsWaiting && threaded) {
                monitor.notify()
            }

            queue[queueTail] = ch
            bytesAvailable++
            queueTail++
            if (queueTail >= queue.size) {
                queueTail = 0
            }
        }
        return bufferWasEmpty
    }

    public func read(): Int64 {
        // Critical section because we're altering bytesAvailable,
        // queueHead, and the contents of _queue in addition to
        // testing value of hasReachedEOF.
        synchronized (lock) {
            while(true){
                if (ioException.isSome()) {
                    let e = ioException.getOrThrow()
                    ioException = None
                    throw e
                }

                if (bytesAvailable == 0) {
                    // Return EOF if at end of file
                    if (hasReachedEOF) {
                        return EOF
                    }

                    // Otherwise, we have to wait for queue to get something
                    if (threaded) {
                        monitor.notify()
                        try {
                            readIsWaiting = true
                            monitor.wait()
                            readIsWaiting = false
                        } catch (e: Exception) {
                            throw Exception("Fatal thread interruption during read.")
                        }
                    } else {
                        // alreadyread = false;
                        readIsWaiting = true
                        var ch: Int64
                        var mayBlock = true // block on the first read only

                        do {
                            try {
                                ch = read(mayBlock)
                                if (ch < 0) { // must be EOF
                                    if (ch != WOULD_BLOCK) {
                                        return ch
                                    }
                                }
                            } catch (e: IOException) {
                                synchronized (lock) {
                                    ioException = e;
                                    monitor.notifyAll()
                                    try {
                                        monitor.wait(timeout: 100 * Duration.millisecond)
                                    } catch (interrupted: Exception) {
                                        // Ignored
                                    }
                                }
                                return EOF;
                            }

                            try {
                                if (ch != WOULD_BLOCK) {
                                    processChar(ch)
                                }
                            } catch (e: Exception) {
                                if (_isClosed) {
                                    return EOF
                                }
                            }

                            // Reads should not block on subsequent iterations. Potentially, this could happen if the
                            // remaining buffered socket data consists entirely of Telnet command sequence and no "user" data.
                            mayBlock = false

                        }
                        // Continue reading as long as there is data available and the queue is not full.
                        while (bytesAvailable < queue.size - 1);

                        readIsWaiting = false;
                    }
                    continue;
                }
                var ch: Int64

                ch = queue[queueHead]
                queueHead++
                if (queueHead >= queue.size) {
                    queueHead = 0
                }

                bytesAvailable--

                // Need to explicitly notify() so available() works properly
                if (bytesAvailable == 0 && threaded) {
                    monitor.notify()
                }
                return ch
            }
        }
        return 0
    }

    // synchronized(client) critical sections are to protect against
    // TelnetOutputStream writing through the telnet client at same time
    // as a processDo/Will/etc. command invoked from TelnetInputStream
    // tries to write.
    /**
     * Gets the next byte of data. IAC commands are processed internally and do not return data.
     *
     * @param mayBlock true if method is allowed to block
     * @return the next byte of data, or -1 (EOF) if end of stread reached, or -2 (WOULD_BLOCK) if mayBlock is false and there is no data available
     */
    private func read(mayBlock: Bool): Int64 {
        var ch: Int64 = 0

        while (true) {

            // If there is no more data AND we were told not to block,
            // just return WOULD_BLOCK (-2). (More efficient than exception.)
            if (!mayBlock) {
                return WOULD_BLOCK
            }

            // Otherwise, exit only when we reach end of stream.
            ch = _input.read()
            if (ch < 0) {
                return EOF
            }

            ch = ch & 0xff

            /* Code Section added for supporting AYT (start) */
            synchronized (lock) {
                client.processAYTResponse()
            }
            /* Code Section added for supporting AYT (end) */

            /* Code Section added for supporting spystreams (start) */
            client.spyRead(UInt8(ch))
            /* Code Section added for supporting spystreams (end) */

            match(receiveState) {
            case CR =>
                if (UInt8(ch) == b'\0') {
                    // Strip null
                    continue
                }
                // How do we handle newline after cr?
                // else if (ch == '\n' && _requestedDont(TelnetOption.ECHO) &&

                // Handle as normal data by falling through to _STATE_DATA case

                //$FALL-THROUGH$
            case DATA =>
                if (ch == 255) {
                    receiveState = IAC
                    continue
                }

                if (UInt8(ch) == b'\r') {
                    synchronized (lock) {
                        if (client.requestedDont(TelnetOption.BINARY)) {
                            receiveState = CR
                        } else {
                            receiveState = DATA
                        }
                    }
                } else {
                    receiveState = DATA
                }
                break

            case IAC =>
                match (ch) {
                case 251 =>
                    receiveState = WILL
                    continue
                case 252=>
                    receiveState = WONT
                    continue
                case 253=>
                    receiveState = DO
                    continue
                case 254=>
                    receiveState = DONT
                    continue
                /* TERMINAL-TYPE option (start) */
                case 250=>
                    suboptionCount = 0
                    receiveState = SB
                    continue;
                /* TERMINAL-TYPE option (end) */
                case 255=>
                    receiveState = DATA
                    break; // exit to enclosing switch to return IAC from read
                case 240=>           // unexpected byte! ignore it (don't send it as a command)
                    receiveState = DATA
                    continue
                case _ =>
                    receiveState = DATA
                    client.processCommand(ch) // Notify the user
                    continue; // move on the next char
                }
                break; // exit and return from read
            case WILL =>
                synchronized (lock) {
                    client.processWill(ch)
                    client.flushOutputStream()
                }
                receiveState = DATA
                continue
            case WONT =>
                synchronized (lock) {
                    client.processWont(ch)
                    client.flushOutputStream()
                }
                receiveState = DATA
                continue
            case DO =>
                synchronized (lock) {
                    client.processDo(ch)
                    client.flushOutputStream()
                }
                receiveState = DATA
                continue
            case DONT =>
                synchronized (lock) {
                    client.processDont(ch)
                    client.flushOutputStream()
                }
                receiveState = DATA
                continue
            /* TERMINAL-TYPE option (start) */
            case SB =>
                match (ch) {
                case 255=>
                    receiveState = IAC_SB
                    continue;
                case _ =>
                    // store suboption char
                    if (suboptionCount < suboption.size) {
                        suboptionCount++
                        suboption[suboptionCount] = ch
                    }
                    break;
                }
                receiveState = SB
                continue;
            case IAC_SB => // IAC received during SB phase
                match (ch) {
                case 240=>
                    synchronized (lock) {
                        client.processSuboption(suboption, suboptionCount)
                        client.flushOutputStream()
                    }
                    receiveState = DATA
                    continue;
                case 255=>          // De-dup the duplicated IAC
                    if (suboptionCount < suboption.size) {
                        suboptionCount++
                        suboption[suboptionCount] = ch
                    }
                    break;
                case _ => // unexpected byte! ignore it
                    break
                }
                receiveState = SB
                continue
            /* TERMINAL-TYPE option (end) */
            case _ =>
                continue
            }
            break
        }

        return ch
    }

    /**
     * Reads the next number of bytes from the stream into an array and returns the number of bytes read. Returns -1 if the end of the stream has been reached.
     *
     * @param buffer The byte array in which to store the data.
     * @return The number of bytes read. Returns -1 if the end of the message has been reached.
     * @throws IOException If an error occurs in reading the underlying stream.
     */
    public override func read(buffer: Array<UInt8>): Int64 {
        return read(buffer, 0, buffer.size)
    }

    /**
     * Reads the next number of bytes from the stream into an array and returns the number of bytes read. Returns -1 if the end of the message has been reached.
     * The characters are stored in the array starting from the given offset and up to the length specified.
     *
     * @param buffer The byte array in which to store the data.
     * @param offset The offset into the array at which to start storing data.
     * @param length The number of bytes to read.
     * @return The number of bytes read. Returns -1 if the end of the stream has been reached.
     * @throws IOException If an error occurs while reading the underlying stream.
     */
    public func read(buffer: Array<Byte>, _offset: Int64, _length: Int64): Int64 {
        var offset = _offset
        var length = _length
        var ch: Int64
        var off: Int64

        if (length < 1) {
            return 0
        }

        // Critical section because run() may change bytesAvailable
        synchronized (lock) {
            if (length > bytesAvailable) {
                length = bytesAvailable
            }
        }
        ch = read()
        if (ch == EOF) {
            return EOF
        }

        off = offset;

        do {
            offset++
            buffer[offset] = UInt8(ch)
            length--
            ch = read()
        } while (length > 0 && ch != EOF)

        // client._spyRead(buffer, off, offset - off);
        return offset - off;
    }

    public func run() {
        var ch:Int64
        var _outerLoop = true
        try {
            while (!_isClosed && _outerLoop) {
                try {
                    ch = read(true)
                    if (ch < 0) {
                        break
                    }
                } catch (e: IOException) {
                    synchronized (lock) {
                        ioException = e
                        monitor.notifyAll()
                        try {
                            monitor.wait(timeout: 100 * Duration.millisecond)
                        } catch (interrupted: Exception) {
                            if (_isClosed) {
                                _outerLoop = false
                                break
                            }
                        }
                        continue;
                    }
                } catch (re: Exception) {
                    // We treat any runtime exceptions as though the
                    // stream has been closed. We close the
                    // underlying stream just to be sure.
                    close()
                    // Breaking the loop has the effect of setting
                    // the state to closed at the end of the method.
                    _outerLoop = false
                    break
                }

                // Process new character
                var notify = false
                try {
                    notify = processChar(ch);
                } catch (e :Exception) {
                    if (_isClosed) {
                        _outerLoop = false
                        break
                    }
                }

                // Notify input listener if buffer was previously empty
                if (notify) {
                    client.notifyInputListener();
                }
            }
        } catch (ioe: IOException) {
            synchronized (lock) {
                ioException = ioe
            }
            client.notifyInputListener()
        }

        synchronized (lock) {
            _isClosed = true // Possibly redundant
            hasReachedEOF = true
            monitor.notify()
        }

        threaded = false;
    }

    func start(): Unit {
        if (thread.isNone()) {
            return
        }

        _isClosed = false
        // TODO remove this
        // Need to set a higher priority in case JVM does not use pre-emptive
        // threads. This should prevent scheduler induced deadlock (rather than
        // deadlock caused by a bug in this code).
        
        threaded = true // tell _processChar that we are running threaded
    }
}
