package hnu.commons.net.ftp

public class UnixFTPEntryParser <: FTPFileEntryParserImpl {
    public init() {}
    public init(config: ?FTPClientConfig) {}
    public init(config: ?FTPClientConfig, trimLeadingSpaces: Bool) {}
    public override func parseFTPEntry(listEntry: String): ?FTPFile {
        return FTPFile(listEntry)
    }
}