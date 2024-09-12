package commonsNet

import std.io.OutputStream
import std.console.Console

/**
 * 用于输出交互信息的命令监听器，可以指定目标输出流，是否屏蔽登录信息，为EOL添加标记，显示命令方向等。
 */
public class PrintCommandListener <: ProtocolCommandListener {
    private let writer: OutputStream
    private let nologin: Bool
    private let eolMarker: ?Rune
    private let directionMarker: Bool

    /**
     * 构造输出到标准输出的监听器
     */
    public init() {
        this(Console.stdOut)
    }

    /**
     * 构造输出到指定输出的监听器
     *
     * @param writer 输出目标
     */
    public init(writer: OutputStream) {
        this(writer, false)
    }

    /**
     * 构造输出到指定输出的监听器
     *
     * @param writer        输出目标
     * @param suppressLogin true则屏蔽登录信息
     */
    public init(writer: OutputStream, suppressLogin: Bool) {
        this(writer, suppressLogin, None)
    }

    /**
     * 构造输出到指定输出的监听器
     *
     * @param writer        输出目标
     * @param suppressLogin true则屏蔽登录信息
     * @param eolMarker     为EOL添加标记
     */
    public init(writer: OutputStream, suppressLogin: Bool, eolMarker: ?Rune) {
        this(writer, suppressLogin, eolMarker, false)
    }

    /**
     * 构造输出到指定输出的监听器
     *
     * @param writer        输出目标
     * @param suppressLogin true则屏蔽登录信息
     * @param eolMarker     为EOL添加标记
     * @param showDirection true则输出方向标记'>'和'<'
     */
    public init(writer: OutputStream, suppressLogin: Bool, eolMarker: ?Rune, showDirection: Bool) {
        this.writer = writer
        this.nologin = suppressLogin
        this.eolMarker = eolMarker
        this.directionMarker = showDirection
    }

    private func getPrintableString(msg: String) {
        if (eolMarker.isNone()) {
            return msg
        }
        if (let Some(pos) <- msg.indexOf(SocketClient.NETASCII_EOL)) {
            let sb = StringBuilder()
            sb.append(msg[0..pos])
            sb.append(eolMarker.getOrThrow())
            sb.append(msg[pos..])
            return sb.toString()
        }

        return msg
    }

    public override func protocolCommandSent(event: ProtocolCommandEvent) {
        if (directionMarker) {
            writer.write("> ".toArray())
        }
        if (nologin) {
            let cmd = event.command
            if ("PASS" == cmd.toAsciiUpper() || "USER" == cmd.toAsciiUpper()) {
                writer.write(cmd.toArray())
                writer.write(" *******\n".toArray()); // Don't bother with EOL marker for this!
            } else {
                let IMAP_LOGIN = "LOGIN"
                if (IMAP_LOGIN == cmd) { // IMAP
                    let msg = event.message
                    let size = msg.indexOf(IMAP_LOGIN).getOrDefault {0} + IMAP_LOGIN.size
                    writer.write(msg[0..size].toArray())
                    writer.write(" *******\n".toArray()) // Don't bother with EOL marker for this!
                } else {
                    writer.write(getPrintableString(event.message).toArray())
                }
            }
        } else {
            writer.write(getPrintableString(event.message).toArray())
        }
        writer.flush()
    }

    public override func protocolReplyReceived(event: ProtocolCommandEvent) {
        if (directionMarker) {
            writer.write("< ".toArray())
        }
        writer.write(event.message.toArray())
        writer.flush()
    }
}
