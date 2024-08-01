package hnu.commons.net.telnet


/**
 * 包装输出流。
 * 在二进制模式下，唯一的转换是将 IAC 加倍。
 * 在 ASCII 模式下，如果 convertCRtoCRLF 为真，则任何 CR 都会转换为 CRLF。IAC 会加倍。此外，裸 LF 会转换为 CRLF，裸 CR 会转换为 CR\0
 */
public class TelnetOutputStream <: OutputStream {
    private var client: TelnetClient

    private var convertCRtoCRLF = true
    private var lastWasCR: Bool = false

    public init(client: TelnetClient) {
        this.client = client
    }

    /** 关闭流 */
    public func close() {
        client.closeOutputStream()
    }

    /** 刷新流 */
    public override func flush() {
        client.flushOutputStream()
    }

    /**
     * 将字节数组写入流。
     *
     * @param buffer 要写入的字节数组。
     * @throws IOException 如果在写入底层流时发生错误。
     */
    public override func write(buffer: Array<Byte>) {
        write(buffer, 0, buffer.size)
    }

    /**
     * 从给定偏移量开始将字节数组中的一定数目的字节写入流中。
     *
     * @param buffer 要写入的字节数组。
     * @param offset 开始复制数据的数组偏移量。
     * @param length 要写入的字节数。
     * @throws IOException 如果在写入底层流时发生错误。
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
     * 将一个字节写入流。
     *
     * @param ch 要写入的字节。
     * @throws IOException 如果在写入底层流时发生错误。
     */
    public func write(_ch: UInt8): Unit {
        var ch = _ch
        let lock = ReentrantMutex()
        synchronized (lock) {
            ch &= 0xff;

            if (client.requestedWont(TelnetOption.BINARY)) 
            {
                if (lastWasCR) {
                    if (convertCRtoCRLF) {
                        client.sendByte(b'\n')
                        if (ch == b'\n') 
                        {
                            lastWasCR = false
                            return;
                        }
                    } 
                    else if (ch != b'\n') {
                        client.sendByte(b'\0') 
                    }
                }
                match(ch) {
                case b'\r' =>
                    client.sendByte(b'\r');
                    lastWasCR = true;
                case b'\n' =>
                    if (!lastWasCR) { 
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
            } 
            else if (ch == UInt8(TelnetCommand.IAC)) {
                client.sendByte(ch)
                client.sendByte(UInt8(TelnetCommand.IAC))
            } else {
                client.sendByte(ch)
            }
        }
    }
}
