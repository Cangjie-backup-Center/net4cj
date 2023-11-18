package hnu.commons.net.io

from std import io.StringReader
from std import io.InputStream
from std import io.StringEncoding
from std import io.Endian
from std import io.CURRENT_ENDIAN
from std import sync.ReentrantMutex
from std import collection.ArrayList

public interface Reader {
    /**
     * read a character
     */
    func read(): Option<Char>

    /**
     * read a line
     */
    func readln(): Option<String>
}

public class CRLFLineReader <: Reader {
    protected let lock = ReentrantMutex()
    private static let CR = '\r'
    private static let LF = '\n'
    private let reader: StringReader<InputStream>

    public init(input: InputStream, encoding!: StringEncoding = UTF8, endian!: Endian = CURRENT_ENDIAN) {
        reader = StringReader(input, encoding: encoding, endian: endian)
    }

    public override func read() {
        synchronized(lock) {
            return reader.read()
        }
    }

    public override func readln() {
        let chars = ArrayList<Char>()
        var preWasCR = false

        synchronized(lock) {
            while (let Some(ch) <- reader.read()) {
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

extend StringReader<InputStream> <: Reader {}
