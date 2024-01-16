package hnu.commons.net.ftp

public class MLSxEntryParser <: FTPFileEntryParserImpl {

    private static let INSTANCE = MLSxEntryParser()


    public static func getInstance() {
        return INSTANCE
    }

    public override func parseFTPEntry(listEntry: String): ?FTPFile {
        return FTPFile(listEntry)
    }

    public static func parseEntry( entry:String) {
        return INSTANCE.parseFTPEntry(entry)
    }

    public static func parseGMTdateTime(timestamp:String):DateTime{
        return DateTime.parse(timestamp)
    }
}