package commonsNet.nntp

import commonsNet.io.DotTerminatedMessageReader
import commonsNet.io.DotTerminatedMessageWriter
import commonsNet.MalformedServerReplyException

import std.io.IOException
import std.io.StringWriter
import std.net.StreamingSocket
import std.convert.Parsable
import std.collection.ArrayList

/**
 * NNTPClient封装了在NNTP服务器发布和检索文章所需的所有功能。
 *
 * 与从SocketClient类派生的所有类一样，在执行任何操作之前，必须先使用connect连接到服务器，最后在与服务器完成交互后使用disconnect断开连接。isAllowedToPost方法是在NNTP中定义的。\n
 *
 * 如果客户端空闲时间超过给定时间段，或者服务器被操作员或其他原因关闭，则NNTP服务器可能会选择提前关闭连接。
 * 当NNTPClient类接收到服务器连接对命令响应的NNTPReply.SERVICE_DISCONTINUED时，将检测到提前关闭的NNTP连接，遇到该回复的方法将抛出NNTPConnectionClosedException。
 * 当遇到NNTPConnectionClosedException时，必须使用disconnect()断开连接，以正确清理NNTP使用的系统资源。在断开连接之前，您可以使用getReplyCode和getReplyString检查最后的回复代码和文本。\n
 * 当从服务器接收到的回复与协议规范的偏离程度足以使其无法以有用的方式进行解释时，将抛出MalformedServerReplyException。
 *
 * @see NNTP
 * @see NNTPConnectionClosedException
 * @see MalformedServerReplyException
 */
public class NNTPClient <: NNTP {

    /**
     * 解析｛@link#retrieveArticleInfo｝中的响应行。
     *
     * @param line 响应行
     * @return 解析后的{@link Article}，如果不可解析，那么isDummy（）将为true，主题将包含原始信息。
     */
    static func parseArticleEntry(line: String): Article {
        let article = Article()
        article.setSubject(line) // in case parsing fails
        let parts = line.split("\t")
        if (parts.size > 6) {
            var iterator = parts.iterator()
            try {
                article.setArticleNumber(Int64.parse(iterator.next().getOrThrow()))
                article.setSubject(iterator.next().getOrThrow())
                article.setFrom(iterator.next().getOrThrow())
                article.setDate(iterator.next().getOrThrow())
                article.setArticleId(iterator.next().getOrThrow())
                article.addReference(iterator.next().getOrThrow())
            } catch (_: IllegalArgumentException) {
                // ignored
            }
        }
        return article
    }

    /**
     * 解析NewsgroupInfo的响应行。
     *
     * @param line 响应行
     * @param info 解析的信息将填充到info中
     */
    private static func parseGroupReply(reply: String, info: NewsgroupInfo): Unit {
        //211 n f l s group selected (n = estimated number of articles in group, f = first article number in the group, 
        // l = last article number in the group, s = name of the group.)

        let tokens = reply.split(" ")
        if (tokens.size >= 5) {
            var iterator = tokens.iterator()
            iterator.next() // Skip numeric response value

            try {
                // Get estimated article count
                info.setArticleCount(Int64.parse(iterator.next().getOrThrow()))
                // Get first article number
                info.setFirstArticle(Int64.parse(iterator.next().getOrThrow()))
                // Get last article number
                info.setLastArticle(Int64.parse(iterator.next().getOrThrow()))
                // Get newsgroup name
                info.setNewsgroup(iterator.next().getOrThrow())

                info.setPostingPermission(NewsgroupInfo.UNKNOWN_POSTING_PERMISSION)
                return
            } catch (_: IllegalArgumentException) {
                // drop through to report error
            }
        }

        throw MalformedServerReplyException("Could not parse newsgroup info.\nServer reply: " + reply)
    }

    /**
     * 解析新闻组信息。
     *
     * @param entry
     * @return 新闻组信息
     */
    static func parseNewsgroupListEntry(entry: String): ?NewsgroupInfo {
        // Format: group last first p
        let tokens = entry.split(" ")
        if (tokens.size < 4) {
            return None
        }
        let result = NewsgroupInfo()
        var iterator = tokens.iterator()
        result.setNewsgroup(iterator.next().getOrThrow())
        try {
            let lastNum = Int64.parse(iterator.next().getOrThrow())
            let firstNum = Int64.parse(iterator.next().getOrThrow())
            result.setFirstArticle(firstNum)
            result.setLastArticle(lastNum)
            if (firstNum == 0 && lastNum == 0) {
                result.setArticleCount(0)
            } else {
                result.setArticleCount(lastNum - firstNum + 1)
            }
        } catch (_: IllegalArgumentException) {
            return None
        }
        match (iterator.next().getOrThrow()[0]) {
            case b'y' | b'Y' => result.setPostingPermission(NewsgroupInfo.PERMITTED_POSTING_PERMISSION)
            case b'n' | b'N' => result.setPostingPermission(NewsgroupInfo.PROHIBITED_POSTING_PERMISSION)
            case b'm' | b'M' => result.setPostingPermission(NewsgroupInfo.MODERATED_POSTING_PERMISSION)
            case _ => result.setPostingPermission(NewsgroupInfo.UNKNOWN_POSTING_PERMISSION)
        }

        return result
    }

    /**
     * 通过发送AUTHINFO USER/AUTHINFO PASS命令序列登录新闻服务器。通常是为了NNTP服务器响应的480回复代码而发送。
     *
     * @param user 一个有效的用户名
     * @param password 对应的密码
     * @return true表示登录成功，false表示登录失败
     */
    public func authenticate(user: String, password: String): Bool {
        if (authinfoUser(user) == NNTPReply.MORE_AUTH_INFO_REQUIRED) {
            if (authinfoPass(password) == NNTPReply.AUTHENTICATION_ACCEPTED) {
                this._isAllowedToPost = true
                return true
            }
        }
        return false
    }

    /**
     * 接收当前命令的响应信息。
     *
     * 有一些NNTPClient方法不能完成整个NNTP命令序列事务。这些命令需要一些
     * 在接收到肯定的初步命令之后的动作。完成代码操作后，必须调用该
     * 方法从服务器接收完成回复并验证整个事务的成功。\n
     * 例如\n
     * <pre>
     * writer = client.postArticle()
     * if (writer.isNone()) // failure
     *     return false
     * header = SimpleNNTPHeader("foobar@foo.com", "Just testing")
     * header.addNewsgroup("alt.test")
     * writer.write(header.toString())
     * writer.write("This is just a test")
     * writer.close()
     * if (!client.completePendingCommand()) // failure
     *     return false
     * </pre>
     * @return 如果成功完成返回true，则返回false。
     */
    public func completePendingCommand(): Bool {
        return NNTPReply.isPositiveCompletion(getReply())
    }

    public func forwardArticle(articleId: String): ?DotTerminatedMessageWriter<StreamingSocket> {
        if (!NNTPReply.isPositiveIntermediate(ihave(articleId))) {
            return None
        }
        return DotTerminatedMessageWriter(StringWriter(_socket_.getOrThrow()))
    }

    /**
     * 使用XOVER命令返回lowArticleNumber和highArticleNumber之间（包括在内）的所有项目的article headers。
     *
     * @param lowArticleNumber  low
     * @param highArticleNumber high
     * @return 可迭代的Articles
     */
    public func iterateArticleInfo(lowArticleNumber: Int64, highArticleNumber: Int64): Iterable<Article> {
        if (let Some(info) <- retrieveArticleInfo(lowArticleNumber, highArticleNumber)) {
            return ArticleIterator(ReplyIterator(info))
        }
        throw IOException("XOVER command failed: " + getReplyString())
    }

    /**
     * 使用“NEWNEWS”命令，根据指定查询的条件，列出自特定日期以来添加到NNTP服务器的所有新文章。
     *
     * 如果没有发现新的消息，不会返回任何条目。必须向查询中至少添加一个新闻组，否则命令将失败。
     * 返回的每个字符串都是唯一的消息标识符，包括封闭的&lt；以及&gt；。
     *
     * @param query 限制如何搜索新新闻的查询。必须至少向查询中添加一个新闻组。
     * @return String实例的迭代器，包含NNTP服务器的每个新文章的唯一消息标识符。如果没有发现新的消息，不会返回任何字符串。
     */
    public func iterateNewNews(query: NewGroupsOrNewsQuery): Iterable<String> {
        if (NNTPReply.isPositiveCompletion(
            newnews(
                query.getNewsgroups() ?? "*",
                query.getDate(),
                query.getTime(),
                query.isGMT(),
                query.getDistributions()
            )
        )) {
            return ReplyIterator(DotTerminatedMessageReader(_reader_.getOrThrow()))
        }
        throw IOException("NEWNEWS command failed: " + getReplyString())
    }

    /**
     * 使用“NEWGROUPS”命令，据指定查询的条件，列出自特定日期以来添加到NNTP服务器的所有新新闻组。如果没有新的新闻组添加，则不会返回任何条目。
     *
     * @param query 限制如何搜索新新闻组的查询。
     * @return 字符串的可迭代项，包含添加到NNTP服务器的每个新新闻组的原始信息。如果没有添加新闻组，则没有条目会被返回。
     */
    public func iterateNewNewsgroupListing(query: NewGroupsOrNewsQuery): Iterable<String> {
        if (NNTPReply.isPositiveCompletion(
            newgroups(
                query.getDate(),
                query.getTime(),
                query.isGMT(),
                query.getDistributions()
            )
        )) {
            return ReplyIterator(DotTerminatedMessageReader(_reader_.getOrThrow()))
        }
        throw IOException("NEWGROUPS command failed: " + getReplyString())
    }

    /**
     * 使用“NEWGROUPS”命令，据指定查询的条件，列出自特定日期以来添加到NNTP服务器的所有新新闻组。如果没有新的新闻组添加，则不会返回任何条目。
     *
     * @param query 限制如何搜索新新闻组的查询。
     * @return NewsgroupInfo实例的迭代，包含添加到NNTP服务器的每个新新闻组的信息。如果没有添加新闻组，则没有条目会被返回。
     */
    public func iterateNewNewsgroups(query: NewGroupsOrNewsQuery): Iterable<NewsgroupInfo> {
        return NewsgroupIterator(iterateNewNewsgroupListing(query))
    }

    /**
     * 列出NNTP服务器提供服务的所有新闻组。如果没有新闻组，则不会返回任何条目。该方法使用“LIST”命令。
     *
     * @return 字符串的可迭代项，包含添加到NNTP服务器的每个新新闻组的原始信息。如果没有新闻组，则没有条目会被返回。
     */
    public func iterateNewsgroupListing(): Iterable<String> {
        if (NNTPReply.isPositiveCompletion(list())) {
            return ReplyIterator(DotTerminatedMessageReader(_reader_.getOrThrow()))
        }
        throw IOException("LIST command failed: " + getReplyString())
    }

    /**
     * 列出与给定模式匹配的新闻组。使用“LIST ACTIVE”命令。
     *
     * @param wildmat 一个伪正则表达式模式(RFC 2980)
     * @return 字符串的可迭代项，包含NNTP服务器所服务的与所提供的模式相对应的每个新闻组的原始信息。如果没有此类新闻组已送达，不会返回任何条目。
     */
    public func iterateNewsgroupListing(wildmat: String): Iterable<String> {
        if (NNTPReply.isPositiveCompletion(listActive(wildmat))) {
            return ReplyIterator(DotTerminatedMessageReader(_reader_.getOrThrow()))
        }
        throw IOException("LIST ACTIVE " + wildmat + " command failed: " + getReplyString())
    }

    /**
     * 列出NNTP服务器提供服务的所有新闻组。如果没有新闻组，则不会返回任何条目。该方法使用“LIST”命令。
     *
     * @return NewsgroupInfo的可迭代项，包含NNTP服务器所服务的每个新闻组信息。如果没有新闻组，则不会提供任何条目返回。
     */
    public func iterateNewsgroups(): Iterable<NewsgroupInfo> {
        return NewsgroupIterator(iterateNewsgroupListing())
    }

    /**
     * 列出与给定模式匹配的新闻组。使用“LIST ACTIVE”命令。
     *
     * @param wildmat 一个伪正则表达式模式(RFC 2980)
     * @return NewsgroupInfo的可迭代项，包含NNTP服务器所服务的每个新闻组信息。如果没有新闻组，则不会提供任何条目返回。
     */
    public func iterateNewsgroups(wildmat: String): Iterable<NewsgroupInfo> {
        return NewsgroupIterator(iterateNewsgroupListing(wildmat))
    }

    /**
     * 列出服务器的命令帮助。
     *
     * @return服务器帮助信息。
     */
    public func listHelp(): ?String {
        if (!NNTPReply.isInformational(help())) {
            return None
        }
        let help = StringBuilder()

        try (reader = DotTerminatedMessageReader(_reader_.getOrThrow())) {
            while (let Some(line) <- reader.readln()) {
                help.append(line)
                help.append("\n")
            }
        }

        return if (help.size > 0) {
            help.toString()
        } else {
            None
        }
    }

    /**
     * 据指定查询的条件，列出自特定日期以来添加到NNTP服务器的所有新文章。如果没有发现新消息将返回零长度数组。
     *
     * 如果命令失败，将返回None。必须向查询中至少添加一个新闻组，否则命令将失败。\n
     * 返回数组中的每个String都是唯一的消息标识符，包括封闭的&lt；以及&gt；。使用“NEWNEWS”命令。
     *
     * @param query 限制如何搜索新新闻的查询。必须至少向查询中添加一个新闻组。
     * @return 一个字符串实例数组，包含添加到NNTP服务器的每个新项目的唯一消息标识符。如果没有发现新消息将返回零长度数组。如果命令失败，将返回None。
     *
     * @see #iterateNewNews(NewGroupsOrNewsQuery)
     */
    public func listNewNews(query: NewGroupsOrNewsQuery): ?Array<String> {
        if (!NNTPReply.isPositiveCompletion(
            newnews(query.getNewsgroups() ?? "", query.getDate(), query.getTime(), query.isGMT(),
            query.getDistributions()))) {
            return None
        }
        let list = ArrayList<String>()
        try (reader = DotTerminatedMessageReader(_reader_.getOrThrow())) {
            while (let Some(line) <- reader.readln()) {
                list.append(line)
            }
        }
        return list.toArray()
    }

    /**
     * 据指定查询的条件，列出自特定日期以来添加到NNTP服务器的所有新新闻组。
     *
     * 如果没有新的新闻组添加，将返回一个零长度的数组。如果命令失败，将返回None。使用“NEWGROUPS”命令。
     *
     * @param query 限制如何搜索新新闻组的查询。
     * @return NewsgroupInfo实例的数组，包含添加到NNTP服务器的每个新新闻组的信息。如果没有添加新闻组，则将返回零长度数组。如果命令失败，将返回None。
     * @see #iterateNewNewsgroups(NewGroupsOrNewsQuery)
     * @see #iterateNewNewsgroupListing(NewGroupsOrNewsQuery)
     */
    public func listNewNewsgroups(query: NewGroupsOrNewsQuery): ?Array<NewsgroupInfo> {
        if (!NNTPReply.isPositiveCompletion(
            newgroups(query.getDate(), query.getTime(), query.isGMT(), query.getDistributions()))) {
            return None
        }
        return readNewsgroupListing()
    }

    /**
     * 列出NNTP服务器提供服务的所有新闻组。如果没有新闻组，将返回一个零长度的数组。如果命令失败，将返回None。该方法使用“LIST”命令。
     *
     * @return NewsgroupInfo实例的数组，包含NNTP服务器所服务的每个新闻组的信息。如果没有新闻组，则返回零长度的数组。如果命令失败，将返回None。
     * @see #iterateNewsgroupListing()
     * @see #iterateNewsgroups()
     */
    public func listNewsgroups(): ?Array<NewsgroupInfo> {
        if (!NNTPReply.isPositiveCompletion(list())) {
            return None
        }
        return readNewsgroupListing()
    }

    /**
     * 列出与给定模式匹配的新闻组。使用“LIST ACTIVE”命令。
     *
     * @param wildmat 一个伪正则表达式模式（RFC 2980）
     * @return 一个NewsgroupInfo实例数组，包含NNTP服务器所服务的每个新闻组的信息，对应于提供的模式，如果没有这样的新闻组，将返回一个零长度的数组。如果命令失败，将返回None。
     * @see #iterateNewsgroupListing(String)
     * @see #iterateNewsgroups(String)
     */
    public func listNewsgroups(wildmat: String): ?Array<NewsgroupInfo> {
        if (!NNTPReply.isPositiveCompletion(listActive(wildmat))) {
            return None
        }
        return readNewsgroupListing()
    }

    /**
     * 向服务器发送“LIST OVERVIEW.FMT”命令。
     *
     * @return Overview格式的内容，如果命令失败，则返回None
     */
    public func listOverviewFmt(): ?Array<String> {
        if (!NNTPReply.isPositiveCompletion(sendCommand("LIST", "OVERVIEW.FMT"))) {
            return None
        }

        let list = ArrayList<String>()
        try (reader = DotTerminatedMessageReader(_reader_.getOrThrow())) {
            while (let Some(line) <- reader.readln()) {
                list.append(line)
            }
        }
        return list.toArray()
    }

    /**
     * 通过发送QUIT命令从新闻服务器注销。但是，您仍然必须断开与服务器的连接，然后才能打开新的连接。
     *
     * @return 如果成功完成返回true，则返回false。
     */
    public func logout(): Bool {
        return NNTPReply.isPositiveCompletion(quit())
    }

    /**
     * 解析响应并将id和编号存储在pointer中。
     *
     * @param reply   要解析的响应，"22n nnn <aaa>"
     * @param pointer 要更新的pointer
     *
     * @throws MalformedServerReplyException 如果无法解析响应
     */
    private func parseArticlePointer(reply: String, pointer: ArticleInfo): Unit {
        let tokens = reply.split(" ")
        if (tokens.size >= 3) {
            var iterator = tokens.iterator()
            iterator.next() // Skip numeric response value
            try {
                pointer.articleNumber = Int64.parse(iterator.next().getOrThrow())
                pointer.articleId = iterator.next().getOrThrow()
                return
            } catch (_: IllegalArgumentException) {
            }
        }
        throw MalformedServerReplyException("Could not parse article pointer.\nServer reply: " + reply)
    }

    /**
     * 将文章发布到NNTP服务器。此方法返回一个DotTerminatedMessageWriter实例，可以向该实例写入文章。如果尝试发布失败，返回None。
     * 
     * 在尝试发布之前，您应该检查｛@link NNTP#isAllowedToPost isAllowedToPost()｝。标头格式不正确也可能会导致尝试发布失败。\n
     * <p>
     * 在完成对返回的Writer实例的写入并关闭它之前，不得向NNTP服务器发出任何命令（即调用任何（其他方法））。
     * NNTP协议使用与返回结果相同的流来发布命令。因此，返回的Writer实际上直接写入NNTP连接。关闭Writer后，可以执行新的命令。如果你不遵守这些要求，你的程序将无法正确地运行。\n
     * </p>
     * <p>
     * 不同的NNTP服务器将需要不同的头格式，但您可以使用提供的SimpleNNTPHeader类来为大多数新闻阅读器构建最低限度的可接受标题。
     * 要构建更复杂的头，您应该参考RFC 822。DotTerminatedMessageWriter负责加倍行的前导点，并在关闭时用一个点结束消息，所以你所要考虑的就是写头和消息内容。\n
     * </p>
     * <p>
     * 关闭返回的Writer后，您需要调用｛@link#completePendingCommand completePendingCommand()｝来完成发布并验证其来自服务器回复是成功或失败。
     * </p>
     *
     * @return 一个可以写入文章（包括头）的DotTerminatedMessageWriter。如果命令失败，则返回None。
     */
    public func postArticle(): ?DotTerminatedMessageWriter<StreamingSocket> {
        if (!NNTPReply.isPositiveIntermediate(post())) {
            return None
        }
        return DotTerminatedMessageWriter(StringWriter(_socket_.getOrThrow()))
    }

    /**
     * 从连接中读取新闻组列表
     */
    private func readNewsgroupListing(): Array<NewsgroupInfo> {
        let list = ArrayList<NewsgroupInfo>()
        try (reader = DotTerminatedMessageReader(_reader_.getOrThrow())) {
            while (let Some(line) <- reader.readln()) {
                if (let Some(entry) <- parseNewsgroupListEntry(line)) {
                    list.append(entry)
                } else {
                    throw MalformedServerReplyException(line)
                }
            }
        }
        return list.toArray()
    }

    /**
     * 通过command告诉服务器读取消息
     */
    private func retrieve(command: String, articleNumber: Int64, pointer: ?ArticleInfo): ?DotTerminatedMessageReader<StreamingSocket> {
        return retrieve(command, articleNumber.toString(), pointer)
    }

    /**
     * 通过command告诉服务器读取消息
     */
    private func retrieve(command: String, articleId: String, pointer: ?ArticleInfo): ?DotTerminatedMessageReader<StreamingSocket> {
        if (!NNTPReply.isPositiveCompletion(sendCommand(command, articleId))) {
            return None
        }

        if (pointer.isSome()) {
            parseArticlePointer(getReplyString(), pointer.getOrThrow())
        }

        return DotTerminatedMessageReader(_reader_.getOrThrow())
    }

    /**
     * 与<code>retrieveArticle("")</code>相同。
     *
     * @return 可以读取文章的DotTerminatedMessageReader实例。如果文章不存在，则为None。
     */
    public func retrieveArticle() {
        return retrieveArticle("")
    }

    /**   
     * 与<code> retrieveArticle(articleId, None)</code> 相同。
     *
     * @param articleId 要获取的文章Id
     * @return 可以从中读取文章的DotTerminatedMessageReader实例。如果文章不存在，则为None。
     */
    public func retrieveArticle(articleId: String) {
        return retrieveArticle(articleId, None)
    }

    /**
     * 从当前选定的新闻组中获取一篇文章。
     *
     * 这篇文章是根据文章id引用的，包括封闭的&lt；以及&gt；。在服务器中响应中包含的编号和id通过ArticleInfo返回。\n
     * ArticleInfo的<code>articleId</code>字段不总是可信的，因为某些NNTP服务器没有正确遵循RFC 977回复格式。
     *
     * 返回一个可以从中读取文章的DotTerminatedMessageReader实例。如果文章不存在，则返回None。\n
     * 在从返回的Reader中读取完消息之前，不得向NNTP服务器发出任何命令（即调用任何其他方法）。\n
     * NNTP协议使用与返回结果相同的流来发送命令。因此，返回的Reader实际上直接从NNTP连接读取信息。到达消息末尾后，可以执行新命令并读取它们的回复。如果没有遵循这些要求，您的程序将无法正常工作。
     *
     * @param articleId 要获取的文章id，如果该参数为空，则返回当前文章。
     * @param pointer       用于返回文章的编号和id信息。articleId字段并不总是可信的，因为有些服务器响应格式与RFC 977有所偏差。如果你不需要返回文章信息，可以将该参数设为None。
     * @return 一个可以从中读取文章的DotTerminatedMessageReader实例。如果文章不存在，则为None。\n
     */
    public func retrieveArticle(articleId: String, pointer: ?ArticleInfo) {
        return retrieve(NNTPCommand.ARTICLE, articleId, pointer)
    }

    /**   
     * 与<code> retrieveArticle(articleNumber, None)</code> 相同。
     *
     * @param articleNumber 要获取的文章编号
     * @return 可以从中读取文章的DotTerminatedMessageReader实例。如果文章不存在，则为None。
     */
    public func retrieveArticle(articleNumber: Int64) {
        return retrieveArticle(articleNumber, None)
    }

    /**
     * 从当前选定的新闻组中获取一篇文章。这篇文章是根据文章编号引用的。
     *
     * 在服务器中响应中包含的编号和id通过ArticleInfo返回。\n
     * ArticleInfo的<code>articleId</code>字段不总是可信的，因为某些NNTP服务器没有正确遵循RFC 977回复格式。
     *
     * 返回一个可以从中读取文章的DotTerminatedMessageReader实例。如果文章不存在，则返回None。\n
     * 在从返回的Reader中读取完消息之前，不得向NNTP服务器发出任何命令（即调用任何其他方法）。\n
     * NNTP协议使用与返回结果相同的流来发送命令。因此，返回的Reader实际上直接从NNTP连接读取信息。到达消息末尾后，可以执行新命令并读取它们的回复。如果没有遵循这些要求，您的程序将无法正常工作。
     *
     * @param articleNumber 要获取的文章编号
     * @param pointer       用于返回文章的编号和id信息。articleId字段并不总是可信的，因为有些服务器响应格式与RFC 977有所偏差。如果你不需要返回文章信息，可以将该参数设为None。
     * @return 一个可以从中读取文章的DotTerminatedMessageReader实例。如果文章不存在，则为None。\n
     */
    public func retrieveArticle(articleNumber: Int64, pointer: ?ArticleInfo) {
        return retrieve(NNTPCommand.ARTICLE, articleNumber, pointer)
    }

    /**
     * 与retrieveArticleBody("")相同
     * @return 一个可以读取文章正文的DotTerminatedMessageReader实例。如果文章不存在，则为None。
     */
    public func retrieveArticleBody() {
        return retrieveArticleBody("")
    }

    /**
     * 与retrieveArticleBody(articleId, None)相同
     *
     * @param articleId 要获取的文章id
     * @param pointer   用于返回文章的编号和id信息。articleId字段并不总是可信的，因为有些服务器响应格式与RFC 977有所偏差。如果你不需要返回文章信息，可以将该参数设为None。
     * @return 一个可以读取文章正文的DotTerminatedMessageReader实例。如果文章不存在，则为None。
     */
    public func retrieveArticleBody(articleId: String) {
        return retrieveArticleBody(articleId, None)
    }

    /**
     * 从NNTP服务器获取文章正文。文章由其唯一的文章标识符（包括括起来的&lt；和&gt；）引用。
     *
     * 服务器响应中包含的文章编号和id通过ArticleInfo返回。\n
     * ArticleInfo的＜code＞articleId＜/code＞字段不总是可信的，因为某些NNTP服务器没有正确遵循RFC 977回复格式。\n
     *
     * 返回一个可以从中读取文章的DotTerminatedMessageReader实例。如果文章不存在，则返回None。\n
     * 在从返回的Reader中读取完消息之前，不得向NNTP服务器发出任何命令（即调用任何其他方法）。\n
     * NNTP协议使用与返回结果相同的流来发送命令。因此，返回的Reader实际上直接从NNTP连接读取信息。到达消息末尾后，可以执行新命令并读取它们的回复。如果没有遵循这些要求，您的程序将无法正常工作。
     *
     * @param articleId 要获取的文章id
     * @param pointer   用于返回文章的编号和id信息。articleId字段并不总是可信的，因为有些服务器响应格式与RFC 977有所偏差。如果你不需要返回文章信息，可以将该参数设为None。
     * @return 一个可以读取文章正文的DotTerminatedMessageReader实例。如果文章不存在，则为None。
     */
    public func retrieveArticleBody(articleId: String, pointer: ?ArticleInfo) {
        return retrieve(NNTPCommand.BODY, articleId, pointer)
    }

    /**
     * 与retrieveArticleBody(articleNumber, None)相同
     *
     * @param articleNumber 要获取的文章编号
     * @param pointer       用于返回文章的编号和id信息。articleId字段并不总是可信的，因为有些服务器响应格式与RFC 977有所偏差。如果你不需要返回文章信息，可以将该参数设为None。
     * @return 一个可以读取文章正文的DotTerminatedMessageReader实例。如果文章不存在，则为None。
     */
    public func retrieveArticleBody(articleNumber: Int64) {
        return retrieveArticleBody(articleNumber, None)
    }

    /**
     * 从NNTP服务器获取文章正文。文章由其编号引用。服务器响应中包含的文章编号和id通过ArticleInfo返回。
     *
     * ArticleInfo的＜code＞articleId＜/code＞字段不总是可信的，因为某些NNTP服务器没有正确遵循RFC 977回复格式。\n
     *
     * 返回一个可以从中读取文章的DotTerminatedMessageReader实例。如果文章不存在，则返回None。\n
     * 在从返回的Reader中读取完消息之前，不得向NNTP服务器发出任何命令（即调用任何其他方法）。\n
     * NNTP协议使用与返回结果相同的流来发送命令。因此，返回的Reader实际上直接从NNTP连接读取信息。到达消息末尾后，可以执行新命令并读取它们的回复。如果没有遵循这些要求，您的程序将无法正常工作。
     *
     * @param articleNumber 要获取的文章编号
     * @param pointer       用于返回文章的编号和id信息。articleId字段并不总是可信的，因为有些服务器响应格式与RFC 977有所偏差。如果你不需要返回文章信息，可以将该参数设为None。
     * @return 一个可以读取文章正文的DotTerminatedMessageReader实例。如果文章不存在，则为None。
     */
    public func retrieveArticleBody(articleNumber: Int64, pointer: ?ArticleInfo) {
        return retrieve(NNTPCommand.BODY, articleNumber, pointer)
    }

    /**
     * 与retrieveArticleHeader("")相同
     * @return 一个可以读取文章头的DotTerminatedMessageReader实例。如果文章不存在，则为None。
     */
    public func retrieveArticleHeader() {
        return retrieveArticleHeader("")
    }

    /**
     * 与retrieveArticleHeader(articleId, None)相同
     * @param articleId 要获取的文章id
     * @return 一个可以读取文章头的DotTerminatedMessageReader实例。如果文章不存在，则为None。
     */
    public func retrieveArticleHeader(articleId: String) {
        return retrieveArticleHeader(articleId, None)
    }

    /**
     * 从NNTP服务器获取文章头。文章由其唯一的文章标识符（包括括起来的&lt；和&gt；）引用。服务器响应中包含的文章编号和id通过ArticleInfo返回。
     *
     * ArticleInfo的＜code＞articleId＜/code＞字段不总是可信的，因为某些NNTP服务器没有正确遵循RFC 977回复格式。\n
     *
     * 返回一个可以从中读取文章的DotTerminatedMessageReader实例。如果文章不存在，则返回None。\n
     * 在从返回的Reader中读取完消息之前，不得向NNTP服务器发出任何命令（即调用任何其他方法）。\n
     * NNTP协议使用与返回结果相同的流来发送命令。因此，返回的Reader实际上直接从NNTP连接读取信息。到达消息末尾后，可以执行新命令并读取它们的回复。如果没有遵循这些要求，您的程序将无法正常工作。
     *
     * @param articleId 要获取的文章id
     * @param pointer   用于返回文章的编号和id信息。articleId字段并不总是可信的，因为有些服务器响应格式与RFC 977有所偏差。如果你不需要返回文章信息，可以将该参数设为None。
     * @return 一个可以读取文章头的DotTerminatedMessageReader实例。如果文章不存在，则为None。
     */
    public func retrieveArticleHeader(articleId: String, pointer: ?ArticleInfo) {
        return retrieve(NNTPCommand.HEAD, articleId, pointer)
    }

    /**
     * 与retrieveArticleHeader(articleNumber, None)相同
     *
     * @param articleNumber 要获取的文章编号
     * @param pointer       用于返回文章的编号和id信息。articleId字段并不总是可信的，因为有些服务器响应格式与RFC 977有所偏差。如果你不需要返回文章信息，可以将该参数设为None。
     * @return 一个可以读取文章头的DotTerminatedMessageReader实例。如果文章不存在，则为None。
     */
    public func retrieveArticleHeader(articleNumber: Int64) {
        return retrieveArticleHeader(articleNumber, None)
    }

    /**
     * 从NNTP服务器获取文章头。文章由其编号引用。服务器响应中包含的文章编号和id通过ArticleInfo返回。
     *
     * ArticleInfo的＜code＞articleId＜/code＞字段不总是可信的，因为某些NNTP服务器没有正确遵循RFC 977回复格式。\n
     *
     * 返回一个可以从中读取文章的DotTerminatedMessageReader实例。如果文章不存在，则返回None。\n
     * 在从返回的Reader中读取完消息之前，不得向NNTP服务器发出任何命令（即调用任何其他方法）。\n
     * NNTP协议使用与返回结果相同的流来发送命令。因此，返回的Reader实际上直接从NNTP连接读取信息。到达消息末尾后，可以执行新命令并读取它们的回复。如果没有遵循这些要求，您的程序将无法正常工作。
     *
     * @param articleNumber 要获取的文章编号
     * @param pointer       用于返回文章的编号和id信息。articleId字段并不总是可信的，因为有些服务器响应格式与RFC 977有所偏差。如果你不需要返回文章信息，可以将该参数设为None。
     * @return 一个可以读取文章头的DotTerminatedMessageReader实例。如果文章不存在，则为None。
     */
    public func retrieveArticleHeader(articleNumber: Int64, pointer: ?ArticleInfo) {
        return retrieve(NNTPCommand.HEAD, articleNumber, pointer)
    }

    /**
     * 获取指定文章的文章头信息。
     *
     * @param articleNumber 要检索标题的文章编号
     * @return 如果成功，返回一个DotTerminatedMessageReader，否则为None
     */
    public func retrieveArticleInfo(articleNumber: Int64) {
        return retrieveArticleInfo(articleNumber.toString())
    }

    /**
     * 获取lowArticleNumber和highArticleNumber之间（包括）所有文章的头信息。使用XOVER命令。
     *
     * @param lowArticleNumber 低编号
     * @param highArticleNumber 高编号
     * @return 如果成功，返回一个DotTerminatedMessageReader，否则为None
     */
    public func retrieveArticleInfo(lowArticleNumber: Int64, highArticleNumber: Int64) {
        return retrieveArticleInfo("${lowArticleNumber}-${highArticleNumber}")
    }

    /**
     * XOVER功能的私有实现。
     *
     * 请参阅｛@link NNTP#xover｝或者RFC 2980了解合法的声明格式。
     *
     * @param articleRange 范围
     * @return 如果成功，返回一个DotTerminatedMessageReader，否则为None
     */
    private func retrieveArticleInfo(articleRange: String): ?DotTerminatedMessageReader<StreamingSocket> {
        if (!NNTPReply.isPositiveCompletion(xover(articleRange))) {
            return None
        }
        return DotTerminatedMessageReader(_reader_.getOrThrow())
    }

    /**
     * 返回指定文章标头。
     *
     * @param header 要检索的标头
     * @param articleNumber 要检索标题的文章编号
     * @return 如果成功，返回一个DotTerminatedMessageReader，否则为None
     */
    public func retrieveHeader(header: String, articleNumber: Int64) {
        return retrieveHeader(header, articleNumber.toString())
    }

    /**
     * 获取lowArticleNumber和highArticleNumber之间（包括）所有文章的指定文章标头。
     *
     * @param lowArticleNumber 低编号
     * @param highArticleNumber 高编号
     * @return 如果成功，返回一个DotTerminatedMessageReader，否则为None
     */
    public func retrieveHeader(header: String, lowArticleNumber: Int64, highArticleNumber: Int64) {
        return retrieveHeader(header, "${lowArticleNumber}-${highArticleNumber}")
    }

    /**
     * XHDR功能的私有实现。
     * 有关合法参数格式，请参阅｛@link NNTP#xhdr｝或者RFC 1036。
     *
     * @param header 要检索的标头
     * @param articleRange 文章范围
     * @return 如果成功，返回一个DotTerminatedMessageReader，否则为None
     */
    private func retrieveHeader(header: String, articleRange: String): ?DotTerminatedMessageReader<StreamingSocket> {
        if (!NNTPReply.isPositiveCompletion(xhdr(header, articleRange))) {
            return None
        }
        return DotTerminatedMessageReader(_reader_.getOrThrow())
    }

    /***
     * 与<code>selectArticle("", pointer)</code>相同。用于获取当前文章编号。
     *
     * @param pointer 用于返回文章的编号和id信息。articleId字段并不总是可信的，因为有些服务器响应格式与RFC 977有所偏差。如果你不需要返回文章信息，可以将该参数设为None。
     * @return 是否成功
     */
    public func selectArticle(pointer: ?ArticleInfo): Bool {
        return selectArticle("", pointer)
    }

    /***
     * 与<code>selectArticle(articleId, None)</code>相同。用于获取当前文章编号。
     *
     * @param articleId 要选择的文章的唯一项目标识符。
     * @return 是否成功
     */
    public func selectArticle(articleId: String): Bool {
        return selectArticle(articleId, None)
    }

    /**
     * 通过唯一标识符（包括括起来的&lt；和&gt；）选择文章。并通过pointer参数返回其文章编号和id。通过STAT命令实现。
     *
     * 根据RFC 977，这将不会在服务器上设置当前文章指针。要做到这一点，您必须使用文章的编号。
     *
     * @param articleId 要选择的文章的唯一项目标识符。如果此参数为空，则当前文章的正文被选中。
     * @param pointer   用于返回文章的编号和id信息。articleId字段并不总是可信的，因为有些服务器响应格式与RFC 977有所偏差。如果你不需要返回文章信息，可以将该参数设为None。
     * @return 成功返回true，否则返回false。
     */
    public func selectArticle(articleId: String, pointer: ?ArticleInfo): Bool {
        if (!NNTPReply.isPositiveCompletion(stat(articleId))) {
            return false
        }
        if (pointer.isSome()) {
            parseArticlePointer(getReplyString(), pointer.getOrThrow())
        }
        return true
    }

    /**
     * 与<code>selectArticle(articleNumber, None)</code>相同。
     *
     * @param articleNumber 要从当前选定的新闻组中选择的文章的编号。
     * @return 成功返回true，否则返回false。
     */
    public func selectArticle(articleNumber: Int64): Bool {
        return selectArticle(articleNumber, None)
    }

    /**
     * 在当前选定的新闻组中按编号选择一篇文章。并通过pointer参数返回其文章编号和id。通过STAT命令实现。
     *
     * 根据RFC 977，这将在服务器上设置当前文章指针。在获取文章内容或者获取指定编号的文章的唯一标识符之前使用此命令选择它。
     *
     * @param articleNumber 要从当前选定的新闻组中选择的文章的编号。
     * @param pointer       用于返回文章的编号和id信息。articleId字段并不总是可信的，因为有些服务器响应格式与RFC 977有所偏差。如果你不需要返回文章信息，可以将该参数设为None。
     * @return 成功返回true，否则返回false。
     */
    public func selectArticle(articleNumber: Int64, pointer: ?ArticleInfo): Bool {
        if (!NNTPReply.isPositiveCompletion(stat(articleNumber))) {
            return false
        }
        if (pointer.isSome()) {
            parseArticlePointer(getReplyString(), pointer.getOrThrow())
        }
        return true
    }

    /**
     * 选择指定的新闻组作为未来文章检索和发布操作的目标。
     *
     * @param newsgroup 要选择的新闻组
     * @return 如果新闻组存在并且已被选中，则为true，否则为false。
     */
    public func selectNewsgroup(newsgroup: String): Bool {
        return selectNewsgroup(newsgroup, None)
    }

    /**
     * 选择指定的新闻组作为未来文章检索和发布操作的目标。服务器响应中包含的新闻组信息通过info参数返回。
     *
     * @param newsgroup 要选择的新闻组
     * @param info      通过它返回服务器响应中所选新闻组的新闻组信息。如果不需要此信息，则将其设置为None。
     * @return 如果新闻组存在并且已被选中，则为true，否则为false。
     */
    public func selectNewsgroup(newsgroup: String, info: ?NewsgroupInfo): Bool {
        if (!NNTPReply.isPositiveCompletion(group(newsgroup))) {
            return false
        }
        if (info.isSome()) {
            parseGroupReply(getReplyString(), info.getOrThrow())
        }
        return true;
    }

    /**
     * 在当前选定的新闻组中，选择当前选定文章后面的文章。
     *
     * @return 成功返回true，否则返回false（例如，后面没有文章）。
     */
    public func selectNextArticle(): Bool {
        return selectNextArticle(None)
    }

    /**
     * 在当前选定的新闻组中，选择当前选定文章后面的文章，并通过pointer参数返回其编号和唯一id。由于服务器的不同实现，articleId信息不总是可信。
     *
     * 要获取文章标识符，在随后使用selectArticle(pointer.articleNumber, pointer)。
     *
     * @param pointer 用于返回文章的编号和id信息。articleId字段并不总是可信的，因为有些服务器响应格式与RFC 977有所偏差。如果你不需要返回文章信息，可以将该参数设为None。
     * @return 成功返回true，否则返回false（例如，后面没有文章）。
     */
    public func selectNextArticle(pointer: ?ArticleInfo): Bool {
        if (!NNTPReply.isPositiveCompletion(next())) {
            return false
        }
        if (pointer.isSome()) {
            parseArticlePointer(getReplyString(), pointer.getOrThrow())
        }
        return true
    }

    /**
     * 在当前选定的新闻组中，选择当前选定文章前面的文章。
     *
     * @return 成功返回true，否则返回false（例如，前面没有文章）。
     */
    public func selectPreviousArticle(): Bool {
        return selectPreviousArticle(None)
    }

    /**
     * 在当前选定的新闻组中，选择当前选定文章前面的文章，并通过pointer参数返回其编号和唯一id。由于服务器的不同实现，articleId信息不总是可信。
     *
     * 要获取文章标识符，在随后使用selectArticle(pointer.articleNumber, pointer)。
     *
     * @param pointer 用于返回文章的编号和id信息。articleId字段并不总是可信的，因为有些服务器响应格式与RFC 977有所偏差。如果你不需要返回文章信息，可以将该参数设为None。
     * @return 成功返回true，否则返回false（例如，前面没有文章）。
     */
    public func selectPreviousArticle(pointer: ?ArticleInfo): Bool {
        if (!NNTPReply.isPositiveCompletion(last())) {
            return false
        }
        if (pointer.isSome()) {
            parseArticlePointer(getReplyString(), pointer.getOrThrow())
        }
        return true
    }
}
