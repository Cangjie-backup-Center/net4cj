package commonsNet.telnet

import std.io.OutputStream

/**
 * 包装输出流。
 *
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
        synchronized(client.lock) {
            for (b in buffer) {
                write(b)
            }
        }
    }

    /**
     * 将一个字节写入流。
     *
     * @param ch 要写入的字节。
     * @throws IOException 如果在写入底层流时发生错误。
     */
    public func write(ch: UInt8): Unit {
        synchronized(client.lock) {
            if (client.requestedWont(TelnetOption.BINARY)) {
                if (lastWasCR) {
                    if (convertCRtoCRLF) {
                        client.sendByte(b'\n')
                        if (ch == b'\n') {
                            lastWasCR = false
                            return;
                        }
                    } else if (ch != b'\n') {
                        client.sendByte(b'\0')
                    }
                }
                match (ch) {
                    case b'\r' =>
                        client.sendByte(b'\r');
                        lastWasCR = true
                    case b'\n' =>
                        if (!lastWasCR) {
                            client.sendByte(b'\r');
                        }
                        client.sendByte(ch);
                        lastWasCR = false
                    case 255u8 =>
                        client.sendByte(TelnetCommand.IAC)
                        client.sendByte(TelnetCommand.IAC)
                        lastWasCR = false
                    case _ =>
                        client.sendByte(ch)
                        lastWasCR = false
                }
            } else if (ch == UInt8(TelnetCommand.IAC)) {
                client.sendByte(ch)
                client.sendByte(TelnetCommand.IAC)
            } else {
                client.sendByte(ch)
            }
        }
    }
}
