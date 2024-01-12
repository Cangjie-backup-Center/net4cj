package hnu.commons.net.ftp

public class MLSxEntryParser <: FTPFileEntryParserImpl {
    public static func getInstance() {
        return MLSxEntryParser()
    }
    public override func parseFTPEntry(listEntry: String): ?FTPFile {
        return FTPFile(listEntry)
    }
}