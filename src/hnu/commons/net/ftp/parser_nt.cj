package hnu.commons.net.ftp

public class NTFTPEntryParser <: FTPFileEntryParserImpl {
    public init() {}
    public init(config: ?FTPClientConfig) {}
    public override func parseFTPEntry(listEntry: String): ?FTPFile {
        return FTPFile(listEntry)
    }
}