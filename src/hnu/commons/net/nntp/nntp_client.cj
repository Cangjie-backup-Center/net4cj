package hnu.commons.net.nntp

import hnu.commons.net.io.DotTerminatedMessageReader
import hnu.commons.net.io.DotTerminatedMessageWriter

/**
 * NNTPClient encapsulates all the functionality necessary to post and retrieve articles from an NNTP server. As with all classes derived from
 * {@link org.apache.commons.net.SocketClient}, you must first connect to the server with {@link org.apache.commons.net.SocketClient#connect connect } before
 * doing anything, and finally {@link org.apache.commons.net.nntp.NNTP#disconnect disconnect() } after you're completely finished interacting with the server.
 * Remember that the {@link org.apache.commons.net.nntp.NNTP#isAllowedToPost isAllowedToPost()} method is defined in {@link org.apache.commons.net.nntp.NNTP}.
 * <p>
 * You should keep in mind that the NNTP server may choose to prematurely close a connection if the client has been idle for longer than a given time period or
 * if the server is being shutdown by the operator or some other reason. The NNTP class will detect a premature NNTP server connection closing when it receives
 * a {@link org.apache.commons.net.nntp.NNTPReply#SERVICE_DISCONTINUED NNTPReply.SERVICE_DISCONTINUED } response to a command. When that occurs, the NNTP class
 * method encountering that reply will throw an {@link org.apache.commons.net.nntp.NNTPConnectionClosedException} . <code>NNTPConectionClosedException</code> is
 * a subclass of <code> IOException </code> and therefore need not be caught separately, but if you are going to catch it separately, its catch block must
 * appear before the more general <code> IOException </code> catch block. When you encounter an
 * {@link org.apache.commons.net.nntp.NNTPConnectionClosedException} , you must disconnect the connection with
 * {@link org.apache.commons.net.nntp.NNTP#disconnect disconnect() } to properly clean up the system resources used by NNTP. Before disconnecting, you may check
 * the last reply code and text with {@link org.apache.commons.net.nntp.NNTP#getReplyCode getReplyCode } and
 * {@link org.apache.commons.net.nntp.NNTP#getReplyString getReplyString }.
 * </p>
 * <p>
 * Rather than list it separately for each method, we mention here that every method communicating with the server and throwing an IOException can also throw a
 * {@link org.apache.commons.net.MalformedServerReplyException} , which is a subclass of IOException. A MalformedServerReplyException will be thrown when the
 * reply received from the server deviates enough from the protocol specification that it cannot be interpreted in a useful manner despite attempts to be as
 * lenient as possible.
 * </p>
 *
 * @see NNTP
 * @see NNTPConnectionClosedException
 * @see org.apache.commons.net.MalformedServerReplyException
 */
public class NNTPClient <: NNTP {
    static func parseArticleEntry(line: String): Article {
        let article = Article()
        article.setSubject(line) // in case parsing fails
        let parts = line.split("\t")
        if (parts.size > 6) {
            var i = 0
            try {
                article.setArticleNumber(Int64.parse(parts[i]))
                i++
                article.setSubject(parts[i])
                i++
                article.setFrom(parts[i])
                i++
                article.setDate(parts[i])
                i++
                article.setArticleId(parts[i])
                i++
                article.addReference(parts[i])
            } catch (_: IllegalArgumentException) {
                // ignored
            }
        }
        return article
    }

    private static func parseGroupReply(reply: String, info: NewsgroupInfo): Unit {
        let tokens = reply.split(" ")
        if (tokens.size >= 5) {
            var i = 1 // Skip numeric response value
            try {
                // Get estimated article count
                info.setArticleCount(Int64.parse(tokens[i]))
                i++
                // Get first article number
                info.setFirstArticle(Int64.parse(tokens[i]))
                i++
                // Get last article number
                info.setLastArticle(Int64.parse(tokens[i]))
                i++
                // Get newsgroup name
                info.setNewsgroup(tokens[i])

                info.setPostingPermission(NewsgroupInfo.UNKNOWN_POSTING_PERMISSION)
                return
            } catch (_: IllegalArgumentException) {
                // drop through to report error
            }
        }

        throw MalformedServerReplyException("Could not parse newsgroup info.\nServer reply: " + reply)
    }

    static func parseNewsgroupListEntry(entry: String): ?NewsgroupInfo {
        let tokens = entry.split(" ")
        if (tokens.size < 4) {
            return None
        }
        let result = NewsgroupInfo()

        var i = 0

        result.setNewsgroup(tokens[i])
        i++

        try {
            let lastNum = Int64.parse(tokens[i])
            i++

            let firstNum = Int64.parse(tokens[i])
            i++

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
        match (tokens[i][0]) {
            case b'y' | b'Y' => result.setPostingPermission(NewsgroupInfo.PERMITTED_POSTING_PERMISSION)
            case b'n' | b'N' => result.setPostingPermission(NewsgroupInfo.PROHIBITED_POSTING_PERMISSION)
            case b'm' | b'M' => result.setPostingPermission(NewsgroupInfo.MODERATED_POSTING_PERMISSION)
            case _ => result.setPostingPermission(NewsgroupInfo.UNKNOWN_POSTING_PERMISSION)
        }

        return result
    }

    public func authenticate(user: String, password: String): Bool {
        var replyCode = authinfoUser(user)
        if (replyCode == NNTPReply.MORE_AUTH_INFO_REQUIRED) {
            replyCode = authinfoPass(password)
            if (replyCode == NNTPReply.AUTHENTICATION_ACCEPTED) {
                this._isAllowedToPost = true
                return true
            }
        }
        return false
    }

    public func completePendingCommand(): Bool {
        return NNTPReply.isPositiveCompletion(getReply())
    }

    public func forwardArticle(articleId: String): ?DotTerminatedMessageWriter<StreamingSocket> {
        if (!NNTPReply.isPositiveIntermediate(ihave(articleId))) {
            return None
        }
        return DotTerminatedMessageWriter(StringWriter(_socket_.getOrThrow()))
    }

    // TODO iterator
    // public func iterateArticleInfo(lowArticleNumber: Int64, highArticleNumber: Int64): Iterable<Article> {
    //     final BufferedReader info = retrieveArticleInfo(lowArticleNumber, highArticleNumber);
    //     if (info == null) {
    //         throw new IOException("XOVER command failed: " + getReplyString());
    //     }
    //     return new ArticleIterator(new ReplyIterator(info, false));
    // }

    // public func iterateNewNews(query: NewGroupsOrNewsQuery): Iterable<String> {
    //     if (NNTPReply.isPositiveCompletion(newnews(query.getNewsgroups(), query.getDate(), query.getTime(), query.isGMT(), query.getDistributions()))) {
    //         return new ReplyIterator(_reader_);
    //     }
    //     throw new IOException("NEWNEWS command failed: " + getReplyString());
    // }

    // public func iterateNewNewsgroupListing(query: NewGroupsOrNewsQuery): Iterable<String> {
    //     if (NNTPReply.isPositiveCompletion(newgroups(query.getDate(), query.getTime(), query.isGMT(), query.getDistributions()))) {
    //         return new ReplyIterator(_reader_);
    //     }
    //     throw new IOException("NEWGROUPS command failed: " + getReplyString());
    // }

    // public func iterateNewNewsgroups(query: NewGroupsOrNewsQuery): Iterable<NewsgroupInfo> {
    //     return new NewsgroupIterator(iterateNewNewsgroupListing(query));
    // }

    // public func iterateNewsgroupListing(): Iterable<String> {
    //     if (NNTPReply.isPositiveCompletion(list())) {
    //         return new ReplyIterator(_reader_);
    //     }
    //     throw new IOException("LIST command failed: " + getReplyString());
    // }

    // public func iterateNewsgroupListing(wildmat: String): Iterable<String> {
    //     if (NNTPReply.isPositiveCompletion(listActive(wildmat))) {
    //         return new ReplyIterator(_reader_);
    //     }
    //     throw new IOException("LIST ACTIVE " + wildmat + " command failed: " + getReplyString());
    // }

    // public func iterateNewsgroups(): Iterable<NewsgroupInfo> {
    //     return new NewsgroupIterator(iterateNewsgroupListing());
    // }

    // public func iterateNewsgroups(wildmat: String): Iterable<NewsgroupInfo> {
    //     return new NewsgroupIterator(iterateNewsgroupListing(wildmat));
    // }

    public func listHelp(): ?String {
        if (!NNTPReply.isInformational(help())) {
            return None
        }
        let help = StringBuilder()

        try (reader = DotTerminatedMessageReader(StringReader(_socket_.getOrThrow()))) {
            while (let Some(line) <- reader.readln()) {
                help.append(line)
            }
        }

        return if (help.size > 0) {
            help.toString()
        } else {
            None
        }
    }

    public func listNewNews(query: NewGroupsOrNewsQuery): ?Array<String> {
        if (!NNTPReply.isPositiveCompletion(
            newnews(query.getNewsgroups() ?? "", query.getDate(), query.getTime(), query.isGMT(),
            query.getDistributions()))) {
            return None
        }
        let list = ArrayList<String>()
        try (reader = DotTerminatedMessageReader(StringReader(_socket_.getOrThrow()))) {
            while (let Some(line) <- reader.readln()) {
                list.append(line)
            }
        }
        return list.toArray()
    }

    public func listNewNewsgroups(query: NewGroupsOrNewsQuery): ?Array<NewsgroupInfo> {
        if (!NNTPReply.isPositiveCompletion(
            newgroups(query.getDate(), query.getTime(), query.isGMT(), query.getDistributions()))) {
            return None
        }
        return readNewsgroupListing()
    }

    public func listNewsgroups(): ?Array<NewsgroupInfo> {
        if (!NNTPReply.isPositiveCompletion(list())) {
            return None
        }
        return readNewsgroupListing()
    }

    public func listNewsgroups(wildmat: String): ?Array<NewsgroupInfo> {
        if (!NNTPReply.isPositiveCompletion(listActive(wildmat))) {
            return None
        }
        return readNewsgroupListing()
    }

    public func listOverviewFmt(): ?Array<String> {
        if (!NNTPReply.isPositiveCompletion(sendCommand("LIST", "OVERVIEW.FMT"))) {
            return None
        }

        let list = ArrayList<String>()
        try (reader = DotTerminatedMessageReader(StringReader(_socket_.getOrThrow()))) {
            while (let Some(line) <- reader.readln()) {
                list.append(line)
            }
        }
        return list.toArray()
    }

    public func logout(): Bool {
        return NNTPReply.isPositiveCompletion(quit())
    }

    private func parseArticlePointer(reply: String, pointer: ArticleInfo): Unit {
        let tokens = reply.split(" ")
        if (tokens.size >= 3) {
            var i = 1
            try {
                pointer.articleNumber = Int64.parse(tokens[i])
                i++
                pointer.articleId = tokens[i]
                return;
            } catch (_: IllegalArgumentException) {
            }
        }
        throw MalformedServerReplyException("Could not parse article pointer.\nServer reply: " + reply)
    }

    public func postArticle(): ?DotTerminatedMessageWriter<StreamingSocket> {
        if (!NNTPReply.isPositiveIntermediate(post())) {
            return None
        }
        return DotTerminatedMessageWriter(StringWriter(_socket_.getOrThrow()))
    }

    private func readNewsgroupListing(): Array<NewsgroupInfo> {
        let list = ArrayList<NewsgroupInfo>()
        try (reader = DotTerminatedMessageReader(StringReader(_socket_.getOrThrow()))) {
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

    private func retrieve(command: String, articleNumber: Int64, pointer: ?ArticleInfo): ?DotTerminatedMessageReader<StreamingSocket> {
        return retrieve(command, articleNumber.toString(), pointer)
    }

    private func retrieve(command: String, articleId: String, pointer: ?ArticleInfo): ?DotTerminatedMessageReader<StreamingSocket> {
        if (!NNTPReply.isPositiveCompletion(sendCommand(command, articleId))) {
            return None
        }

        if (pointer.isSome()) {
            parseArticlePointer(getReplyString(), pointer.getOrThrow())
        }

        return DotTerminatedMessageReader(StringReader(_socket_.getOrThrow()))
    }

    public func retrieveArticle() {
        return retrieveArticle("")
    }

    public func retrieveArticle(articleId: String) {
        return retrieveArticle(articleId, None)
    }

    public func retrieveArticle(articleId: String, pointer: ?ArticleInfo) {
        return retrieve(NNTPCommand.ARTICLE, articleId, pointer)
    }

    public func retrieveArticle(articleNumber: Int64) {
        return retrieveArticle(articleNumber, None)
    }

    public func retrieveArticle(articleNumber: Int64, pointer: ?ArticleInfo) {
        return retrieve(NNTPCommand.ARTICLE, articleNumber, pointer)
    }

    public func retrieveArticleBody() {
        return retrieveArticleBody("")
    }

    public func retrieveArticleBody(articleId: String) {
        return retrieveArticleBody(articleId, None)
    }

    public func retrieveArticleBody(articleId: String, pointer: ?ArticleInfo) {
        return retrieve(NNTPCommand.BODY, articleId, pointer)
    }

    public func retrieveArticleBody(articleNumber: Int64) {
        return retrieveArticleBody(articleNumber, None)
    }

    public func retrieveArticleBody(articleNumber: Int64, pointer: ?ArticleInfo) {
        return retrieve(NNTPCommand.BODY, articleNumber, pointer)
    }

    public func retrieveArticleHeader() {
        return retrieveArticleHeader("")
    }
    public func retrieveArticleHeader(articleId: String) {
        return retrieveArticleHeader(articleId, None)
    }

    public func retrieveArticleHeader(articleId: String, pointer: ?ArticleInfo) {
        return retrieve(NNTPCommand.HEAD, articleId, pointer)
    }

    public func retrieveArticleHeader(articleNumber: Int64) {
        return retrieveArticleHeader(articleNumber, None)
    }

    public func retrieveArticleHeader(articleNumber: Int64, pointer: ?ArticleInfo) {
        return retrieve(NNTPCommand.HEAD, articleNumber, pointer)
    }

    public func retrieveArticleInfo(articleNumber: Int64) {
        return retrieveArticleInfo(articleNumber.toString())
    }

    public func retrieveArticleInfo(lowArticleNumber: Int64, highArticleNumber: Int64) {
        return retrieveArticleInfo("${lowArticleNumber}-${highArticleNumber}")
    }

    private func retrieveArticleInfo(articleRange: String): ?DotTerminatedMessageReader<StreamingSocket> {
        if (!NNTPReply.isPositiveCompletion(xover(articleRange))) {
            return None
        }
        return DotTerminatedMessageReader(StringReader(_socket_.getOrThrow()))
    }

    public func retrieveHeader(header: String, articleNumber: Int64) {
        return retrieveHeader(header, articleNumber.toString())
    }

    public func retrieveHeader(header: String, lowArticleNumber: Int64, highArticleNumber: Int64) {
        return retrieveHeader(header, "${lowArticleNumber}-${highArticleNumber}")
    }

    private func retrieveHeader(header: String, articleRange: String): ?DotTerminatedMessageReader<StreamingSocket> {
        if (!NNTPReply.isPositiveCompletion(xhdr(header, articleRange))) {
            return None
        }
        return DotTerminatedMessageReader(StringReader(_socket_.getOrThrow()))
    }

    public func selectArticle(pointer: ?ArticleInfo): Bool {
        return selectArticle("", pointer)
    }

    public func selectArticle(articleId: String): Bool {
        return selectArticle(articleId, None)
    }

    public func selectArticle(articleId: String, pointer: ?ArticleInfo): Bool {
        if (!NNTPReply.isPositiveCompletion(stat(articleId))) {
            return false
        }
        if (pointer.isSome()) {
            parseArticlePointer(getReplyString(), pointer.getOrThrow())
        }
        return true
    }

    public func selectArticle(articleNumber: Int64): Bool {
        return selectArticle(articleNumber, None)
    }

    public func selectArticle(articleNumber: Int64, pointer: ?ArticleInfo): Bool {
        if (!NNTPReply.isPositiveCompletion(stat(articleNumber))) {
            return false
        }
        if (pointer.isSome()) {
            parseArticlePointer(getReplyString(), pointer.getOrThrow())
        }
        return true
    }

    public func selectNewsgroup(newsgroup: String): Bool {
        return selectNewsgroup(newsgroup, None)
    }

    public func selectNewsgroup(newsgroup: String, info: ?NewsgroupInfo): Bool {
        if (!NNTPReply.isPositiveCompletion(group(newsgroup))) {
            return false
        }
        if (info.isSome()) {
            parseGroupReply(getReplyString(), info.getOrThrow())
        }
        return true;
    }

    public func selectNextArticle(): Bool {
        return selectNextArticle(None)
    }

    public func selectNextArticle(pointer: ?ArticleInfo): Bool {
        if (!NNTPReply.isPositiveCompletion(next())) {
            return false
        }
        if (pointer.isSome()) {
            parseArticlePointer(getReplyString(), pointer.getOrThrow())
        }
        return true
    }

    public func selectPreviousArticle(): Bool {
        return selectPreviousArticle(None)
    }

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
