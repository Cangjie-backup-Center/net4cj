package commonsNet.smtp

import commonsNet.io.DotTerminatedMessageWriter
import std.net.StreamingSocket

/**
 *
 * SMTPClient封装了通过SMTP服务器发送文件所需的功能。此类处理与SMTP服务器交互的所有低级细节，并提供方便的高级接口。
 *
 * 与所有从SocketClient派生的类一样，在执行任何操作之前，必须首先使用connect连接到服务器，并在与服务器完全交互后断开连接。
 * 连接后，您需要检查SMTP回复代码，以查看连接是否成功。\n
 *
 * SMTPClient中方法的约定是，要么返回布尔值，要么返回其他值。
 * 布尔方法在SMTP服务器成功完成回复时返回true，在导致错误或失败的回复时返回false。
 * 返回布尔值以外的值的方法返回一个包含SMTP命令生成的更高级别数据的值，如果回复导致错误或失败，则返回None。
 * 如果要访问导致成功或失败的确切SMTP回复代码，则必须在成功或失败后调用getReplyCode。\n
 *
 * SMTP服务器可能会因各种原因选择提前关闭连接。
 * 当SMTPClient类接收到服务器连接对命令响应的SMTPReply.SERVICE_NOT_AVAILABLE时，将检测到提前关闭的SMTP连接，遇到该回复方法将抛出SMTPConnectionClosedException。
 * 当遇到SMTPConnectionClosedException时，必须使用disconnect()断开连接，以正确清理SMTPClient使用的系统资源。在断开连接之前，您可以使用getReplyCode和getReplyString检查最后的回复代码和文本。\n
 * 当从服务器接收到的回复与协议规范的偏离程度足以使其无法以有用的方式进行解释时，将抛出MalformedServerReplyException。
 */
public open class SMTPClient <: SMTP {

    /**
     * 接收当前命令的回复信息。 
     *
     * 至少有一个SMTPClient方法（sendMessageData）没有完成整个SMTP命令序列以完成事务。
     * 这些类型的命令需要程序员在收到肯定的中间命令后采取一些行动。在程序员代码完成其操作后，必须调用此方法来接收来自服务器的完成回复，并验证整个事务的成功。\n
     * 例如：\n
     * <pre>
     * if (let Some(writer) <- client.sendMessageData()) {
     *     let header = SimpleSMTPHeader("foobar@foo.com", "foo@foobar.com", "Re: Foo")
     *     writer.write(header.toString())
     *     writer.write("This is just a test")
     *     writer.close()
     *     if (!client.completePendingCommand()) // failure
     *         return false
     * } else {     // failure
     *     return false
     * }
     * </pre>
     *
     * @return 如果成功完成，则为true，否则为false。
     */
    public func completePendingCommand(): Bool {
        return SMTPReply.isPositiveCompletion(this.getReply())
    }

    /**
     * 通过发送带有给定主机名作为参数的HELO命令登录SMTP服务器。在执行任何邮件命令之前，您必须先登录。
     *
     * @param hostname 用来访问SMTP服务器的主机名。
     * @return 如果成功完成，则为true，否则为false。
     */
    public func login(hostname: String): Bool {
        return SMTPReply.isPositiveCompletion(this.helo(hostname))
    }

    /**
     * 通过发送HELO命令并将客户端主机名作为参数登录到SMTP服务器。在执行任何邮件命令之前，您必须先登录。
     *
     * @return 如果成功完成，则为true，否则为false。
     */
    public func login(): Bool {
        var host = this.getLocalAddress()
        // var name = host.hostName
        // if (name.isNone()) {
        //     name = host.toString()
        // }
        var name = host.toString()
        return SMTPReply.isPositiveCompletion(this.helo(name))
    }

    /**
     * 使用SMTP MAIL命令设置邮件的发件人，指定反向转发路径。在指定任何收件人之前，必须先设置发件人，否则邮件服务器将拒绝您的命令。
     *
     * @param path 指向发送方的反向转发路径。
     * @return 如果成功完成，则为true，否则为false。
     */
    public func setSender(path: RelayPath): Bool {
        return SMTPReply.isPositiveCompletion(this.mail(path.toString()))
    }

    /**
     * 使用SMTP MAIL命令设置邮件的发件人，指定发件人的电子邮件地址。在指定任何收件人之前，必须先设置发件人，否则邮件服务器将拒绝您的命令。
     *
     * @param address 发件人的电子邮件地址。
     * @return 如果成功完成，则为true，否则为false。
     */
    public func setSender(address: String): Bool {
        return SMTPReply.isPositiveCompletion(this.mail("<" + address + ">"))
    }

    /**
     * 使用SMTP RCPT命令为邮件添加收件人，指定转发路径。在指定任何收件人之前，必须先设置发件人，否则邮件服务器将拒绝您的命令。
     *
     * @param path 指向收件人的转发路径。
     * @return 如果成功完成，则为true，否则为false。
     */
    public func addRecipient(path: RelayPath): Bool {
        return SMTPReply.isPositiveCompletion(this.rcpt(path.toString()))
    }

    /**
     * 使用SMTP RCPT命令为邮件添加收件人，即收件人的电子邮件地址。在指定任何收件人之前，必须先设置发件人，否则邮件服务器将拒绝您的命令。
     *
     * @param address 收件人的电子邮件地址。
     * @return 如果成功完成，则为true，否则为false。
     */
    public func addRecipient(address: String): Bool {
        return SMTPReply.isPositiveCompletion(this.rcpt("<" + address + ">"))
    }

    /**
     * 发送SMTP DATA命令以准备发送电子邮件。
     *
     * 此方法返回一个可以写入消息的DotTerminatedMessageWriter实例。如果DATA命令失败，则返回None。\n
     * 在完成对返回的writer实例的写入并关闭它之前，不得向SMTP服务器发出任何命令（即调用任何其他方法）。SMTP协议使用与返回结果相同的流来发出命令。
     * 因此，返回的writer实际上直接写入SMTP连接。关闭写入程序后，可以执行新命令。如果你不遵守这些要求，你的程序将无法正常工作。\n
     * 您可以使用提供的SimpleSMTPHeader类来构造一个简单的标头。要构造更复杂的标头，您应该参考RFC 5322。
     * DotTerminatedMessageWriter负责将行首的点加倍，并在关闭时用一个点结束消息，所以你所要担心的就是写标题和消息。
     * 关闭返回的Writer后，您需要调用completePendingCommand()来完成事务，并从服务器回复中验证其成功或失败。
     *
     * @return 可以写入消息（包括标头）的DotTerminatedMessageWriter。如果命令失败，则返回None。
     */
    public func sendMessageData(): ?DotTerminatedMessageWriter<StreamingSocket> {
        if (!SMTPReply.isPositiveIntermediate(this.data())) {
            None
        } else {
            DotTerminatedMessageWriter(this.writer.getOrThrow())
        }
    }

    /**
     * 发送短消息的便捷方法。
     *
     * 此方法获取sendMessageData()返回的Writer，并将指定的String写入其中。写入消息后，此方法调用completePendingCommand()来完成事务并返回其成功或失败。
     *
     * @param message 要发送的短电子邮件。必须包括标头和正文，但不包括末尾的"."
     * @return 如果成功完成，则为true，否则为false。
     */
    public func sendShortMessageData(message: String): Bool {
        let writer = sendMessageData()
        if (writer.isNone()) {
            return false
        }
        try (w = writer.getOrThrow()) {
            w.write(message)
        }
        return completePendingCommand()
    }

    /**
     * 发送短电子邮件的便捷方法，无需明确设置发件人和收件人。
     *
     * 此方法使用setSender和addRecipient设置发件人和收件人，然后使用sendShortMessageData发送消息。
     *
     * @param sender    发件人的电子邮件地址。
     * @param recipient 收件人的电子邮件地址。
     * @param message   要发送的短电子邮件。必须包括标头和正文，但不包括末尾的"."
     * @return 如果成功完成，则为true，否则为false。
     */
    public func sendSimpleMessage(sender: String, recipient: String, message: String): Bool {
        if (!this.setSender(sender)) {
            return false
        }
        if (!this.addRecipient(recipient)) {
            return false
        }
        return this.sendShortMessageData(message)
    }

    /**
     * 发送短电子邮件的便捷方法，无需明确设置发件人和收件人。
     *
     * 此方法使用setSender和addRecipient设置发件人和收件人，然后使用sendShortMessageData发送消息。\n
     * 请注意，只要至少有一个addRecipient调用成功，该方法就会忽略调用addRecipient中的失败。如果无法成功添加收件人，则该方法将失败（并且不会尝试发送消息）
     *
     * @param sender     发件人的电子邮件地址。
     * @param recipients 收件人电子邮件地址数组。
     * @param message    要发送的短电子邮件。必须包括标头和正文，但不包括末尾的"."
     * @return 如果成功完成，则为true，否则为false。
     */
    public func sendSimpleMessage(sender: String, recipients: Array<String>, message: String): Bool {
        var oneSuccess = false
        if (!this.setSender(sender)) {
            return false
        }
        for (recipient in recipients) {
            if (this.addRecipient(recipient)) {
                oneSuccess = true
            }
        }

        if (!oneSuccess) {
            return false
        }
        return this.sendShortMessageData(message)
    }

    /**
     * 通过发送QUIT命令退出SMTP服务器。
     *
     * @return 如果成功完成，则为true，否则为false。
     */
    public func logout(): Bool {
        return SMTPReply.isPositiveCompletion(this.quit())
    }

    /**
     * 中止当前邮件事务，重置所有服务器存储的发件人、收件人和邮件数据，清理所有缓冲区和表。
     *
     * @return 如果成功完成，则为true，否则为false。
     */
    public func reset(): Bool {
        return SMTPReply.isPositiveCompletion(this.rset())
    }

    public func verify(username: String): Bool {
        var result = this.vrfy(username)
        return result == 250 || result == 251
    }

    /**
     * 从服务器获取系统帮助信息并返回完整字符串。
     *
     * @return 从服务器获取的系统帮助字符串。如果无法获得信息，则为None。
     */
    public func listHelp(): ?String {
        if (SMTPReply.isPositiveCompletion(this.help())) {
            this.getReplyString()
        } else {
            None
        }
    }

    /**
     * 从服务器获取给定命令的帮助信息，并返回完整字符串。
     *
     * @param command 请求帮助的命令。
     * @return 从服务器获取的系统帮助字符串。如果无法获得信息，则为None。
     */
    public func listHelp(command: String): ?String {
        if (SMTPReply.isPositiveCompletion(this.help(command))) {
            this.getReplyString()
        } else {
            None
        }
    }

    /**
     * 向SMTP服务器发送NOOP命令。这对于防止服务器超时非常有用。
     *
     * @return 如果成功完成，则为true，否则为false。
     */
    public func sendNoop(): Bool {
        return SMTPReply.isPositiveCompletion(this.noop())
    }
}
