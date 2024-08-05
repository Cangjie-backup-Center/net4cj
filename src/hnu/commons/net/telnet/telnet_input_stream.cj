package hnu.commons.net.telnet

from std import io.InputStream

enum State {
    DATA | IAC | WILL | WONT | DO | DONT | SB | SE | CR | IAC_SB
}

public class TelnetInputStream<T> <: InputStream & Resource where T <: InputStream {
    /** 已到达文件结尾 */
    protected static let EOF: Int16 = -1

    /** 读取阻塞 */
    protected static let WOULD_BLOCK: Int16 = -2

    private let readerThread: Bool

    private let bufferLock = ReentrantMutex()
    private let buffer: Array<Byte>
    private var bufferLength: Int64
    private var bufferPointer: Int64

    private prop bufferAvailable: Int64 {
        get() {
            synchronized(bufferLock) {
                return bufferLength - bufferPointer
            }
        }
    }

    protected var hasReachedEOF: Bool
    protected var _isClosed: Bool
    protected var readIsWaiting: Bool
    private var receiveState: State
    protected var queueHead: Int64
    protected var queueTail: Int64
    protected var bytesAvailable: Int64

    protected var queue: Array<Byte>
    protected var queueMonitor: Monitor
    protected var client: TelnetClient
    protected var thread: ?Future<Unit>
    protected var ioException: ?IOException

    protected var suboption: Array<Int64>
    protected var suboptionCount: Int64 = 0

    protected var threaded: Bool

    protected var _input: T

    public init(input: T, client: TelnetClient) {
        this(input, client, true)
    }

    public init(input: T, client: TelnetClient, readerThread: Bool) {
        this._input = input
        this.client = client
        this.receiveState = DATA
        this._isClosed = true
        this.hasReachedEOF = false
        this.queue = Array<Byte>(2049, item: 0)
        this.queueMonitor = Monitor()
        this.queueHead = 0
        this.queueTail = 0
        this.suboption = Array<Int64>(client.maxSubnegotiationLength, item: 0)
        this.bytesAvailable = 0
        this.ioException = None
        this.readIsWaiting = false
        this.threaded = false
        this.thread = None
        this.readerThread = readerThread

        buffer = Array<Byte>(4096, item: 0)
        bufferLength = 0
        bufferPointer = 0
    }

    public func close(): Unit {
        // 完全忽略线程可能仍在运行的事实。
        // 我们不能通过等待线程终止来阻塞此关闭，因为几乎没有 JVM 会真正从 Interrupt() 方法中断系统 read()。
        (_input as Resource)?.close()

        synchronized(queueMonitor) {
            hasReachedEOF = true
            _isClosed = true
            ifSome(thread) {
                t => t.cancel()
            }
            queueMonitor.notifyAll()
        }
    }

    /**
     * 将一个字符加入缓冲队列中
     *
     * @return 如果加入之前缓存区为空则返回true
     */
    private func processChar(ch: Byte): Bool {

        // 关键部分，因为我们正在改变 bytesAvailable、queueTail 和 _queue 的内容。
        var bufferWasEmpty: Bool
        synchronized(queueMonitor) {
            bufferWasEmpty = bytesAvailable == 0
            while (bytesAvailable >= queue.size - 1) {
                // 队列已满。需要等待才能向其中添加更多数据。
                if (!threaded) {
                    // 被要求将另一个字符添加到队列中，但队列已满，并且没有其他线程可以将其清空。抛出异常
                    throw Exception("Queue is full! Cannot process another character.");
                }
                queueMonitor.notify()
                queueMonitor.wait()
                if (Thread.currentThread.hasPendingCancellation) {
                    return false
                }
            }

            // 如果我们还没有满，但读取时会阻塞，则需要这样做
            if (readIsWaiting && threaded) {
                queueMonitor.notify()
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

    /**
     * 从底层流中读取下一个字节
     *
     * @return 读取到的字节，没数据则返回None
     */
    private func _read(): ?Byte {
        synchronized(bufferLock) {
            if (bufferPointer == bufferLength) {
                bufferLength = _input.read(buffer)

                bufferPointer = 0
                if (bufferLength == 0) {
                    return None
                }
            }

            let byte = buffer[bufferPointer]
            bufferPointer++

            return byte
        }
    }

    // synchronized(client.lock) critical sections are to protect against
    // TelnetOutputStream writing through the telnet client at same time
    // as a processDo/Will/etc. command invoked from TelnetInputStream
    // tries to write.

    /**
     * 获取下一个数据字节。
     *
     * @param mayBlock 如果方法允许阻塞，则为 true
     * @return 数据的下一个字节(byte, false)，如果没有数据，允许阻塞时返回(None, false)，不允许阻塞时返回(None, true)
     */
    private func read(mayBlock: Bool): (?Byte, Bool) {
        var ch: Byte = 0

        while (true) {

            // 如果没有更多数据并且我们被告知不要阻塞，则仅返回可能会阻塞。
            if (!mayBlock && bufferAvailable <= 0) {
                return (None, true)
            }

            // 否则，仅当到达流的末尾时才退出。
            if (let Some(byte) <- _read()) {
                ch = byte
            } else {
                return (None, false)
            }

            synchronized(client.lock) {
                client.processAYTResponse()
            }

            client.spyRead(ch)

            match (receiveState) {
                case CR where ch == 0 => continue // 删除空值
                case CR | DATA =>
                    if (ch == TelnetCommand.IAC) {
                        receiveState = IAC
                        continue
                    }

                    if (ch == b'\r') {
                        synchronized(client.lock) {
                            if (client.requestedDont(TelnetOption.BINARY)) {
                                receiveState = CR
                            } else {
                                receiveState = DATA
                            }
                        }
                    } else {
                        receiveState = DATA
                    }

                case IAC => match {
                    case ch == TelnetCommand.WILL =>
                        receiveState = WILL
                        continue
                    case ch == TelnetCommand.WONT =>
                        receiveState = WONT
                        continue
                    case ch == TelnetCommand.DO =>
                        receiveState = DO
                        continue
                    case ch == TelnetCommand.DONT =>
                        receiveState = DONT
                        continue
                    case ch == TelnetCommand.SB =>
                        suboptionCount = 0
                        receiveState = SB
                        continue
                    case ch == TelnetCommand.IAC => receiveState = DATA // 退出到match以从读取返回 IAC

                    case ch == TelnetCommand.SE =>
                        receiveState = DATA
                        continue
                    case _ =>
                        receiveState = DATA
                        client.processCommand(Int64(ch)) // 通知用户
                        continue // 移动到下一个字符
                } // 退出并返回read

                case WILL =>
                    synchronized(client.lock) {
                        client.processWill(Int64(ch))
                        client.flushOutputStream()
                    }
                    receiveState = DATA
                    continue
                case WONT =>
                    synchronized(client.lock) {
                        client.processWont(Int64(ch))
                        client.flushOutputStream()
                    }
                    receiveState = DATA
                    continue
                case DO =>
                    synchronized(client.lock) {
                        client.processDo(Int64(ch))
                        client.flushOutputStream()
                    }
                    receiveState = DATA
                    continue
                case DONT =>
                    synchronized(client.lock) {
                        client.processDont(Int64(ch))
                        client.flushOutputStream()
                    }
                    receiveState = DATA
                    continue
                case SB =>
                    match {
                        case ch == TelnetCommand.IAC =>
                            receiveState = IAC_SB
                            continue
                        case _ => if (suboptionCount < suboption.size) { // 存储子选项数据
                            suboption[suboptionCount] = Int64(ch)
                            suboptionCount++
                        }
                    }

                    receiveState = SB
                    continue
                case IAC_SB => // 在 SB 阶段收到 IAC
                    if (ch == TelnetCommand.SE) {
                        synchronized(client.lock) {
                            client.processSuboption(suboption, suboptionCount)
                            client.flushOutputStream()
                        }
                        receiveState = DATA
                        continue;
                    } else if (ch == TelnetCommand.IAC) {
                        // 消除重复的IAC
                        if (suboptionCount < suboption.size) {
                            suboption[suboptionCount] = Int64(ch)
                            suboptionCount++
                        }
                    }

                    receiveState = SB
                    continue

                case _ => ()
            }

            break
        }

        return (ch, false)
    }

    /**
     * 从流中读取一个字节
     *
     * @return 读取到的字节，没有数据可读返回None
     */
    public func read(): ?Byte {
        // 临界区，因为我们除了测试 hasReachedEOF 的值之外，还在改变 bytesAvailable、queueHead 和 _queue 的内容。
        synchronized(queueMonitor) {
            while (true) {
                if (ioException.isSome()) {
                    let e = ioException.getOrThrow()
                    ioException = None
                    throw e
                }

                if (bytesAvailable == 0) {
                    // 如果到达文件末尾，则返回 None
                    if (hasReachedEOF) {
                        return None
                    }

                    // 否则，我们等待队列获取到一些数据
                    if (threaded) {
                        queueMonitor.notify()
                        readIsWaiting = true
                        queueMonitor.wait()
                        readIsWaiting = false
                        if (Thread.currentThread.hasPendingCancellation) {
                            return None
                        }
                    } else {
                        readIsWaiting = true

                        var ch: ?Byte
                        var wouldBlock: Bool
                        var mayBlock = true // 只第一次读时阻塞

                        do {
                            try {
                                (ch, wouldBlock) = read(mayBlock)
                                if (ch.isNone() && !wouldBlock) {
                                    return None
                                }
                            } catch (e: IOException) {
                                synchronized(queueMonitor) {
                                    ioException = e
                                    queueMonitor.notifyAll()
                                    queueMonitor.wait(timeout: 100 * Duration.millisecond)
                                }
                                return None
                            }

                            if (!wouldBlock) {
                                processChar(ch.getOrThrow())
                            }

                            // 读取不应在后续迭代中阻塞。如果剩余的缓冲套接字数据完全由 Telnet 命令序列组成，而没有“用户”数据，则可能会发生这种情况。
                            mayBlock = false
                        } while (bufferAvailable > 0 && bytesAvailable < queue.size - 1)

                        readIsWaiting = false
                    }

                    continue
                }

                let ch = queue[queueHead]
                queueHead++
                if (queueHead >= queue.size) {
                    queueHead = 0
                }

                bytesAvailable--

                if (bytesAvailable == 0 && threaded) {
                    queueMonitor.notify()
                }

                return ch
            }

            return None
        }
    }

    /**
     * 从输入流中读取数据放到 buffer 中。没有数据可读，返回 0
     *
     * @param buffer 存储数据的字节数组。
     * @return 读取的字节数
     * @throws IOException 如果读取底层流时发生错误。
     */
    public override func read(buffer: Array<UInt8>): Int64 {
        if (buffer.size < 1) {
            return 0
        }
        var length = buffer.size

        // 临界区，因为 run() 可能会改变 bytesAvailable
        synchronized(queueMonitor) {
            if (length > bytesAvailable) {
                length = bytesAvailable
            }
        }

        var cnt = 0
        while (let Some(ch) <- read()) {
            buffer[cnt] = ch
            cnt++
            if (cnt >= length) {
                break
            }
        }

        return cnt
    }

    func start(): Unit {
        if (!readerThread) {
            return
        }

        _isClosed = false
        threaded = true // 告诉 _processChar 我们正在运行线程
        this.thread = Some(spawn {
            run()
        })
    }

    public func isClosed(): Bool {
        return _isClosed
    }

    public func run() {
        var ch: ?Byte
        var wouldBlock: Bool

        try {
            while (!_isClosed && !Thread.currentThread.hasPendingCancellation) {
                try {
                    (ch, _) = read(true)
                    if (ch.isNone()) {
                        break
                    }
                } catch (e: IOException) {
                    synchronized(queueMonitor) {
                        ioException = e
                        queueMonitor.notifyAll()
                        queueMonitor.wait(timeout: 100 * Duration.millisecond)
                        continue
                    }
                } catch (re: Exception) {
                    close()
                    break
                }

                let notify = processChar(ch.getOrThrow())
                if (Thread.currentThread.hasPendingCancellation) {
                    break
                }

                // 如果缓冲区之前为空，则通知输入监听器
                if (notify) {
                    client.notifyInputListener()
                }
            }
        } catch (ioe: IOException) {
            synchronized(queueMonitor) {
                ioException = ioe
            }
            client.notifyInputListener()
        }

        synchronized(queueMonitor) {
            _isClosed = true
            hasReachedEOF = true
            queueMonitor.notify()
        }

        threaded = false
    }
}
