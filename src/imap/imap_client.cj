package commonsNet.imap

/**
 * IMAPClient类提供IMAP客户端中的基本功能。
 */
public open class IMAPClient <: IMAP {
    private static const DQUOTE = r'"'

    private static const DQUOTE_S = '"'

    /**
     * 向服务器发送APPEND命令。
     *
     * @param mailboxName 邮箱名称。
     * @param flags       带括号的标记列表（可选）。
     * @param datetime    日期/时间字符串（可选）。
     * @param message     要添加的消息。
     * @return true如果命令成功，false如果命令失败。
     */
    public func append(mailboxName: String, flags: ?String, datetime: ?String, message: String) {
        let args = StringBuilder(quoteMailboxName(mailboxName))
        ifSome(flags) {
            flags =>
            args.append(" ")
            args.append(flags)
        }
        ifSome(datetime) {
            datetime =>
            args.append(" ")
            if (Rune((datetime[0])) == DQUOTE) {
                args.append(datetime)
            } else {
                args.append(DQUOTE)
                args.append(datetime)
                args.append(DQUOTE)
            }
        }
        args.append(" ")
        // String literal (probably not used much - if at all)
        if (message.startsWith(DQUOTE_S) && message.endsWith(DQUOTE_S)) {
            args.append(message)
            return doCommand(IMAPCommand.APPEND, args.toString())
        }
        args.append('{')
        args.append(message.size)
        args.append('}') // length of message
        let status = sendCommand(IMAPCommand.APPEND, args.toString())
        return IMAPReply.isContinuation(status) && // expecting continuation response
            IMAPReply.isSuccess(sendData(message)) // if so, send the data
    }

    /**
     * 向服务器发送CAPABILITY命令。
     *
     * @return true如果命令成功，false如果命令失败。
     */
    public func capability() {
        return doCommand(IMAPCommand.CAPABILITY)
    }

    /**
     * 向服务器发送CHECK命令。
     *
     * @return true如果命令成功，false如果命令失败。
     */
    public func check() {
        return doCommand(IMAPCommand.CHECK)
    }

    /**
     * 向服务器发送CLOSE命令。
     *
     * @return true如果命令成功，false如果命令失败。
     */
    public func close() {
        return doCommand(IMAPCommand.CLOSE)
    }

    /**
     * 向服务器发送COPY命令。
     *
     * @param sequenceSet 要获取的序列
     * @param mailboxName 邮箱名称。
     * @return true如果命令成功，false如果命令失败。
     */
    public func copy(sequenceSet: String, mailboxName: String) {
        return doCommand(IMAPCommand.COPY, sequenceSet + " " + quoteMailboxName(mailboxName))
    }

    /**
     * 向服务器发送CREATE命令
     *
     * @param mailboxName 要创建的邮箱名称。
     * @return true如果命令成功，false如果命令失败。
     */
    public func create(mailboxName: String) {
        return doCommand(IMAPCommand.CREATE, quoteMailboxName(mailboxName))
    }

    /**
     * 向服务器发送DELETE命令
     *
     * @param mailboxName 要删除的邮箱名称。
     * @return true如果命令成功，false如果命令失败。
     */
    public func delete(mailboxName: String) {
        return doCommand(IMAPCommand.DELETE, quoteMailboxName(mailboxName))
    }

    /**
     * 向服务器发送EXAMINE命令
     *
     * @param mailboxName 要查看的邮箱名称。
     * @return true如果命令成功，false如果命令失败。
     */
    public func examine(mailboxName: String) {
        return doCommand(IMAPCommand.EXAMINE, quoteMailboxName(mailboxName))
    }

    /**
     * 向服务器发送EXPUNGE命令
     *
     * @return true如果命令成功，false如果命令失败。
     */
    public func expunge() {
        return doCommand(IMAPCommand.EXPUNGE)
    }

    /**
     * 向服务器发送FETCH命令
     *
     * @param sequenceSet 要获取的序列（例如1:4,6,11100:*）
     * @param itemNames  FETCH命令的项目名称。（例如BODY.PEEK[HEADER.FIELDS (SUBJECT)]）。
     *                   如果需要多个项目名称，则必须将其括在括号中，例如 "(UID FLAGS BODY.PEEK[])" 。
     *
     * @return true如果命令成功，false如果命令失败。
     */
    public func fetch(sequenceSet: String, itemNames: String) {
        return doCommand(IMAPCommand.FETCH, sequenceSet + " " + itemNames)
    }

    /**
     * 向服务器发送LIST命令，必要时用引号括起参数。
     *
     * @param refName     引用名称，如果为空，则表示邮箱名称被SELECT命令指定。
     * @param mailboxName 邮箱名称。如果为空，则这是一个特殊请求，用于返回层次分隔符和引用中给定名称的根名称
     * @return true如果命令成功，false如果命令失败。
     */
    public func list(refName: String, mailboxName: String) {
        return doCommand(IMAPCommand.LIST, quoteMailboxName(refName) + " " + quoteMailboxName(mailboxName))
    }

    /**
     * 使用给定的用户和密码登录IMAP服务器。您必须在尝试登录之前首先使用connect连接到服务器。
     *
     * 只有当客户端处于NOT_AUTH_STATE状态时，登录尝试才有效。登录后，客户端进入AUTH_STATE。
     *
     * @param user 要登录的帐户名。
     * @param password 帐户的纯文本密码。
     * @return 如果登录尝试成功，则为true，否则为false。
     */
    public func login(user: String, password: String) {
        match (getState()) {
            case NOT_AUTH_STATE => ()
            case _ => return false
        }

        if (!doCommand(IMAPCommand.LOGIN, user + " " + password)) {
            return false
        }

        setState(AUTH_STATE)
        return true
    }

    /**
     * 向服务器发送LOGOUT命令。
     *
     * 要完全断开与服务器的连接，必须调用disconnect()。注销尝试在任何状态下都是可用的。
     * 如果客户端处于未验证或已验证状态，则在成功注销时进入注销状态。
     *
     * @return true如果命令成功，false如果命令失败。
     */
    public func logout() {
        return doCommand(IMAPCommand.LOGOUT)
    }

    /**
     * 向服务器发送LSUB命令，必要时用引号括起参数。
     *
     * @param refName     引用名称
     * @param mailboxName 邮箱名称
     * @return true如果命令成功，false如果命令失败。
     */
    public func lsub(refName: String, mailboxName: String) {
        return doCommand(IMAPCommand.LSUB, quoteMailboxName(refName) + " " + quoteMailboxName(mailboxName))
    }

    /**
     * 向服务器发送NOOP命令。这对于保持连接有效非常有用，因为大多数IMAP服务器在10分钟不活动后都会超时。
     *
     * @return true如果命令成功，false如果命令失败。
     */
    public func noop() {
        return doCommand(IMAPCommand.NOOP)
    }

    /**
     * 向服务器发送RENAME命令
     *
     * @param oldMailboxName 要重命名的现有邮箱名称。
     * @param newMailboxName 新邮箱名称。
     * @return true如果命令成功，false如果命令失败。
     */
    public func rename(oldMailboxName: String, newMailboxName: String) {
        return doCommand(IMAPCommand.RENAME, quoteMailboxName(oldMailboxName) + " " + quoteMailboxName(newMailboxName))
    }

    /**
     * 向服务器发送SEARCH命令
     *
     * @param criteria 搜索条件。
     * @return true如果命令成功，false如果命令失败。
     */
    public func search(criteria: String) {
        return search(None, criteria)
    }

    /**
     * 向服务器发送SEARCH命令
     *
     * @param charset 字符集（可选）。
     * @param criteria 搜索条件。
     * @return true如果命令成功，false如果命令失败。
     */
    public func search(charset: ?String, criteria: String) {
        let args = StringBuilder()
        ifSome(charset) {
            cs =>
            args.append("CHARSET ")
            args.append(cs)
        }
        args.append(criteria)
        return doCommand(IMAPCommand.SEARCH, args.toString())
    }

    /**
     * 向服务器发送SELECT命令
     *
     * @param mailboxName 要选择的邮箱名称。
     * @return true如果命令成功，false如果命令失败。
     */
    public func select(mailboxName: String) {
        return doCommand(IMAPCommand.SELECT, quoteMailboxName(mailboxName))
    }

    /**
     * 向服务器发送STATUS命令
     *
     * @param mailboxName 引用名称
     * @param itemNames  状态数据项名称。
     * @return true如果命令成功，false如果命令失败。
     */
    public func status(mailboxName: String, itemNames: Array<String>) {
        if (itemNames.size < 1) {
            throw IllegalArgumentException("STATUS command requires at least one data item name")
        }

        let sb = StringBuilder()
        sb.append(quoteMailboxName(mailboxName))

        sb.append(" (")
        for (i in 0..itemNames.size) {
            if (i > 0) {
                sb.append(" ")
            }
            sb.append(itemNames[i])
        }
        sb.append(")")

        return doCommand(IMAPCommand.STATUS, sb.toString())
    }

    /**
     * 向服务器发送STORE命令
     *
     * @param sequenceSet 要更新的序列集（例如2:5）
     * @param itemNames   STORE命令的项目名称 (即 [+|-]FLAGS[.SILENT])
     * @param itemValues  STORE命令的项目值 (如 (\Deleted) )
     * @return true如果命令成功，false如果命令失败。
     */
    public func store(sequenceSet: String, itemNames: String, itemValues: String) {
        return doCommand(IMAPCommand.STORE, sequenceSet + " " + itemNames + " " + itemValues)
    }

    /**
     * 向服务器发送SUBSCRIBE命令
     *
     * @param mailboxName 要订阅的邮箱名称。
     * @return true如果命令成功，false如果命令失败。
     */
    public func subscribe(mailboxName: String) {
        return doCommand(IMAPCommand.SUBSCRIBE, quoteMailboxName(mailboxName))
    }

    /**
     * 向服务器发送UID命令
     *
     * @param command     UID的命令。
     * @param commandArgs 命令的参数。
     * @return true如果命令成功，false如果命令失败。
     */
    public func uid(command: String, commandArgs: String) {
        return doCommand(IMAPCommand.UID, command + " " + commandArgs)
    }

    /**
     * 向服务器发送UNSUBSCRIBE命令
     *
     * @param mailboxName 要取消订阅的邮箱名称。
     * @return true如果命令成功，false如果命令失败。
     */
    public func unsubscribe(mailboxName: String) {
        return doCommand(IMAPCommand.UNSUBSCRIBE, quoteMailboxName(mailboxName))
    }
}

/**
 * RFC 3501中定义的FETCH命令的消息数据项名称。
 */
public class FETCH_ITEM_NAMES {
    /** 宏相当于： (FLAGS INTERNALDATE RFC822.SIZE ENVELOPE) */
    public static const ALL = "ALL"
    /** 宏相当于： (FLAGS INTERNALDATE RFC822.SIZE) */
    public static const FAST = "FAST"
    /** 宏相当于： (FLAGS INTERNALDATE RFC822.SIZE ENVELOPE BODY) */
    public static const FULL = "FULL"
    /** BODYSTRUCTURE的不可扩展形式或特定正文部分的文本 */
    public static const BODY = "BODY"
    /** 消息的[MIME-IMB]正文结构。 */
    public static const BODYSTRUCTURE = "BODYSTRUCTURE"
    /** 消息的信封结构。 */
    public static const ENVELOPE = "ENVELOPE"
    /** 为此消息设置的标志。 */
    public static const FLAGS = "FLAGS"
    /** 消息的内部日期。 */
    public static const INTERNALDATE = "INTERNALDATE"
    /** RFC-822项目名称的前缀。 */
    public static const RFC822 = "RFC822"
    /** 消息的唯一标识符。 */
    public static const UID = "UID"
}

/**
 * RFC 3501中定义的搜索条件。
 */
public class SEARCH_CRITERIA {
    /** 邮箱中的所有消息。 */
    public static const ALL = "ALL"
    /** 设置了\Answered标志的消息。 */
    public static const ANSWERED = "ANSWERED"
    /**
     * 在信封结构的BCC字段中包含指定字符串的消息。
     */
    public static const BCC = "BCC"
    /**
     * 内部日期（不考虑时间和时区）早于指定日期的消息。
     */
    public static const BEFORE = "BEFORE"
    /**
     * 在消息正文中包含指定字符串的消息。
     */
    public static const BODY = "BODY"
    /**
     * 在信封结构的CC字段中包含指定字符串的消息。
     */
    public static const CC = "CC"
    /** 设置了\Deleted标志的消息。*/
    public static const DELETED = "DELETED"
    /** 设置了\Draft标志的消息。*/
    public static const DRAFT = "DRAFT"
    /** 设置了\Flagged标志的消息。 */
    public static const FLAGGED = "FLAGGED"
    /**
     * 在信封结构的FROM字段中包含指定字符串的消息。
     */
    public static const FROM = "FROM"
    /**
     * 具有指定字段名（[RFC-2822]）标头且并且在后面的文本中包含指定字符串的消息。如果要搜索的字符串为空，则匹配所有包含指定标头的消息。
     */
    public static const HEADER = "HEADER"
    /** 设置了指定关键字标志的消息。 */
    public static const KEYWORD = "KEYWORD"
    /**
     * [RFC-2822]大小大于指定八位字节数的消息。
     */
    public static const LARGER = "LARGER"
    /**
     * 设置了\Recent标志但未设置\Seen标志的消息。这在功能上相当于"(RECENT UNSEEN)"。
     */
    public static const NEW = "NEW"
    /** 与指定搜索关键字不匹配的消息。 */
    public static const NOT = "NOT"
    /**
     * 未设置\Recent标志的消息。这在功能上相当于"NOT RECENT"（与"NOT NEW"相反）。
     */
    public static const OLD = "OLD"
    /**
     * 内部日期（不考虑时间和时区）在指定日期内的消息。
     */
    public static const ON = "ON"
    /** 与任一搜索关键字匹配的消息。 */
    public static const OR = "OR"
    /** 设置了\Recent标志的消息。 */
    public static const RECENT = "RECENT"
    /** 设置了\Seen标志的消息。 */
    public static const SEEN = "SEEN"
    /**
     * [RFC-2822]Date:标头（不考虑时间和时区）早于指定日期的消息。
     */
    public static const SENTBEFORE = "SENTBEFORE"
    /**
     * [RFC-2822]日期：标头（不考虑时间和时区）在指定日期内的消息。
     */
    public static const SENTON = "SENTON"
    /**
     * [RFC-2822]日期：标头（不考虑时间和时区）在指定日期以内或之后的消息。
     */
    public static const SENTSINCE = "SENTSINCE"
    /**
     * 内部日期（不考虑时间和时区）在指定日期以内或之后的消息。
     */
    public static const SINCE = "SINCE"
    /**
     * [RFC-2822]大小小于指定八位字节数的消息。
     */
    public static const SMALLER = "SMALLER"
    /**
     * 在信封结构的SUBJECT字段中包含指定字符串的消息。
     */
    public static const SUBJECT = "SUBJECT"
    /**
     * 在消息的标头或正文中包含指定字符串的消息。
     */
    public static const TEXT = "TEXT"
    /**
     * 在信封结构的TO字段中包含指定字符串的消息。
     */
    public static const TO = "TO"
    /**
     * 具有与指定唯一标识符集对应的唯一标识符的消息。允许序列设置范围。
     */
    public static const UID = "UID"
    /** 未设置\Answered标志的消息。 */
    public static const UNANSWERED = "UNANSWERED"
    /** 未设置\Deleted标志的消息。 */
    public static const UNDELETED = "UNDELETED"
    /**未设置\Draft标志的消息。*/
    public static const UNDRAFT = "UNDRAFT"
    /**未设置\Flagged标志的消息。*/
    public static const UNFLAGGED = "UNFLAGGED"
    /** 未设置指定关键字标志的消息。 */
    public static const UNKEYWORD = "UNKEYWORD"
    /**未设置\Seen标志的消息。 */
    public static const UNSEEN = "UNSEEN"
}

/**
 * RFC 3501中定义的状态项。
 */
public class STATUS_DATA_ITEMS {
    /** 邮箱中的消息数。*/
    public static const MESSAGES = "MESSAGES"
    /** 设置了\Recent标志的消息数。 */
    public static const RECENT = "RECENT"
    /** 邮箱的下一个唯一标识符值。 */
    public static const UIDNEXT = "UIDNEXT"
    /** 邮箱的唯一标识符有效性值。 */
    public static const UIDVALIDITY = "UIDVALIDITY"
    /** 未设置\Seen标志的消息数。 */
    public static const UNSEEN = "UNSEEN"
}
