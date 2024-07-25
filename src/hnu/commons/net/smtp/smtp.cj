package hnu.commons.net.smtp

from std import io.InputStream
from std import io.OutputStream
from std import io.BufferedInputStream
from std import io.BufferedOutputStream
from std import io.StringWriter
from std import io.StringReader
from std import collection.ArrayList
from std import convert.Parsable
import hnu.commons.net.SocketClient
import hnu.commons.net.ProtocolCommandSupport 
import hnu.commons.net.ProtocolCommandListener
import hnu.commons.net.MalformedServerReplyException
import hnu.commons.net.io.CRLFLineReader
import hnu.commons.net.util.NetConstants

public open class SMTP <: SocketClient {
    public static let DEFAULT_PORT = 25
    private static let DEFAULT_ENCODING = "ISO-8859-1"
    protected var encoding: String = ""
    protected var _commandSupport_:? ProtocolCommandSupport = None
    var reader:? StringReader<InputStream> = None
    var writer:? StringWriter<OutputStream> = None
    private var replyCode: Int64 = 0
    private var replyLines: ?ArrayList<String> = None
    private var newReplyString: Bool = false
    private var replyString: String = ""

    public init() {
        SMTP("ISO-8859-1")
    }

    public SMTP(encoding: String) {
        this._defaultPort_ = 25
        this.replyLines = ArrayList()
        this.newReplyString = false
        this.replyString = ""
        this._commandSupport_ = ProtocolCommandSupport(this)
        this.encoding = encoding
    }

    private func sendCommand(command: String, args:? String, includeSpace: Bool): Int64 {
        var __commandBuffer = StringBuilder()
        __commandBuffer.append(command)
        if (args.isSome()) {
            if (includeSpace) {
                __commandBuffer.append(' ')
            }

            __commandBuffer.append(args)
        }

        __commandBuffer.append("\r\n")
        var message = __commandBuffer.toString()
        this.writer.getOrThrow().write(message)
        this.writer.getOrThrow().flush()
        this.fireCommandSent(command, message)
        return this.getReply()
    }

    private func sendCommand(command: Int64, args: String, includeSpace: Bool): Int64 {
        return this.sendCommand(SMTPCommand.getCommand(command), args, includeSpace)
    }

    protected func _connectAction_(){
        super._connectAction_()
        this.reader = CRLFLineReader(StringReader(this._input_))
        this.writer = StringWriter(this._output_)
        this.getReply()
    }

    public func disconnect(){
        super.disconnect()
        this.reader = None
        this.writer = None
        this.replyString = ""
        this.replyLines.clear()
        this.newReplyString = false
    }

    public func sendCommand(command: String, args: String): Int64 {
        return this.sendCommand(command, args, true)
    }

    public func sendCommand(command: Int, args: String) :Int64 {
        return this.sendCommand(SMTPCommand.getCommand(command), args)
    }

    public func sendCommand(command: String): Int64 {
        return this.sendCommand(command, "")
    }

    public func sendCommand(command: Int64) :Int64 {
        return this.sendCommand(command, "")
    }

    public func getReplyCode(): Int64{
        return this.replyCode
    }

    public func getReply(): Int64{
        this.newReplyString = true;
        this.replyLines.clear();
        var line = this.reader.getOrThrow().readln()
        if (line.isNone()) {
            throw SMTPConnectionClosedException("Connection closed without indication.")
        } else {
            var nline = line.getOrThrow()
            var length = nline.toRuneArray().size
            if (length < 3) {
                throw MalformedServerReplyException("Truncated server reply: " + nline)
            } else {
                try {
                    var code = (nline.toRuneArray()[0:3]).toString()
                    this.replyCode = Int64.parse(code)
                } catch (var4: Exception) {
                    throw MalformedServerReplyException("Could not parse response code.\nServer Reply: " + nline)
                }

                this.replyLines.append(nline)
                if (length > 3 && nline.toRuneArray()[3] == '-') {
                    do {
                        do {
                            do {
                                var line = this.reader.getOrThrow().readln()
                                if (line.isNone()) {
                                    throw SMTPConnectionClosedException("Connection closed without indication.")
                                }
                                var nline = line.getOrThrow()
                                this.replyLines.append(nline)
                            } while(nline.toRuneArray().size < 4)
                        } while(nline.toRuneArray()[3] == '-')
                    } while(!nline.toRuneArray()[0].isAsciiNumber())
                }

                this.fireReplyReceived(this.replyCode, this.getReplyString())
                if (this.replyCode == 421) {
                    throw SMTPConnectionClosedException("SMTP response 421 received.  Server closed connection.");
                } else {
                    return this.replyCode;
                }
            }
        }
    }

    public func getReplyStrings(): Array<String> {
        return this.replyLines.toArray()
    }

    public func getReplyString(): String {
        if (!this.newReplyString) {
            return this.replyString
        } else {
            var buffer = StringBuilder()
            var var2 = this.replyLines.iterator()

            while(var2.next().isSome()) {
                var line = var2.next().getOrThrow()
                buffer.append(line)
                buffer.append("\r\n")
            }

            this.newReplyString = false
            this.replyString = buffer.toString()
            return this.replyString
        }
    }

    public func helo(hostname: String) :Int64 {
        return this.sendCommand(0, hostname)
    }

    public func mail(reversePath: String) :Int64 {
        return this.sendCommand(1, reversePath, false)
    }

    public func rcpt(forwardPath: String) :Int64 {
        return this.sendCommand(2, forwardPath, false)
    }

    public func data() :Int64 {
        return this.sendCommand(3)
    }

    public func send(reversePath: String) :Int64 {
        return this.sendCommand(4, reversePath)
    }

    public func soml(reversePath: String) :Int64 {
        return this.sendCommand(5, reversePath)
    }

    public func saml(reversePath: String) :Int64 {
        return this.sendCommand(6, reversePath)
    }

    public func rset() :Int64 {
        return this.sendCommand(7)
    }

    public func vrfy(user: String) :Int64 {
        return this.sendCommand(8, user)
    }

    public func expn(name: String) :Int64 {
        return this.sendCommand(9, name)
    }

    public func help() :Int64 {
        return this.sendCommand(10)
    }

    public func help(command: String) :Int64 {
        return this.sendCommand(10, command)
    }

    public func noop() :Int64 {
        return this.sendCommand(11)
    }

    public func turn() :Int64 {
        return this.sendCommand(12)
    }

    public func quit() :Int64 {
        return this.sendCommand(13)
    }

    public func removeProtocolCommandistener(listener: ProtocolCommandListener) {
        this.removeProtocolCommandListener(listener)
    }

    protected func getCommandSupport(): ?ProtocolCommandSupport {
        return this._commandSupport_
    }
}
