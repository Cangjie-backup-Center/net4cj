package commonsNet.smtp

import std.collection.ArrayList

/**
 * 用于表示正向和反向转发路径的类。
 *
 * SMTP MAIL命令需要反向转发路径，而SMTP RCPT命令需要正向转发路径。有关更多详细信息，请参阅RFC 821。一般情况不必处理转发路径。
 *
 * @see SMTPClient
 */
public class RelayPath <: ToString {
    private let path = ArrayList<String>()
    private let emailAddress: String

    /**
     * 使用指定的电子邮件地址作为最终目的地创建转发路径。
     *
     * @param emailAddress 目标电子邮件地址。
     */
    public RelayPath(emailAddress: String) {
        this.emailAddress = emailAddress
    }

    /**
     * 将邮件中继主机添加到中继路径。主机从左向右添加。例如，下面将创建路径
     * <code><b> &lt; @bar.com,@foo.com:foobar@foo.com &gt; </b></code>
     *
     * <pre>
     * let path = RelayPath("foobar@foo.com")
     * path.addRelay("bar.com")
     * path.addRelay("foo.com")
     * </pre>
     *
     * @param hostname 要添加到转发路径的主机。
     */
    public func addRelay(hostname: String) {
        this.path.append(hostname)
    }

    /**
     * 返回转发路径的正确格式的字符串表示。
     *
     * @return 转发路径的正确格式的字符串表示。
     */
    public func toString(): String {
        var buffer = StringBuilder()
        buffer.append('<')
        var hosts = this.path.iterator()
        if (let Some(val) <- hosts.next()) {
            buffer.append('@')
            buffer.append(val)

            while (let Some(val) <- hosts.next()) {
                buffer.append(",@")
                buffer.append(val)
            }

            buffer.append(':')
        }

        buffer.append(this.emailAddress)
        buffer.append('>')
        return buffer.toString()
    }
}
