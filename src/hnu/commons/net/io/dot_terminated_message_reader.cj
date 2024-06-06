package hnu.commons.net.io

from std import sync.ReentrantMutex
from std import collection.LinkedList
import hnu.commons.net.util.NetConstants

public class DotTerminatedMessageReader<T> <: Resource where T <: InputStream {
    private static let LF = '\n'
    private static let CR = '\r'
    private static let DOT = '.'
    private let lock = ReentrantMutex()

    private let reader: StringReader<T>
    private let cache = LinkedList<Rune>()

    private var atBeginning = true
    private var eof = false
    private var seenCR = false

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

    public override func close() {
        synchronized(lock) {
            if (!eof) {
                while (let Some(_) <- _read()) {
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
