package commonsNet.nntp

/**
 * 此类用于构造大多数新闻阅读器可接受的最小标头。
 *
 * 要构建更复杂的头，您应该参考RFC 822。\n
 * 该类的主要目的是简化文章发布过程，使程序员不必显式地格式化文章标题。
 * 例如：\n
 * <pre>
 * let writer = client.postArticle()
 * if (writer.isNone()) // failure
 *     return false
 * header = SimpleNNTPHeader("foobar@foo.com", "Just testing")
 * header.addNewsgroup("alt.test")
 * header.addHeaderField("Organization", "Foobar, Inc.")
 * writer.write(header.toString())
 * writer.write("This is just a test")
 * writer.close()
 * if (!client.completePendingCommand()) // failure
 *     return false
 * </pre>
 *
 * @see NNTPClient
 */
public class SimpleNNTPHeader <: ToString {
    private let subject: String
    private let `from`: String
    private let newsgroups: StringBuilder
    private let headerFields: StringBuilder
    private var newsgroupCount = 0

    /**
     * 创建一个新的SimpleNNTPHeader实例，该实例使用给定的from和subject标头字段值初始化。
     *
     * @param from    <code>From:</code>字段的值。这应该是文章发布者的电子邮件地址。
     * @param subject <code>Subject:</code>字段的值。这应该是文章的主题。
     */
    public SimpleNNTPHeader(`from`: String, subject: String) {
        this.`from` = `from`
        this.subject = subject
        this.newsgroups = StringBuilder()
        this.headerFields = StringBuilder()
        this.newsgroupCount = 0
    }

    /**
     * 将具有给定值的任意字段添加到标头信息中。当SimpleNNTPHeader转换为字符串时，这些头信息将写在From、Newsgroups和Subject字段之后。
     *
     * 例如：\n
     *
     * <pre>
     * header.addHeaderField("Organization", "Foobar, Inc.")
     * </pre>
     *
     * @param headerField 要添加的标头字段，不包括冒号。
     * @param value       添加的标头字段的值。
     */
    public func addHeaderField(headerField: String, value: String): Unit {
        headerFields.append(headerField)
        headerFields.append(": ")
        headerFields.append(value)
        headerFields.append('\n')
    }

    /**
     * 将新闻组添加到<code>Newsgroups: </code>字段中。
     *
     * @param newsgroup 要添加到新闻组表中的新闻组。
     */
    public func addNewsgroup(newsgroup: String) {
        if (newsgroupCount > 0) {
            newsgroups.append(',')
        }
        newsgroups.append(newsgroup)
        newsgroupCount++
    }

    /**
     * 返回<code>From:</code>标头字段中的地址。
     *
     * @return 发件人地址。
     */
    public func getFromAddress() {
        return `from`
    }

    /**
     * 返回<code>Newsgroups:</code>字段的内容。
     *
     * @return 文章要发布到的新闻组的逗号分隔列表。
     */
    public func getNewsgroups() {
        return newsgroups.toString()
    }

    /**
     * 返回<code>Subject:</code>字段中的主题。
     *
     * @return 主题
     */
    public func getSubject() {
        return subject
    }

    /**
     * 将SimpleNNTPHeader转换为字符串形式的格式化的标头，包括用于将标头与文章正文分隔开的空行。
     *
     * @return 字符串形式的标头信息。
     */
    public override func toString(): String {
        let header = StringBuilder()

        header.append("From: ")
        header.append(`from`)
        header.append("\nNewsgroups: ")
        header.append(newsgroups.toString())
        header.append("\nSubject: ")
        header.append(subject)
        header.append('\n')
        if (headerFields.size > 0) {
            header.append(headerFields.toString())
        }
        header.append('\n')

        return header.toString()
    }
}
