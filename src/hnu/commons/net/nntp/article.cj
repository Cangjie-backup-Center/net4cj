package hnu.commons.net.nntp

from std import io.OutputStream
from std import console.Console
from std import collection.ArrayList

/**
 * This is a class that contains the basic state needed for message retrieval and threading.
 */
public class Article <: Threadable {
    /**
     * Recursive method that traverses a pre-threaded graph (or tree) of connected Article objects and prints them out.
     *
     * @param article the root of the article 'tree'
     * @since 3.4
     */
    public static func printThread(article: Article): Unit {
        printThread(article, 0, Console.stdOut)
    }

    /**
     * Recursive method that traverses a pre-threaded graph (or tree) of connected Article objects and prints them out.
     *
     * @param article the root of the article 'tree'
     * @param depth   the current tree depth
     */
    public static func printThread(article: Article, depth: Int64): Unit {
        printThread(article, depth, Console.stdOut)
    }

    /**
     * Recursive method that traverses a pre-threaded graph (or tree) of connected Article objects and prints them out.
     *
     * @param article the root of the article 'tree'
     * @param depth   the current tree depth
     * @param ps      the PrintStream to use
     * @since 3.4
     */
    public static func printThread(article: Article, depth: Int64, out: OutputStream): Unit {
        for (i in 0..depth) {
            out.write(b"==>")
        }

        out.write("${article.getSubject()}\t${article.getFrom()}\t${article.getArticleId()}\t".toArray())
        if (let Some(kid) <- article.kid) {
            printThread(kid, depth + 1)
        }

        if (let Some(next) <- article.next) {
            printThread(next, depth)
        }
    }

    /**
     * Recursive method that traverses a pre-threaded graph (or tree) of connected Article objects and prints them out.
     *
     * @param article the root of the article 'tree'
     * @param ps      the PrintStream to use
     * @since 3.4
     */
    public static func printThread(article: Article, out: OutputStream) {
        printThread(article, 0, out)
    }

    private var articleNumber: Int64 = -1
    private var subject: String = ""
    private var date: String = ""
    private var articleId: String = ""

    private var simplifiedSubjectCache: String = ""

    private var `from`: String = ""
    private var references: ?ArrayList<String> = None

    private var isReply: Bool = false

    public var kid: ?Article = None
    public var next: ?Article = None

    public init() {
        articleNumber = -1 // isDummy
    }

    /**
     * Adds a message-id to the list of messages that this message references (i.e. replies to)
     *
     * @param msgId the message id to add
     */
    public func addReference(msgId: String) {
        if (references == None) {
            references = ArrayList<String>()
        }
        let refs = references.getOrThrow()
        isReply = true
        refs.appendAll(msgId.split(" "))
    }

    private func flushSubjectCache() {
        simplifiedSubjectCache = ""
    }

    public func getArticleId() {
        return articleId
    }

    public func getArticleNumber() {
        return articleNumber
    }

    public func getDate() {
        return date
    }

    public func getFrom() {
        return `from`
    }

    /**
     * Returns the MessageId references as an array of Strings
     *
     * @return an array of message-ids
     */
    public func getReferences(): Array<String> {
        return references?.toArray() ?? []
    }

    public func getSubject() {
        return subject
    }

    public override func isDummy() {
        return articleNumber == -1
    }

    public override func makeDummy(): Threadable {
        return Article()
    }

    public override func messageThreadId() {
        return articleId
    }

    public override func messageThreadReferences() {
        return getReferences()
    }

    public func setArticleId(string: String): Unit {
        articleId = string
    }

    public func setArticleNumber(num: Int64): Unit {
        articleNumber = num
    }

    public override func setChild(child: Threadable): Unit {
        this.kid = child as Article
        flushSubjectCache()
    }

    public func setDate(str: String): Unit {
        date = str
    }

    public func setFrom(str: String): Unit {
        `from` = str
    }

    public override func setNext(next: Threadable): Unit {
        this.next = next as Article
        flushSubjectCache()
    }

    public func setSubject(sub: String): Unit {
        subject = sub
    }

    public override func simplifiedSubject(): String {
        if (simplifiedSubjectCache == "") {
            simplifySubject()
        }
        return simplifiedSubjectCache
    }

    // DEPRECATED METHODS - for API compatibility only - DO NOT USE

    /**
     * Attempts to parse the subject line for some typical reply signatures, and strip them out
     *
     */
    private func simplifySubject(): Unit {
        var start = 0
        let subject = getSubject()
        let len = subject.size
        var done = false
        while (!done) {
            done = true

            // skip whitespace
            // "Re: " breaks this
            while (start < len && subject[start] == b' ') {
                start++;
            }

            if (start < len - 2 && (subject[start] == b'r' || subject[start] == b'R') && (subject[start + 1] == b'e' ||
                subject[start + 1] == b'E')) {
                if (subject[start + 2] == b':') {
                    start += 3 // Skip "Re:"
                    done = false
                } else if (start < len - 2 && (subject[start + 2] == b'[' || subject[start + 2] == b'(')) {
                    var i = start + 3

                    while (i < len && subject[i] >= b'0' && subject[i] <= b'9') {
                        i++
                    }

                    if (i < len - 1 && (subject[i] == b']' || subject[i] == b')') && subject[i + 1] == b':') {
                        start = i + 2
                        done = false
                    }
                }
            }

            if ("(no subject)" == simplifiedSubjectCache) {
                simplifiedSubjectCache = ""
            }

            var end = len

            while (end > start && subject[end - 1] < b' ') {
                end--
            }

            if (start == 0 && end == len) {
                simplifiedSubjectCache = subject
            } else {
                simplifiedSubjectCache = subject[start..end]
            }
        }
    }

    public override func subjectIsReply() {
        return isReply
    }

    public func toString() {
        return articleNumber.toString() + " " + articleId + " " + subject;
    }
}
