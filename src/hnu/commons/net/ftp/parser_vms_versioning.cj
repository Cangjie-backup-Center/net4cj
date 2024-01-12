package hnu.commons.net.ftp

public class VMSVersioningFTPEntryParser <: FTPFileEntryParserImpl {
    public init() {}
    public init(config: ?FTPClientConfig) {}
    public override func parseFTPEntry(listEntry: String): ?FTPFile {
        return FTPFile(listEntry)
    }
}
