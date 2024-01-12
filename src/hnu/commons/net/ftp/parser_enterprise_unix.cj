package hnu.commons.net.ftp

public class EnterpriseUnixFTPEntryParser <: FTPFileEntryParserImpl {
    public override func parseFTPEntry(listEntry: String): ?FTPFile {
        return FTPFile(listEntry)
    }
}