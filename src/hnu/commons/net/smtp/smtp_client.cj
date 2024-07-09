package hnu.commons.net.smtp


public open class SMTPClient <: SMTP {
    public init() {
    }

    public SMTPClient(encoding: String) {
        super(encoding)
    }

    public func completePendingCommand(): Bool {
        return SMTPReply.isPositiveCompletion(this.getReply())
    }

    public func login(hostname: String): Bool {
        return SMTPReply.isPositiveCompletion(this.helo(hostname))
    }

    public func login(): Bool{
        var host = this.getLocalAddress()
        var name = host.hostName
        if (name.isNone()) {
            return false
        } else {
            return SMTPReply.isPositiveCompletion(this.helo(name.getOrThrow()))
        }
    }

    public func setSender(path: RelayPath): Bool {
        return SMTPReply.isPositiveCompletion(this.mail(path.toString()))
    }

    public func setSender(address: String): Bool {
        return SMTPReply.isPositiveCompletion(this.mail("<" + address + ">"))
    }

    public func addRecipient(path: RelayPath): Bool {
        return SMTPReply.isPositiveCompletion(this.rcpt(path.toString()))
    }

    public func addRecipient(address: String): Bool {
        return SMTPReply.isPositiveCompletion(this.rcpt("<" + address + ">"))
    }

    public func sendMessageData(): ?StringWriter<OutputStream> {
        if (!SMTPReply.isPositiveIntermediate(this.data())) {
            None
        } else{
            this.writer
        }
    }

    public func sendShortMessageData(message: String): Bool {
        var writer = this.sendMessageData()
        var var3: Exception

        var var4: Bool
        try {
            if (writer.isSome()) {
                writer.getOrThrow().write(message)
                return this.completePendingCommand()
            }

            var4 = false;
        } catch (var14: Exception) {
            var3 = var14
            throw var14
        } 

        return var4
    }

    public func sendSimpleMessage(sender: String, recipient: String, message: String): Bool {
        if (!this.setSender(sender)) {
            return false
        } else {
             if (!this.addRecipient(recipient)){
                return false
             } 
             else {
                return this.sendShortMessageData(message)
             }
        }
    }

    public func sendSimpleMessage(sender: String, recipients: Array<String>, message: String): Bool {
        var oneSuccess = false
        if (!this.setSender(sender)) {
            return false
        } else {    
            for(recipient in recipients){
                if (this.addRecipient(recipient)) {
                    oneSuccess = true
                }
            }

            if (!oneSuccess) {
                return false
            } else {
                return this.sendShortMessageData(message)
            }
        }
    }

    public func logout(): Bool {
        return SMTPReply.isPositiveCompletion(this.quit())
    }

    public func reset() : Bool {
        return SMTPReply.isPositiveCompletion(this.rset())
    }

    public func verify(username: String): Bool {
        var result = this.vrfy(username)
        return result == 250 || result == 251
    }

    public func listHelp(): ?String{
        if (SMTPReply.isPositiveCompletion(this.help())) {
            this.getReplyString()
        } else {
            None
        }
    }

    public func listHelp(command: String): ?String {
        if (SMTPReply.isPositiveCompletion(this.help(command))) {
            this.getReplyString()
        } else {
            None
        }
    }

    public func sendNoOp(): Bool {
        return SMTPReply.isPositiveCompletion(this.noop())
    }
}
