package hnu.commons.net.smtp

from std import time.DateTime

public class SimpleSMTPHeader {
    private let subject: String
    private let froms: String
    private let to: String
    private let headerFields: StringBuilder
    private var hasHeaderDate: Bool
    private var cc: StringBuilder

    public SimpleSMTPHeader(froms: String, to: String, subject: String) {
        this.to = to
        this.froms = froms
        this.subject = subject
        this.headerFields = StringBuilder()
        this.cc = StringBuilder()
        this.hasHeaderDate = false
    }

    public func addHeaderField(headerField: String, value: String) {
        if (!this.hasHeaderDate && "Date" == headerField) {
            this.hasHeaderDate = true
        }

        this.headerFields.append(headerField)
        this.headerFields.append(": ")
        this.headerFields.append(value)
        this.headerFields.append('\n')
    }

    public func addCC(address: String) {
        this.cc.append(", ")
        this.cc.append(address)
    }

    public func toString(): String {
        var header = StringBuilder()
        var customPtn = "dd/MM/yyyy HH:mm:ss Z"
        var now = DateTime.now()
        if (!this.hasHeaderDate) {
            this.addHeaderField("Date", now.toString(customPtn))
        }

        if (this.headerFields.size > 0) {
            header.append(this.headerFields.toString())
        }

        header.append("From: ")
        header.append(this.froms)
        header.append("\n")


        header.append("To: ")
        header.append(this.to)
        header.append("\n")

        header.append("Cc: ")
        header.append(this.cc.toString())
        header.append("\n")

        header.append("Subject: ")
        header.append(this.subject)
        header.append("\n")

        header.append('\n')
        return header.toString()
    }
}
