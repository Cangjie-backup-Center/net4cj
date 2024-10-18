package commonsNet.pop3

import std.convert.*
import std.regex.*
import std.crypto.digest.*
import std.net.StreamingSocket
import crypto.digest.*
import encoding.hex.*
import commonsNet.io.DotTerminatedMessageReader


/**
* POP3客户端类。
*/
public open class POP3Client <: POP3 {
    private static func parseStatus(line: String): ?POP3MessageInfo {
        var num: Int64 = 0
        var size: Int64 = 0

        let tokenizer = Regex("\\S+").matcher(line)
        if (tokenizer.allCount() == 0) {
            return None
        }

        try {
            num = Int64.parse(tokenizer.find().getOrThrow().matchStr())
            let nextToken = tokenizer.find()
            if (nextToken.isNone()) {
                return None
            }
            size = Int64.parse(nextToken.getOrThrow().matchStr())
        } catch (e: Exception) {
            return None
        }

        return POP3MessageInfo(num, size)
    }

    private static func parseUID(_line: String): ?POP3MessageInfo {
        var num: Int64 = 0
        var line = _line

        let tokenizer = Regex("\\S+").matcher(line)
        if (tokenizer.allCount() == 0) {
            return None
        }

        try {
            num = Int64.parse(tokenizer.find().getOrThrow().matchStr())
            let nextToken = tokenizer.find()
            if (nextToken.isNone()) {
                return None
            }
            line = nextToken.getOrThrow().matchStr()
        } catch (e: Exception) {
            return None
        }

        return POP3MessageInfo(num, line)
    }

    /**
     * 向POP3服务器发送CAPA命令
     *
     * @return 如果命令成功，返回true，不成功则为false。
     * @throws IOException 如果在发送CAPA命令的过程中发生网络I/O错误
     *
     */
    public func capa(): Bool {
        if (sendCommand(POP3Command.CAPA) == POP3Reply.OK) {
            getAdditionalReply()
            return true
        }
        return false
    }

    /**
     * 从POP3服务器删除邮件。
     *
     * 该消息仅由服务器标记为删除。如果决定取消标记邮件，则必须发出reset 命令。
     * 标记为删除的消息仅由服务器在 logout 时删除。
     * 只有当客户端位于TRANSACTION/STATE中时，删除尝试才能成功。
     *
     * @param messageId 要删除的邮件编号
     * @return True 如果删除尝试成功，返回true，否则为false
     * @throws IOException 如果在发送删除命令的过程中发生网络I/O错误
     */
    public func deleteMessage(messageId: Int64): Bool {
        if (getState() == TRANSACTION_STATE) {
            return sendCommand(POP3Command.DELE, messageId.toString()) == POP3Reply.OK
        }
        return false
    }

    /**
     * 列出一条单独的消息。只有当客户端位于TRANSACTION_STATE 中时，列表尝试才能成功。
     *
     * @param messageId 消息列表的编号。
     * @return POP3MessageInfo实例，包含所列消息的编号和以字节为单位的消息大小。如果列表尝试失败，则返回None。
     * @throws IOException 如果在发送列表命令的过程中发生网络I/O错误
     */
    public func listMessage(messageId: Int64): ?POP3MessageInfo {
        if (getState() != TRANSACTION_STATE) {
            return None
        }
        if (sendCommand(POP3Command.LIST, messageId.toString()) != POP3Reply.OK) {
            return None
        }
        return parseStatus(lastReplyLine.getOrThrow()[3..])
    }

    /**
     * 列出所有消息。只有当客户端位于TRANSACTION_STATE中时，列表尝试才能成功
     *
     * @return POP3MessageInfo实例的数组，按邮件在邮箱中的显示顺序表示所有邮件，每个实例包含一条邮件的编号以及以字节为单位的大小。
     * 如果没有消息，此方法将返回一个长度为零的数组。如果列表尝试失败，则返回None
     * @throws IOException 如果在发送列表命令的过程中发生网络I/O错误。
     */
    public func listMessages(): ?Array<?POP3MessageInfo> {
        if (getState() != TRANSACTION_STATE) {
            return None
        }
        if (sendCommand(POP3Command.LIST) != POP3Reply.OK) {
            return None
        }
        getAdditionalReply()

        // 如果不存在消息，这可能是一个零长度数组
        // 跳过第一行和最后一行
        var messages = Array<?POP3MessageInfo>(replyLines.size - 2, repeat: POP3MessageInfo())
        for (i in 0..messages.size) {
            messages[i] = parseStatus(replyLines[i + 1])
        }

        return messages
    }

    /**
     * 列出消息的唯一标识符。只有当客户端位于TRANSACTION_STATE 才能成功.
     *
     * @param messageId 消息列表的编号
     * @return POP3MessageInfo实例，包含所列消息的编号和该消息的唯一标识符。如果列表为空，则返回None
     * @throws IOException 如果在发送列表唯一标识符命令的过程中发生网络I/O错误
     */
    public func listUniqueIdentifier(messageId: Int64): ?POP3MessageInfo {
        if (getState() != TRANSACTION_STATE) {
            return None
        }
        if (sendCommand(POP3Command.UIDL, messageId.toString()) != POP3Reply.OK) {
            return None
        }
        return parseUID(lastReplyLine.getOrThrow()[3..])
    }

    /**
     * 列出所有消息的唯一标识符。只有当客户端位于TRANSACTION_STATE才能成功。
     *
     * @return POP3MessageInfo实例的数组，按邮件在邮箱中的显示顺序表示所有邮件，每个实例包含一条邮件的编号及其唯一标识符。
     * 如果没有消息，此方法将返回一个零长度的数组。如果列表尝试失败，则返回none
     * @throws IOException 如果在发送列表唯一标识符命令的过程中发生网络I/O错误
     */
    public func listUniqueIdentifiers(): ?Array<?POP3MessageInfo> {
        if (getState() != TRANSACTION_STATE) {
            return None
        }
        if (sendCommand(POP3Command.UIDL) != POP3Reply.OK) {
            return None
        }
        getAdditionalReply()

        // 如果不存在消息，这可能是一个零长度数组
        // 跳过第一行和最后一行
        var messages = Array<?POP3MessageInfo>(replyLines.size - 2, repeat: POP3MessageInfo())
        for (i in 0..messages.size) {
            messages[i] = parseUID(replyLines[i + 1])
        }
        return messages
    }

    /**
     * 使用给定的用户和密码登录POP3服务器。
     *
     * 在尝试登录之前，您必须首先使用connect连接到服务器。只有当客户端位于AUTHORIZATION_STATE中时，登录尝试才有效。
     * 登录后，客户端设置TRANSACTION_STATE。
     *
     * @param user 正在登录的帐户名。
     * @param password 帐户的纯文本密码。
     * @return 如果登录尝试成功，则为True，否则为false。
     * @throws IOException 如果在登录过程中发生网络I/O错误
     */
    public func login(user: String, password: String): Bool {
        if (getState() != AUTHORIZATION_STATE) {
            return false
        }

        if (sendCommand(POP3Command.USER, user) != POP3Reply.OK) {
            return false
        }

        if (sendCommand(POP3Command.PASS, password) != POP3Reply.OK) {
            return false
        }

        setState(TRANSACTION_STATE)

        return true
    }

    /**
     * 注销POP3服务器。要完全断开与服务器的连接，必须调用disconnect。注销尝试在任何状态下都有效。
     *
     * 如果客户端位于TRANSACTION_STATE 中，则在成功注销时，它将进入UPDATE_STATE。
     *
     * @return 如果注销尝试成功，则为True，否则为false。
     * @throws IOException 如果在注销过程中发生网络I/O错误。
     */
    public func logout(): Bool {
        if (getState() == TRANSACTION_STATE) {
            setState(UPDATE_STATE)
        }
        sendCommand(POP3Command.QUIT)
        return replyCode == POP3Reply.OK
    }

    /**
     * 向POP3服务器发送NOOP命令。这对于保持连接有效非常有用，因为大多数POP3服务器将在10分钟后超时不活动。
     *
     * 只有当客户端位于TRANSACTION_STATE 中时，noop尝试才会成功。
     * @return 如果noop尝试成功，则为True，否则为false。
     * @throws IOException 如果在发送NOOP命令的过程中发生网络I/O错误。
     */
    public func noop(): Bool {
        if (getState() == TRANSACTION_STATE) {
            return sendCommand(POP3Command.NOOP) == POP3Reply.OK
        }
        return false
    }

    /**
     * 重置POP3会话。这对于撤消可能已执行的任何邮件删除非常有用。
     *
     * 只有当客户端位于TRANSACTION_STATE 中时，重置尝试才能成功。
     *
     * @return 如果重置尝试成功，则为True，否则为false。
     * @throws IOException 如果在发送重置命令的过程中发生网络I/O错误。
     */
    public func reset(): Bool {
        if (getState() == TRANSACTION_STATE) {
            return sendCommand(POP3Command.RSET) == POP3Reply.OK
        }
        return false
    }

    /**
     * 从POP3服务器检索邮件
     *
     * @param messageId 要获取的消息的编号。
     * @return DotTerminatedMessageReader实例，可以从中读取指定的消息的前几行。如果检索尝试失败，则返回None
     * @throws IOException 如果在发送检索消息命令的过程中发生网络I/O错误。
     */
    public func retrieveMessage(messageId: Int64): ?DotTerminatedMessageReader<StreamingSocket> {
        if (getState() != TRANSACTION_STATE) {
            return None
        }
        if (sendCommand(POP3Command.RETR, messageId.toString()) != POP3Reply.OK) {
            return None
        }

        return DotTerminatedMessageReader(reader.getOrThrow())
    }

    /**
     * 仅从POP3服务器检索指定的邮件的前几行。
     *
     * @param messageId 要获取的消息的编号。
     * @param numLines  要获取的最大行数。
     * @return DotTerminatedMessageReader实例，可以从中读取指定的消息的前几行。如果检索尝试失败，则返回None
     * @throws IOException 如果在发送top命令的过程中发生网络I/O错误。
     */
    public func retrieveMessageTop(messageId: Int64, numLines: Int64): ?DotTerminatedMessageReader<StreamingSocket> {
        if (numLines < 0 || getState() != TRANSACTION_STATE) {
            return None
        }
        if (sendCommand(POP3Command.TOP, messageId.toString() + " " + numLines.toString()) != POP3Reply.OK) {
            return None
        }

        return DotTerminatedMessageReader(reader.getOrThrow())
    }

    /**
     * 获取邮箱状态。只有当客户端位于TRANSACTION_STATE中时，状态尝试才能成功。
     *
     * @return POP3MessageInfo实例，包含邮箱中的邮件数和以字节为单位的邮件总大小。如果尝试失败，则返回None
     * @throws IOException 如果在发送状态命令的过程中发生网络I/O错误。
     */
    public func status(): ?POP3MessageInfo {
        if (getState() != TRANSACTION_STATE) {
            return None
        }
        if (sendCommand(POP3Command.STAT) != POP3Reply.OK) {
            return None
        }
        return parseStatus(lastReplyLine.getOrThrow()[3..])
    }
}
