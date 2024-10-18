package commonsNet.io

import std.io.InputStream
import std.io.OutputStream
import std.os.getEnv

@When[os == "Windows"]
const LINE_SEPARATOR = "\r\n"

@When[os != "Windows"]
const LINE_SEPARATOR = "\n"

let NO_CONVERESION: Bool = "\r\n" == LINE_SEPARATOR


/**
* 将NetAscii换行符转换为本地换行符
*/
public class FromNetAsciiInputStream<T> <: InputStream where T <: InputStream {
    private let source: T
    private var cache: ?Byte

    private var remainSerparator: Int64

    prop resource: T {
        get() {
            return source
        }
    }
    public init(source: T) {
        this.source = source
        cache = None
        remainSerparator = 0
    }

    private func read(): ?Byte {
        if (remainSerparator > 0) {
            let b = LINE_SEPARATOR[LINE_SEPARATOR.size - remainSerparator]
            remainSerparator--
            return b
        }

        let buf: Array<Byte> = [0]

        if (cache.isNone()) {
            let len = source.read(buf)
            if (len == 0) {
                return None
            }
            cache = buf[0]
        }

        let b = cache
        let len = source.read(buf)
        cache = if (len == 0) {
            None
        } else {
            buf[0]
        }
        if (b == b'\r' && (cache ?? 0) == b'\n') {
            cache = None
            remainSerparator = LINE_SEPARATOR.size - 1
            return LINE_SEPARATOR[0]
        }

        return b
    }

    public override func read(buffer: Array<Byte>): Int64 {
        if (NO_CONVERESION) {
            return source.read(buffer)
        }

        var cnt = 0
        while (let Some(b) <- read()) {
            buffer[cnt] = b
            cnt++
            if (cnt == buffer.size) {
                break
            }
        }
        return cnt
    }
}

/**
* 将NetAscii换行符转换为本地换行符
*/
public class FromNetAsciiOutputStream<T> <: OutputStream where T <: OutputStream {
    private let out: T

    var lastWasCr: Bool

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
            case b'\r' => lastWasCr = true
            case b'\n' =>
                if (lastWasCr) {
                    out.write(LINE_SEPARATOR.toArray())
                } else {
                    out.write([b'\n'])
                }
                lastWasCr = false
            case ch =>
                if (lastWasCr) {
                    out.write([b'\r'])
                }
                out.write([ch])
                lastWasCr = false
        }
    }

    public override func write(buffer: Array<Byte>): Unit {
        if (NO_CONVERESION) {
            out.write(buffer)
        } else {
            for (b in buffer) {
                write(b)
            }
        }
    }

    public override func flush(): Unit {
        out.flush()
    }
}

extend<T> FromNetAsciiInputStream<T>  <: Resource where T <: Resource {
    public func isClosed(): Bool {
        return resource.isClosed()
    }

    public func close(): Unit {
        resource.close()
    }
}

extend<T> FromNetAsciiOutputStream<T> <: Resource where T <: Resource {
    public func isClosed(): Bool {
        return resource.isClosed()
    }

    public func close(): Unit {
        if (!NO_CONVERESION && lastWasCr) {
            lastWasCr = false
            resource.write([b'\r'])
        }
        resource.close()
    }
}
