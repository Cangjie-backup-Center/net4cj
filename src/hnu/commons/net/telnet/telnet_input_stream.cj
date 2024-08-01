package hnu.commons.net.telnet

from std import io.*
from std import socket.*

enum State {
    | DATA | IAC | WILL| WONT | DO | DONT| SB | SE | CR | IAC_SB
}

public class TelnetInputStream<T> <: InputStream where T<: InputStream{
    /** 已到达文件结尾 */
    protected static let EOF = -1

    /** 读取阻塞 */
    protected static let WOULD_BLOCK = -2

    protected var hasReachedEOF: Bool 
    protected var _isClosed: Bool
    protected var readIsWaiting: Bool
    private var receiveState: State
    protected var queueHead: Int64
    protected var queueTail: Int64
    protected var bytesAvailable: Int64

    protected var queue: Array<Int64>
    protected var monitor: Monitor
    protected var client: TelnetClient
    protected var thread: ?Future<Unit>
    protected var ioException: ?IOException

    protected var suboption: Array<Int64>
    protected var suboptionCount: Int64 = 0
    protected let lock = ReentrantMutex()

    protected var threaded: Bool

    protected var _input: BufferedInputStream<T>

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
        this.thread = None
    }

    public func available(): Int64 {
        // 临界区，因为 run() 可能会改变 bytesAvailable
        synchronized (monitor) {
            if (threaded) { // 运行线程时不得调用 super.available：NET-466
                return bytesAvailable;
            }
            return bytesAvailable
        }
    }

    public func close(): Unit {
        // 完全忽略线程可能仍在运行的事实。
        // 我们不能通过等待线程终止来阻塞此关闭，因为几乎没有 JVM 会真正从 Interrupt() 方法中断系统 read()。
        (_input as Resource)?.close()

        synchronized (monitor) {
            hasReachedEOF = true
            _isClosed = true
            if (thread.isSome()) {
                thread.getOrThrow().cancel()
            }
            monitor.notifyAll()
        }

    }

    /** 返回 false。不支持标记。 */
    public func markSupported(): Bool {
        return false
    }

    // synchronized(lock) 关键部分是为了防止 TelnetOutputStream 通过 telnet 客户端写入
    // 如果缓冲区之前为空，则返回 true。
    public func processChar(ch: Int64): Bool {
        // 关键部分，因为我们正在改变 bytesAvailable、queueTail 和 _queue 的内容。
        var bufferWasEmpty: Bool
        synchronized (monitor) {
            bufferWasEmpty = bytesAvailable == 0;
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

    public func read(): Int64 {
        // 关键部分，因为我们除了测试 hasReachedEOF 的值之外，还在改变 bytesAvailable、queueHead 和 _queue 的内容。
        synchronized (monitor) {
            while(true){
                if (ioException.isSome()) {
                    let e = ioException.getOrThrow()
                    ioException = None
                    throw e
                }
                // print("bytesAvailable=")
                // println(bytesAvailable)
                if (bytesAvailable == 0) {
                    // 如果到达文件末尾，则返回 EOF
                    if (hasReachedEOF) {
                        return EOF
                    }
                    // 否则，我们必须排队才能得到一些东西
                    if (threaded) {
                        // println(2)
                        // monitor.unlock()
                        monitor.notify()
                        try {
                            readIsWaiting = true
                            monitor.wait()
                            readIsWaiting = false
                        } catch (e: Exception) {
                            throw Exception("Fatal thread interruption during read.")
                        }
                    } else {
                        // println(3)
                        // alreadyread = false;
                        readIsWaiting = true
                        var ch: Int64
                        var mayBlock = true // 第一次只读时阻塞

                        do {
                            try {
                                ch = read(mayBlock)
                                if (ch < 0) { 
                                    if (Int64(ch) != WOULD_BLOCK) {
                                        return Int64(ch)
                                    }
                                }
                            } catch (e: IOException) {
                                synchronized (monitor) {
                                    ioException = e;
                                    monitor.notifyAll()
                                    try {
                                        monitor.wait(timeout: 100 * Duration.millisecond)
                                    } catch (interrupted: Exception) {

                                    }
                                }
                                return EOF;
                            }
                            // println(ch)
                            try {
                                if (Int64(ch) != WOULD_BLOCK) {
                                    processChar(Int64(ch))
                                }
                            } catch (e: Exception) {
                                if (_isClosed) {
                                    return EOF
                                }
                            }

                            // 读取不应在后续迭代中阻塞。如果剩余的缓冲套接字数据完全由 Telnet 命令序列组成，而没有“用户”数据，则可能会发生这种情况。
                            mayBlock = false
                            // print("bytesAvailable=")
                            // println(bytesAvailable)

                        }
                        while (bytesAvailable < queue.size - 1)
                        // println(4)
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
                // 需要明确通知（）以便 available（）正常工作
                if (bytesAvailable == 0 && threaded) {
                    monitor.notify()
                }
                return ch
            
            }
        }
        return 0
    }

    /**
     * 获取下一个数据字节。
     *
     * @param mayBlock 如果方法允许阻塞，则为 true
     * @return 数据的下一个字节，如果到达了线程末尾，则返回 -1 (EOF)；如果 mayBlock 为 false ，则返回 -2 (WOULD_BLOCK)
     */
    private func read(mayBlock: Bool): Int64 {
        var ch: UInt8 = 0

        while (true) {

            // 如果没有更多数据并且我们被告知不要阻塞，则仅返回 WOULD_BLOCK (-2)。
            if (!mayBlock && bytesAvailable == 0) {
                return WOULD_BLOCK
            }
            // 否则，仅当到达流的末尾时才退出。
            var buf = Array<UInt8>(1, item:0)
            var re = _input.read(buf)
            ch  = buf[0]
            // println(String(Char(ch)))
            if (ch < 0 || re == 0) {
                return EOF
            }

            ch = ch & 0xff

            synchronized (monitor) {
                client.processAYTResponse()
            }

            client.spyRead(UInt8(ch))

            match(receiveState) {
            case CR =>
                if (UInt8(ch) == b'\0') {
                    // 删除空值
                    continue
                }

            case DATA =>
                if (ch == 255) {
                    receiveState = IAC
                    continue
                }

                if (UInt8(ch) == b'\r') {
                    synchronized (monitor) {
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
                case 250=>
                    suboptionCount = 0
                    receiveState = SB
                    continue;
                case 255=>
                    receiveState = DATA
                    break; // 退出到封闭开关以从读取返回 IAC
                case 240=>           
                    receiveState = DATA
                    continue
                case _ =>
                    receiveState = DATA
                    client.processCommand(Int64(ch)) // 通知用户
                    continue; // 移动到下一个字符
                }
                break; // 退出并从读取返回
            case WILL =>
                synchronized (monitor) {
                    client.processWill(Int64(ch))
                    client.flushOutputStream()
                }
                receiveState = DATA
                continue
            case WONT =>
                synchronized (monitor) {
                    client.processWont(Int64(ch))
                    client.flushOutputStream()
                }
                receiveState = DATA
                continue
            case DO =>
                synchronized (monitor) {
                    client.processDo(Int64(ch))
                    client.flushOutputStream()
                }
                receiveState = DATA
                continue
            case DONT =>
                synchronized (monitor) {
                    client.processDont(Int64(ch))
                    client.flushOutputStream()
                }
                receiveState = DATA
                continue
            case SB =>
                match (ch) {
                case 255=>
                    receiveState = IAC_SB
                    continue;
                case _ =>
                    // 存储子选项 char
                    if (suboptionCount < suboption.size) {
                        suboptionCount++
                        suboption[suboptionCount] = Int64(ch)
                    }
                    break;
                }
                receiveState = SB
                continue;
            case IAC_SB => // 在 SB 阶段收到 IAC
                match (ch) {
                case 240=>
                    synchronized (monitor) {
                        client.processSuboption(suboption, suboptionCount)
                        client.flushOutputStream()
                    }
                    receiveState = DATA
                    continue;
                case 255=>          // 删除重复的 IAC
                    if (suboptionCount < suboption.size) {
                        suboptionCount++
                        suboption[suboptionCount] = Int64(ch)
                    }
                    break;
                case _ => 
                    break
                }
                receiveState = SB
                continue
            case _ =>
                continue
            }
            break
        }

        return Int64(ch)
    }

    /**
     * 将流中的下一个字节数读入数组并返回读取的字节数。如果已到达流末尾，则返回 -1。
     *
     * @param buffer 存储数据的字节数组。
     * @return 读取的字节数。如果已到达消息末尾，则返回 -1。
     * @throws IOException 如果读取底层流时发生错误。
     */
    public override func read(buffer: Array<UInt8>): Int64 {
        return read(buffer, 0, buffer.size)
    }

    /**
     * 将流中的下一个字节数读入数组并返回读取的字节数。如果已到达消息末尾，则返回 -1。
     * 字符存储在数组中，从给定的偏移量开始，直到指定的长度。
     *
     * @param buffer 存储数据的字节数组。
     * @param offset 数组中开始存储数据的偏移量。
     * @param length 要读取的字节数。
     * @return 读取的字节数。如果已到达流末尾，则返回 -1。
     * @throws IOException 如果读取底层流时发生错误。
     */
    public func read(buffer: Array<Byte>, _offset: Int64, _length: Int64): Int64 {

        // print("first: bytesAvailable=")
        // println(bytesAvailable)
        var offset = _offset
        var length = _length
        var ch: Int64
        var off: Int64

        if (length < 1) {
            return 0
        }

        // 临界区，因为 run() 可能会改变 bytesAvailable
        synchronized (monitor) {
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

        return offset - off;
    }


    func start(): Unit {
        _isClosed = false
        threaded = true // 告诉 _processChar 我们正在运行线程
        this.thread = Some(spawn{
            run()
        })
    }

    public func isClosed(): Bool {
        return _isClosed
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
                    synchronized (monitor) {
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
                    notify = processChar(ch);
                } catch (e :Exception) {
                    if (_isClosed) {
                        _outerLoop = false
                        break
                    }
                }

                // 如果缓冲区之前为空，则通知输入监听器
                if (notify) {
                    client.notifyInputListener();
                }
                // print("run:bytesAvailable=")
                // println(bytesAvailable)
            }
        } catch (ioe: IOException) {
            synchronized (monitor) {
                ioException = ioe
            }
            client.notifyInputListener()
        }

        synchronized (monitor) {
            _isClosed = true 
            hasReachedEOF = true
            monitor.notify()
        }

        threaded = false;
    }
}

