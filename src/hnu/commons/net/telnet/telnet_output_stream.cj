package hnu.commons.net.telnet


/**
 * Wraps an output stream.
 * <p>
 * In binary mode, the only conversion is to double IAC.
 * </p>
 * <p>
 * In ASCII mode, if convertCRtoCRLF is true (currently always true), any CR is converted to CRLF. IACs are doubled. Also, a bare LF is converted to CRLF and a
 * bare CR is converted to CR\0
 * </p>
 */
public class TelnetOutputStream <: OutputStream {
    private var client: TelnetClient
    // TODO there does not appear to be any way to change this value - should it be a ctor parameter?
    private var convertCRtoCRLF = true
    private var lastWasCR: Bool = false

    public init(client: TelnetClient) {
        this.client = client
    }

    /** Closes the stream. */
    public func close() {
        client.closeOutputStream()
    }

    /** Flushes the stream. */
    public override func flush() {
        client.flushOutputStream()
    }

    /**
     * Writes a byte array to the stream.
     *
     * @param buffer The byte array to write.
     * @throws IOException If an error occurs while writing to the underlying stream.
     */
    public override func write(buffer: Array<Byte>) {
        write(buffer, 0, buffer.size)
    }

    /**
     * Writes a number of bytes from a byte array to the stream starting from a given offset.
     *
     * @param buffer The byte array to write.
     * @param offset The offset into the array at which to start copying data.
     * @param length The number of bytes to write.
     * @throws IOException If an error occurs while writing to the underlying stream.
     */
    public func write(buffer: Array<Byte>, _offset: Int64, _length: Int64) {
        var offset = _offset
        var length = _length
        let lock = ReentrantMutex()
        synchronized (lock) {
            while (length > 0) {
                write(buffer[offset])
                offset++
                length--
            }
        }
    }

    /**
     * Writes a byte to the stream.
     *
     * @param ch The byte to write.
     * @throws IOException If an error occurs while writing to the underlying stream.
     */
    public func write(_ch: UInt8): Unit {
        var ch = _ch
        let lock = ReentrantMutex()
        synchronized (lock) {
            ch &= 0xff;

            if (client.requestedWont(TelnetOption.BINARY)) // i.e. ASCII
            {
                if (lastWasCR) {
                    if (convertCRtoCRLF) {
                        client.sendByte(b'\n')
                        if (ch == b'\n') // i.e. was CRLF anyway
                        {
                            lastWasCR = false
                            return;
                        }
                    } // __convertCRtoCRLF
                    else if (ch != b'\n') {
                        client.sendByte(b'\0') // RFC854 requires CR NUL for bare CR
                    }
                }
                match(ch) {
                case b'\r' =>
                    client.sendByte(b'\r');
                    lastWasCR = true;
                case b'\n' =>
                    if (!lastWasCR) { // convert LF to CRLF
                        client.sendByte(b'\r');
                    }
                    client.sendByte(ch);
                    lastWasCR = false;
                case 255u8 =>
                    client.sendByte(UInt8(TelnetCommand.IAC))
                    client.sendByte(UInt8(TelnetCommand.IAC))
                    lastWasCR = false;
                case _ =>
                    client.sendByte(ch)
                    lastWasCR = false
                }
            } // end ASCII
            else if (ch == UInt8(TelnetCommand.IAC)) {
                client.sendByte(ch)
                client.sendByte(UInt8(TelnetCommand.IAC))
            } else {
                client.sendByte(ch)
            }
        }
    }
}
