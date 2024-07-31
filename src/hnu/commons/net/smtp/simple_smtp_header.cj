package hnu.commons.net.smtp

from std import time.DateTime

/**
 * 此类用于构造电子邮件消息的最低可接受标头。要构造更复杂的标头，您应该参考RFC 5322。\n
 *
 * 该类的主要目的是简化邮件发送过程，使程序员无需显式格式化简单的消息头。例如：\n
 *
 * <pre>
 * let writer = client.sendMessageData()
 * if (writer == None) // failure
 *   return false
 * header =
 *     SimpleSMTPHeader("foobar@foo.com", "foo@bar.com" "Just testing")
 * header.addCC("bar@foo.com")
 * header.addHeaderField("Organization", "Foobar, Inc.")
 * writer.write(header.toString())
 * writer.write("This is just a test")
 * writer.close()
 * if (!client.completePendingCommand()) // failure
 *   return false
 * </pre>
 *
 * @see SMTPClient
 */
public class SimpleSMTPHeader <: ToString {
    private let `from`: String
    private let subject: ?String
    private let to: ?String
    private let headerFields: StringBuilder
    private var hasHeaderDate: Bool
    private var cc: ?StringBuilder

    /**
     * 创建一个新的SimpleSMTPHeader实例，该实例使用给定的from、to和subject标头字段值进行初始化。
     *
     * @param from    <code>From:</code>标头字段的值。 发送者
     * @param to      <code>To:</code>标头字段的值。 接收者的邮箱地址
     * @param subject <code>Subject:</code>标头字段的值。邮件的主题
     */
    public SimpleSMTPHeader(`from`: String, to: ?String, subject: ?String) {
        this.`from` = `from`
        this.to = to
        this.subject = subject
        this.headerFields = StringBuilder()
        this.cc = None
        this.hasHeaderDate = false
    }

    /**
     * 将具有给定值的任意标头字段添加到标头中。当SimpleSMTPHeader转换为字符串时，这些标头将写在From、To、Subject和Cc字段之前。示例用法如下：
     *
     * <pre>
     * header.addHeaderField("Organization", "Foobar, Inc.")
     * </pre>
     *
     * @param headerField 要添加的标头字段，不包括冒号。
     * @param value       添加的标头字段的值。
     */
    public func addHeaderField(headerField: String, value: String) {
        if (!this.hasHeaderDate && "Date" == headerField) {
            this.hasHeaderDate = true
        }

        this.headerFields.append(headerField)
        this.headerFields.append(": ")
        this.headerFields.append(value)
        this.headerFields.append('\n')
    }

    /**
     * 在CC（抄送）列表中添加电子邮件地址。
     *
     * @param address 要添加到CC列表的电子邮件地址。
     */
    public func addCC(address: String) {
        match (cc) {
            case Some(cc) => cc.append(", ")
            case None => this.cc = StringBuilder()
        }
        let cc = this.cc.getOrThrow()
        cc.append(", ")
        cc.append(address)
    }

    /**
     * 将SimpleSMTPHeader转换为字符串形式的格式正确的标头，包括用于将标题与文章正文分隔开的空行。字段CC和Subject仅在非空时才包括在内。
     *
     * @return 字符串形式的消息头。
     */
    public func toString(): String {
        let header = StringBuilder()

        if (!this.hasHeaderDate) {
            this.addHeaderField("Date", DateTime.now().toString("www, dd MMM yyyy HH:mm:ss Z"))
        }

        if (this.headerFields.size > 0) {
            header.append(this.headerFields.toString())
        }

        header.append("From: ")
        header.append(this.`from`)
        header.append("\n")

        ifSome(this.to) {
            to =>
            header.append("To: ")
            header.append(to)
            header.append("\n")
        }

        ifSome(this.cc) {
            cc =>
            header.append("Cc: ")
            header.append(cc.toString())
            header.append("\n")
        }

        ifSome(this.subject) {
            subject =>
            header.append("Subject: ")
            header.append(subject)
            header.append("\n")
        }

        header.append('\n')
        return header.toString()
    }
}
