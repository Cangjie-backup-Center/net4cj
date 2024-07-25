package hnu.commons.net.smtp

public class SMTPConnectionClosedException <: Exception {
    private static let serialVersionUID = 626520434326660627

    public init() {
    }

    public SMTPConnectionClosedException(message: String) {
        super(message)
    }
}
