package hnu.commons.net.ftp

public class MVSFTPEntryParser <: FTPFileEntryParserImpl {
    public override func parseFTPEntry(listEntry: String): ?FTPFile {
        return FTPFile(listEntry)
    }
}
