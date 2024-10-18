package commonsNet.io

import std.io.StringWriter
import std.io.OutputStream
import std.io.IOException
import std.sync.ReentrantMutex

/**
 * DotTerminatedMessageWriter是一个用于向服务器写入消息的类，这些消息以单个点后跟<CR><LF>序列结尾
 * 
 * 在不表示消息结束但以点开头的行的开头出现两个点。各种互联网协议，如NNTP和POP3，都会产生这种类型的消息。\n
 * 这个类处理行开头的点为两个点，将换行转换为NETASCII换行，并在关闭时发送最后的消息终止符点和NETASCII换行序列。
 */
public class DotTerminatedMessageWriter<T> <: Resource where T <: OutputStream {
    private static let NOTHING_SPECIAL_STATE = 0
    private static let LAST_WAS_CR_STATE = 1
    private static let LAST_WAS_NL_STATE = 2

    private let lock = ReentrantMutex()

    private var state: Int64 = NOTHING_SPECIAL_STATE
    private let _writer: StringWriter<T>
    private var closed = false

    private prop writer: StringWriter<T> {
        get() {
            if (closed) {
                throw IOException("Invaild write after close.")
            }
            return _writer
        }
    }

    /**
     * 包装一个输出目标来创建一个DotTerminatedMessageWriter实例
     * @param writer StringWriter输出目标
     */
    public init(writer: StringWriter<T>) {
        _writer = writer
    }

    /**
     * 清空缓存区写入到目标
     */
    public func flush() {
        synchronized(lock) {
            writer.flush()
        }
    }

    /**
     * 结束写消息，清空缓存区写入到目标，但并不会实际关闭底层流，底层流仍然可以用于与服务器通信。
     */
    public override func close() {
        if (closed) {
            return
        }
        synchronized(lock) {
            if (closed) {
                return
            }
            if (state == LAST_WAS_CR_STATE) {
                writer.write('\n')
            } else if (state != LAST_WAS_NL_STATE) {
                writer.write("\r\n")
            }
            writer.write(".\r\n")
            writer.flush()
            closed = true
        }
    }

    public override func isClosed() {
        return closed
    }

    /**
     * 写入一个字符到输出目标
     * @param ch 要写入的字符
     */
    public func write(ch: Rune): Unit {
        synchronized(lock) {
            match (ch) {
                case '\r' =>
                    writer.write('\r')
                    state = LAST_WAS_CR_STATE
                case '\n' =>
                    if (state != LAST_WAS_CR_STATE) {
                        writer.write('\r')
                    }
                    writer.write('\n')
                    state = LAST_WAS_NL_STATE
                case _ =>
                    if (state == LAST_WAS_NL_STATE && ch == r'.') {
                        writer.write('.')
                    }
                    writer.write(ch)
                    state = NOTHING_SPECIAL_STATE
            }
        }
    }

    /**
     * 写入一个字符串到输出目标
     * @param s 要写入的字符串
     */
    public func write(s: String): Unit {
        let chs = s.toRuneArray()
        synchronized(lock) {
            for (ch in chs) {
                write(ch)
            }
        }
    }

    /**
     * 写入一个可以转字符串的类型到输出目标
     * @param s 要写入的内容
     */
    public func write(s: ToString): Unit {
        write(s.toString())
    }
}
