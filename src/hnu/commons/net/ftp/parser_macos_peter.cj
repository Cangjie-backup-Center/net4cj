package hnu.commons.net.ftp

/**
 * Implementation FTPFileEntryParser and FTPFileListParser for pre MacOS-X Systems.
 */
public class MacOsPeterFTPEntryParser <: ConfigurableFTPFileEntryParserImpl {
    static let DEFAULT_DATE_FORMAT = "MMM d yyyy"; // Nov 9 2001

    static let DEFAULT_RECENT_DATE_FORMAT = "MMM d HH:mm"; // Nov 9 20:06

    /**
     * this is the regular expression used by this parser.
     *
     * Permissions: r the file is readable w the file is writable x the file is executable - the indicated permission is not granted L mandatory locking occurs
     * during access (the set-group-ID bit is on and the group execution bit is off) s the set-user-ID or set-group-ID bit is on, and the corresponding user or
     * group execution bit is also on S undefined bit-state (the set-user-ID bit is on and the user execution bit is off) t the 1000 (octal) bit, or sticky bit,
     * is on [see chmod(1)], and execution is on T the 1000 bit is turned on, and execution is off (undefined bit-state) e z/OS external link bit
     */
    private static let REGEX = "([bcdelfmpSs-])" + // type (1)
        "(((r|-)(w|-)([xsStTL-]))((r|-)(w|-)([xsStTL-]))((r|-)(w|-)([xsStTL-])))\\+?\\s+" + // permission
        "(" + "(folder\\s+)" + "|" +
        "((\\d+)\\s+(\\d+)\\s+)" + // resource size & data size
        ")" + "(\\d+)\\s+" + // size
        /*
         * numeric or standard format date: yyyy-mm-dd (expecting hh:mm to follow) MMM [d]d [d]d MMM N.B. use non-space for MMM to allow for languages such
         * as German which use diacritics (e.g. umlaut) in some abbreviations.
         */
        "((?:\\d+[-/]\\d+[-/]\\d+)|(?:\\S{3}\\s+\\d{1,2})|(?:\\d{1,2}\\s+\\S{3}))\\s+" +
        /*
         * year (for non-recent standard format) - yyyy or time (for numeric or recent standard format) [h]h:mm
         */
        "(\\d+(?::\\d+)?)\\s+" +
        "(\\S*)(\\s*.*)" // the rest

    /**
     * The default constructor for a UnixFTPEntryParser object.
     */
    public init() {
        this(None)
    }

    /**
     * This constructor allows the creation of a UnixFTPEntryParser object with something other than the default configuration.
     *
     * @param config The {@link FTPClientConfig configuration} object used to configure this parser.
     */
    public init(config: ?FTPClientConfig) {
        super(REGEX)
        configure(config)
    }

    /**
     * Defines a default configuration to be used when this class is instantiated without a {@link FTPClientConfig FTPClientConfig} parameter being specified.
     *
     * @return the default configuration for this parser.
     */
    protected override func getDefaultConfiguration(): FTPClientConfig {
        return FTPClientConfig(FTPClientConfig.SYST_UNIX, DEFAULT_DATE_FORMAT, DEFAULT_RECENT_DATE_FORMAT)
    }

    /**
     * Parses a line of a unix (standard) FTP server file listing and converts it into a usable format in the form of an <code> FTPFile </code> instance. If the
     * file listing line doesn't describe a file, <code> null </code> is returned, otherwise a <code> FTPFile </code> instance representing the files in the
     * directory is returned.
     *
     * @param entry A line of text from the file listing
     * @return An FTPFile instance corresponding to the supplied entry
     */
    public override func parseFTPEntry(entry: String): ?FTPFile {
        let file = FTPFile()
        file.setRawListing(entry)
        let fileType: Int64
        var isDevice = false

        if (matches(entry)) {
            let typeStr = group(1)
            let hardLinkCount = "0"
            let filesize = group(20)
            let datestr = group(21).getOrThrow() + " " + group(22).getOrThrow()
            var name = group(23).getOrThrow()
            let endtoken = group(24)

            try {
                file.setTimestamp(super.parseTimestamp(datestr));
            } catch (_: IllegalArgumentException) {
                // intentionally do nothing
            }

            // A 'whiteout' file is an ARTIFICIAL entry in any of several types of
            // 'translucent' filesystems, of which a 'union' filesystem is one.

            // bcdelfmpSs-
            match (typeStr.getOrThrow()[0]) {
                case b'd' => fileType = FTPFile.DIRECTORY_TYPE
                case b'e' => // NET-39 => z/OS external link
                fileType = FTPFile.SYMBOLIC_LINK_TYPE
                case b'l' => fileType = FTPFile.SYMBOLIC_LINK_TYPE
                case b'b' | b'c' =>
                    isDevice = true
                    fileType = FTPFile.FILE_TYPE // TODO change this if DEVICE_TYPE implemented
                case b'f' | b'-' => fileType = FTPFile.FILE_TYPE
                case _ => // e.g. ? and w = whiteout
                fileType = FTPFile.UNKNOWN_TYPE
            }

            file.setType(fileType)

            var g = 4
            for (access in 0..3) {
                // Use != '-' to avoid having to check for suid and sticky bits
                file.setPermission(access, FTPFile.READ_PERMISSION, group(g) != "-")
                file.setPermission(access, FTPFile.WRITE_PERMISSION, group(g + 1) != "-")

                let execPerm = group(g + 2).getOrThrow()
                file.setPermission(
                    access,
                    FTPFile.EXECUTE_PERMISSION,
                    execPerm != "-" && !Char(execPerm[0]).isAsciiUpperCase()
                )
                g += 4
            }

            if (!isDevice) {
                try {
                    file.setHardLinkCount(Int64.parse(hardLinkCount))
                } catch (_: IllegalArgumentException) {
                    // intentionally do nothing
                }
            }

            file.setUser("")
            file.setGroup("")

            try {
                file.setSize(Int64.parse(filesize.getOrThrow()))
            } catch (_: IllegalArgumentException) {
                // intentionally do nothing
            }

            if (endtoken.isNone()) {
                file.setName(name)
            } else {
                // oddball cases like symbolic links, file names
                // with spaces in them.
                name += endtoken.getOrThrow()
                if (fileType == FTPFile.SYMBOLIC_LINK_TYPE) {
                    let end = name.indexOf(" -> ")
                    // Give up if no link indicator is present
                    match (end) {
                        case Some(end) =>
                            file.setName(name[0..end])
                            file.setLink(name[end + 4..])
                        case None => file.setName(name)
                    }
                } else {
                    file.setName(name)
                }
            }
            return file
        }
        return None
    }
}
