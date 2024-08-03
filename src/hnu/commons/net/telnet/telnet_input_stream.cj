package hnu.commons.net.telnet

from std import io.*
from std import socket.*

enum State {
    DATA | IAC | WILL | WONT | DO | DONT | SB | SE | CR | IAC_SB
}

public class TelnetInputStream<T> <: InputStream where T <: InputStream {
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
    protected var monitor: Monitor
    protected var client: TelnetClient
    protected var thread: ?Future<Unit>
    protected var ioException: ?IOException

    protected var suboption: Array<Int64>
    protected var suboptionCount: Int64 = 0
    protected let lock = ReentrantMutex()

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
        this.monitor = Monitor()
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

        synchronized(monitor) {
            hasReachedEOF = true
            _isClosed = true
            if (thread.isSome()) {
                thread.getOrThrow().cancel()
            }
            monitor.notifyAll()
        }
    }

    // synchronized(lock) 关键部分是为了防止 TelnetOutputStream 通过 telnet 客户端写入
    // 如果缓冲区之前为空，则返回 true。
    public func processChar(ch: Byte): Bool {

        // 关键部分，因为我们正在改变 bytesAvailable、queueTail 和 _queue 的内容。
        var bufferWasEmpty: Bool
        synchronized(monitor) {
            bufferWasEmpty = bytesAvailable == 0
            while (bytesAvailable >= queue.size - 1) {
                // 队列已满。需要等待才能向其中添加更多数据。
                if (!threaded) {
                    // 被要求将另一个角色添加到队列中，但队列已满，并且没有其他线程可以将其清空。抛出异常
                    throw Exception("Queue is full! Cannot process another character.");
                }
                monitor.notify()
                try {
                    monitor.wait()
                } catch (e: Exception) {
                    throw e
                }
            }

            // 如果我们还没有满，则需要这样做，但读取时会阻塞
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

    public func read(): ?Byte {
        // 关键部分，因为我们除了测试 hasReachedEOF 的值之外，还在改变 bytesAvailable、queueHead 和 _queue 的内容。
        synchronized(monitor) {
            while (true) {
                if (ioException.isSome()) {
                    let e = ioException.getOrThrow()
                    ioException = None
                    throw e
                }

                if (bytesAvailable == 0) {
                    // 如果到达文件末尾，则返回 EOF
                    if (hasReachedEOF) {
                        return None
                    }
                    // 否则，我们必须排队才能得到一些东西
                    if (threaded) {
                        monitor.notify()
                        readIsWaiting = true
                        monitor.wait()
                        readIsWaiting = false
                    } else {
                        readIsWaiting = true
                        var ch: Int16
                        var mayBlock = true // 只第一次读时阻塞

                        do {
                            try {
                                ch = read(mayBlock)

                                if (ch < 0) {
                                    if (ch != WOULD_BLOCK) {
                                        return None
                                    }
                                }
                            } catch (e: IOException) {
                                synchronized(monitor) {
                                    ioException = e
                                    monitor.notifyAll()
                                    try {
                                        monitor.wait(timeout: 100 * Duration.millisecond)
                                    } catch (interrupted: Exception) {
                                    }
                                }
                                return None
                            }

                            try {
                                if (ch != WOULD_BLOCK) {
                                    processChar(UInt8(ch & 0xff))
                                }
                            } catch (e: Exception) {
                                if (_isClosed) {
                                    return None
                                }
                            }

                            // 读取不应在后续迭代中阻塞。如果剩余的缓冲套接字数据完全由 Telnet 命令序列组成，而没有“用户”数据，则可能会发生这种情况。
                            mayBlock = false
                        } while (bufferAvailable > 0 && bytesAvailable < queue.size - 1)
                        // println(4)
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
                // 需要明确notify（）以便 available（）正常工作
                if (bytesAvailable == 0 && threaded) {
                    monitor.notify()
                }
                return ch
            }

            return None
        }
    }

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

    /**
     * 获取下一个数据字节。
     *
     * @param mayBlock 如果方法允许阻塞，则为 true
     * @return 数据的下一个字节，如果到达了线程末尾，则返回 -1 (EOF)；如果 mayBlock 为 false ，则返回 -2 (WOULD_BLOCK)
     */
    private func read(mayBlock: Bool): Int16 {
        var ch: Byte = 0

        while (true) {

            // 如果没有更多数据并且我们被告知不要阻塞，则仅返回 WOULD_BLOCK (-2)。
            if (!mayBlock && bufferAvailable <= 0) {
                return WOULD_BLOCK
            }

            // 否则，仅当到达流的末尾时才退出。
            if (let Some(byte) <- _read()) {
                ch = byte
            } else {
                return EOF
            }

            synchronized(monitor) {
                client.processAYTResponse()
            }

            client.spyRead(ch)

            match (receiveState) {
                case CR | DATA =>
                    match (receiveState) {
                        case CR => if (ch == 0) {
                            // 删除空值
                            continue
                        }
                        case _ => ()
                    }

                    if (ch == TelnetCommand.IAC) {
                        receiveState = IAC
                        continue
                    }

                    if (ch == b'\r') {
                        synchronized(monitor) {
                            if (client.requestedDont(TelnetOption.BINARY)) {
                                receiveState = CR
                            } else {
                                receiveState = DATA
                            }
                        }
                    } else {
                        receiveState = DATA
                    }

                case IAC =>
                    ()
                    if (ch == TelnetCommand.WILL) {
                        receiveState = WILL
                        continue
                    } else if (ch == TelnetCommand.WONT) {
                        receiveState = WONT
                        continue
                    } else if (ch == TelnetCommand.DO) {
                        receiveState = DO
                        continue
                    } else if (ch == TelnetCommand.DONT) {
                        receiveState = DONT
                        continue
                    } else if (ch == TelnetCommand.SB) {
                        suboptionCount = 0
                        receiveState = SB
                        continue
                    } else if (ch == TelnetCommand.IAC) {
                        receiveState = DATA
                    // 退出到封闭开关以从读取返回 IAC
                    } else if (ch == TelnetCommand.SE) {
                        receiveState = DATA
                        continue
                    } else {
                        receiveState = DATA
                        client.processCommand(Int64(ch)) // 通知用户
                        continue // 移动到下一个字符
                    }

                // 退出并从读取返回
                case WILL =>
                    synchronized(monitor) {
                        client.processWill(Int64(ch))
                        client.flushOutputStream()
                    }
                    receiveState = DATA
                    continue
                case WONT =>
                    synchronized(monitor) {
                        client.processWont(Int64(ch))
                        client.flushOutputStream()
                    }
                    receiveState = DATA
                    continue
                case DO =>
                    synchronized(monitor) {
                        client.processDo(Int64(ch))
                        client.flushOutputStream()
                    }
                    receiveState = DATA
                    continue
                case DONT =>
                    synchronized(monitor) {
                        client.processDont(Int64(ch))
                        client.flushOutputStream()
                    }
                    receiveState = DATA
                    continue
                case SB =>
                    ()
                    if (ch == TelnetCommand.IAC) {
                        receiveState = IAC_SB
                        continue
                    } else {
                        // 存储子选项 char
                        if (suboptionCount < suboption.size) {
                            suboption[suboptionCount] = Int64(ch)
                            suboptionCount++
                        }
                    }

                    receiveState = SB
                    continue;
                case IAC_SB => // 在 SB 阶段收到 IAC
                    if (ch == TelnetCommand.SE) {
                        synchronized(monitor) {
                            client.processSuboption(suboption, suboptionCount)
                            client.flushOutputStream()
                        }
                        receiveState = DATA
                        continue;
                    } else if (ch == TelnetCommand.IAC) {
                        // 删除重复的 IAC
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

        return Int16(ch)
    }

    /**
     * 将流中的下一个字节数读入数组并返回读取的字节数。如果已到达流末尾，则返回 -1。
     *
     * @param buffer 存储数据的字节数组。
     * @return 读取的字节数。如果已到达消息末尾，则返回 -1。
     * @throws IOException 如果读取底层流时发生错误。
     */
    public override func read(buffer: Array<UInt8>): Int64 {
        if (buffer.size < 1) {
            return 0
        }
        var length = buffer.size

        // 临界区，因为 run() 可能会改变 bytesAvailable
        synchronized(monitor) {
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
        var ch: Int16
        var _outerLoop = true
        try {
            while (!_isClosed && _outerLoop) {
                try {
                    ch = read(true)
                    if (ch < 0) {
                        break
                    }
                } catch (e: IOException) {
                    synchronized(monitor) {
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
                    close()
                    _outerLoop = false
                    break
                }

                var notify = false
                try {
                    notify = processChar(UInt8(ch & 0xff))
                } catch (e: Exception) {
                    if (_isClosed) {
                        _outerLoop = false
                        break
                    }
                }

                // 如果缓冲区之前为空，则通知输入监听器
                if (notify) {
                    client.notifyInputListener();
                }
            }
        } catch (ioe: IOException) {
            synchronized(monitor) {
                ioException = ioe
            }
            client.notifyInputListener()
        }

        synchronized(monitor) {
            _isClosed = true
            hasReachedEOF = true
            monitor.notify()
        }

        threaded = false
    }
}
