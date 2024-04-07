package hnu.commons.net.io

from std import io.StringReader
from std import io.InputStream
from std import io.StringEncoding
from std import io.Endian
from std import io.CURRENT_ENDIAN
from std import sync.ReentrantMutex
from std import collection.ArrayList

// public interface Reader {
//     /**
//      * read a character
//      */
//     func read(): Option<Char>

//     /**
//      * read a line
//      */
//     func readln(): Option<String>
// }

public class CRLFLineReader<T> /* <: Reader */ where T <: InputStream {
    protected let lock = ReentrantMutex()
    private static let CR = '\r'
    private static let LF = '\n'
    let source: T

    public init(input: T) {
        this.source = input
    }

    public func read(): ?Char {
        let b: Array<Byte> = [0]
        let len = source.read(b)
        if (len == 0) {
            return None
        }
        return Char(b[0])
    }

    public func readln() {
        let chars = ArrayList<Char>()
        var preWasCR = false

        synchronized(lock) {
            while (let Some(ch) <- read()) {
                if (preWasCR && ch == LF) {
                    chars.remove(chars.size - 1)
                    return String(chars)
                }
                chars.append(ch)
                preWasCR = ch == CR
            }
        }

        if (chars.isEmpty()) {
            return None<String>
        }
        return String(chars)
    }
}

extend CRLFLineReader<T> <: Resource where T <: Resource {
    public func isClosed(): Bool {
        return source.isClosed()
    }

    public func close(): Unit {
        source.close()
    }
}

// extend StringReader<InputStream> <: Reader {}
