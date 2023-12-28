package hnu.commons.net.ftp

public class FTPConnectionClosedException <: Exception {
    public init() {}

    public init(message: String) {
        super(message)
    }
}
