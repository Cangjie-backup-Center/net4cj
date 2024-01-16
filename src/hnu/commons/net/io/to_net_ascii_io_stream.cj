package hnu.commons.net.io

from std import io.InputStream
from std import io.OutputStream

public class ToNetAsciiInputStream<T> <: InputStream where T <: InputStream {
    private let source: T
    private var lastByte: Byte = 0
    private var status: Int64

    private static let NOTHING_SPECIAL = 0;
    private static let LAST_WAS_CR = 1;
    private static let LAST_WAS_NL = 2;

    prop resource: T {
        get() {
            return source
        }
    }

    public init(source: T) {
        this.source = source
        status = NOTHING_SPECIAL
    }

    private func read(): ?Byte {
        if (status == LAST_WAS_NL) {
            status = NOTHING_SPECIAL
            return b'\n'
        }

        let b: Array<Byte> = [0]
        let len = source.read(b)
        if (len == 0) {
            return None
        }
        return match (b[0]) {
            case b'\r' =>
                status = LAST_WAS_CR
                b'\r'
            case b'\n' => if (status == LAST_WAS_CR) {
                status = NOTHING_SPECIAL
                b'\n'
            } else {
                status = LAST_WAS_NL
                b'\r'
            }
            case ch =>
                status = NOTHING_SPECIAL
                ch
        }
    }

    public override func read(buffer: Array<Byte>): Int64 {
        var cnt = 0
        let size = buffer.size

        while (let Some(ch) <- read()) {
            buffer[cnt] = ch
            cnt++
            if (cnt == size) {
                break
            }
        }

        return cnt
    }
}

public class ToNetAsciiOutputStream<T> <: OutputStream where T <: OutputStream {
    private var lastWasCr: Bool
    private let out: T

    prop resource: T {
        get() {
            return out
        }
    }

    public init(out: T) {
        this.out = out
        lastWasCr = false
    }

    private func write(byte: Byte): Unit {
        match (byte) {
            case b'\r' =>
                lastWasCr = true
                out.write([b'\r'])
            case b'\n' =>
                if (!lastWasCr) {
                    out.write([b'\r', b'\n'])
                } else {
                    out.write([b'\n'])
                }
                lastWasCr = false
            case _ =>
                lastWasCr = false
                out.write([byte])
        }
    }

    public override func write(buffer: Array<Byte>): Unit {
        for (b in buffer) {
            write(b)
        }
    }

    public override func flush() {
        if (lastWasCr) {
            lastWasCr = false
            out.write([b'\r'])
        }
        out.flush()
    }
}

extend ToNetAsciiInputStream<T> <: Resource where T <: Resource {
    public func isClosed(): Bool {
        return resource.isClosed()
    }

    public func close(): Unit {
        resource.close()
    }
}

extend ToNetAsciiOutputStream<T> <: Resource where T <: Resource {
    public func isClosed(): Bool {
        return resource.isClosed()
    }

    public func close(): Unit {
        resource.close()
    }
}
