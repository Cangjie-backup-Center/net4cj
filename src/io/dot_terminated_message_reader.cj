package commonsNet.io

import std.sync.ReentrantMutex
import std.collection.LinkedList
import std.io.StringReader
import std.io.InputStream

/**
 * DotTerminatedMessageReader是一个用于从服务器读取消息的类，这些消息以单个点后跟<CR><LF>序列结尾
 * 
 * 在不表示消息结束但以点开头的行的开头出现两个点。各种互联网协议，如NNTP和POP3，都会产生这种类型的消息。\n
 * 这个类剔除以句点开始的行开头重复的句点，并确保您不能读到超过消息的末尾。\n
 * 只有DOT CR LF作为EOF。
 */
public class DotTerminatedMessageReader<T> <: Resource where T <: InputStream {
    private static let LF = r'\n'
    private static let CR = r'\r'
    private static let DOT = r'.'
    private let lock = ReentrantMutex()

    private let reader: StringReader<T>
    private let cache = LinkedList<Rune>()

    private var atBeginning = true
    private var eof = false
    private var seenCR = false

    /**
     * 包装一个输入源来创建一个DotTerminatedMessageReader实例
     * @param reader StringReader输入源
     */
    public init(reader: StringReader<T>) {
        this.reader = reader
    }

    private func _read(): ?Rune {
        if (cache.size > 0) {
            cache.popFirst()
        } else {
            reader.read()
        }
    }

    /**
     * 读取一个字符
     * @return 返回读取的字符，没有内容可读返回None
     */
    public func read(): ?Rune {
        synchronized(lock) {
            if (eof) {
                return None // Don't allow read past EOF
            }

            let _ch1 = _read()
            if (_ch1.isNone()) { // True EOF
                eof = true
                return None
            }
            let ch1 = _ch1.getOrThrow()

            if (atBeginning) {
                atBeginning = false
                if (ch1 == DOT) { // Have DOT
                    let _ch2 = _read()
                    if (_ch2.isNone()) {
                        eof = true
                        return ch1 // return the trailing DOT
                    }
                    let ch2 = _ch2.getOrThrow()
                    if (ch2 == DOT) {
                        // no need to reset as we want to lose the first DOT
                        return ch2 // i.e. DOT
                    } else if (ch2 == CR) {
                        let _ch3 = _read()
                        if (_ch3.isNone()) { // Still only DOT CR - should not happen
                            cache.append(ch2) // So CR is picked up next time
                            return ch1 // return the trailing DOT
                        }
                        let ch3 = _ch3.getOrThrow()
                        if (ch3 == LF) { // DOT CR LF
                            atBeginning = true
                            eof = true
                            return None
                        }

                        cache.append(ch2)
                        cache.append(ch3)
                        return ch1
                    }

                    cache.append(ch2)
                    return ch1
                } // have DOT
            } // atBeginning

            // Handle CRLF in normal flow
            if (seenCR) {
                seenCR = false
                if (ch1 == LF) {
                    atBeginning = true
                }
            }
            if (ch1 == CR) {
                seenCR = true
            }
            return ch1
        }
    }

    /**
     * 读取一行内容
     * @return 返回读取的一行字符串，没有内容可读返回None
     */
    public func readln(): ?String {
        let sb = StringBuilder()
        synchronized(lock) {
            while (let Some(c) <- read()) {
                if (c == LF && atBeginning) {
                    return sb.toString()[0..sb.size - 1]
                }
                sb.append(c)
            }
        }
        if (sb.size > 0) {
            return sb.toString()
        } else {
            return None
        }
    }

    /**
     * 结束读消息，但并不会实际关闭底层流，底层流仍然可以用于与服务器通信。
     * 
     * 如果尚未到达消息的末尾，则此方法将读取消息的其余部分，直到消息到达末尾，以便可以继续正确使用底层流与服务器进行通信。\n
     * 如果您没有读完消息，您必须关闭它，否则您的程序可能会挂起或行为不正常。
     */
    public override func close() {
        synchronized(lock) {
            if (!eof) {
                while (let Some(_) <- read()) {
                    // read to EOF
                }
            }
            eof = true
            atBeginning = false
        }
    }

    public override func isClosed() {
        return eof
    }
}
