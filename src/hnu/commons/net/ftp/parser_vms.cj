package hnu.commons.net.ftp

public class VMSFTPEntryParser <: FTPFileEntryParserImpl {
    public override func parseFTPEntry(listEntry: String): ?FTPFile {
        return FTPFile(listEntry)
    }
}