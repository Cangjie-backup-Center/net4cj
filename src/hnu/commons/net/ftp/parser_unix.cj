package hnu.commons.net.ftp

public class UnixFTPEntryParser <: FTPFileEntryParserImpl {

    static let DEFAULT_DATE_FORMAT = "MMM d yyyy"; // Nov 9 2001

    static let DEFAULT_RECENT_DATE_FORMAT = "MMM d HH:mm"; // Nov 9 20:06


    public init() {}
    public init(config: ?FTPClientConfig) {}
    public init(config: ?FTPClientConfig, trimLeadingSpaces: Bool) {}
    public override func parseFTPEntry(listEntry: String): ?FTPFile {
        return FTPFile(listEntry)
    }
}