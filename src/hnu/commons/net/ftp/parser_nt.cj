package hnu.commons.net.ftp

from std import convert.Parsable

public class NTFTPEntryParser <: ConfigurableFTPFileEntryParserImpl {
    private static let DEFAULT_DATE_FORMAT = "MM-dd-yy hh:mma"; // 11-09-01 12:30PM

    private static let DEFAULT_DATE_FORMAT2 = "MM-dd-yy HH:mm"; // 11-09-01 18:30

    /**
     * this is the regular expression used by this parser.
     */
    private static let REGEX = "(\\d\\S+)\\s+(\\S+)\\s+" + //MM-dd-yy whitespace hh:mma|kk:mm; swallow trailing spaces
    "(?:(<DIR>)|([0-9]+))\\s+" + // <DIR> or ddddd; swallow trailing spaces
    "(\\S.*)" // First non-space followed by rest of line (name)

    private let timestampParser: FTPTimestampParser

    public init() {
        this(None)
    }

    public init(config: ?FTPClientConfig) {
        super(REGEX)
        let config2 = FTPClientConfig(FTPClientConfig.SYST_NT, DEFAULT_DATE_FORMAT2, None)
        if (let Some(config) <- config) {
            config2.setServerTimeZone(config.getServerTimeZone())
        }
        this.timestampParser = FTPTimestampParserImpl()
        (this.timestampParser as Configurable).getOrThrow().configure(config2)
        configure(config)
    }

    /**
     * Defines a default configuration to be used when this class is instantiated without a {@link FTPClientConfig FTPClientConfig} parameter being specified.
     *
     * @return the default configuration for this parser.
     */
    public override func getDefaultConfiguration(): FTPClientConfig {
        return FTPClientConfig(FTPClientConfig.SYST_NT, DEFAULT_DATE_FORMAT, None)
    }

    /**
     * Parses a line of an NT FTP server file listing and converts it into a usable format in the form of an <code> FTPFile </code> instance. If the file
     * listing line doesn't describe a file, <code> null </code> is returned, otherwise a <code> FTPFile </code> instance representing the files in the
     * directory is returned.
     *
     * @param entry A line of text from the file listing
     * @return An FTPFile instance corresponding to the supplied entry
     */
    public override func parseFTPEntry(entry: String): ?FTPFile {
        let f = FTPFile()
        f.setRawListing(entry)

        if (matches(entry)) {
            let datestr = group(1).getOrThrow() + " " + group(2).getOrThrow()
            let dirString = group(3)
            let size = group(4)
            let name = group(5)

            try {
                f.setTimestamp(super.parseTimestamp(datestr))
            } catch (e: TimeParseException | IllegalArgumentException) {
                // parsing fails, try the other date format
                try {
                    f.setTimestamp(timestampParser.parseTimestamp(datestr))
                } catch (_) {
                    // intentionally do nothing
                }
            }

            match (name) {
                case None | Some(".") | Some("..") => return None
                case Some(name) => f.setName(name)
            }

            if (let Some("<DIR>") <- dirString) {
                f.setType(FTPFile.DIRECTORY_TYPE)
                f.setSize(0)
            } else {
                f.setType(FTPFile.FILE_TYPE)
                f.setSize(Int64.parse(size ?? "0"))
            }

            return f
        }
        return None
    }
}
