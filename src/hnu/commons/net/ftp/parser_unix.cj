package hnu.commons.net.ftp

from std import regex.*
from std import collection.ArrayList
from std import convert.*

public class UnixFTPEntryParser <: ConfigurableFTPFileEntryParserImpl {

    static let DEFAULT_DATE_FORMAT = "MMM d yyyy" // Nov 9 2001

    static let DEFAULT_RECENT_DATE_FORMAT = "MMM d HH:mm" // Nov 9 20:06

    static let NUMERIC_DATE_FORMAT = "yyyy-MM-dd HH:mm" // 2001-11-09 20:06

    // Suffixes used in Japanese listings after the numeric values
    private static let JA_MONTH = "\u{6708}"
    private static let JA_DAY = "\u{65e5}"
    private static let JA_YEAR = "\u{5e74}"

    private static let DEFAULT_DATE_FORMAT_JA = "M'" + JA_MONTH + "' d'" + JA_DAY + "' yyyy'" + JA_YEAR + "'" // 6月 3日 2003年

    private static let DEFAULT_RECENT_DATE_FORMAT_JA = "M'" + JA_MONTH + "' d'" + JA_DAY + "' HH:mm" // 8月 17日 20:10

    private static let TOTAL_PATTERN = Regex("^total \\d+$")

    /**
     * Some Linux distributions are now shipping an FTP server which formats file listing dates in an all-numeric format: <code>"yyyy-MM-dd HH:mm</code>. This
     * is a very welcome development, and hopefully it will soon become the standard. However, since it is so new, for now, and possibly forever, we merely
     * accommodate it, but do not make it the default.
     * <p>
     * For now end users may specify this format only via <code>UnixFTPEntryParser(FTPClientConfig)</code>. Steve Cohen - 2005-04-17
     */
    public static let NUMERIC_DATE_CONFIG: FTPClientConfig = FTPClientConfig(FTPClientConfig.SYST_UNIX, NUMERIC_DATE_FORMAT, None)

    /**
     * this is the regular expression used by this parser.
     *
     * Permissions: r the file is readable w the file is writable x the file is executable - the indicated permission is not granted L mandatory locking occurs
     * during access (the set-group-ID bit is on and the group execution bit is off) s the set-user-ID or set-group-ID bit is on, and the corresponding user or
     * group execution bit is also on S undefined bit-state (the set-user-ID bit is on and the user execution bit is off) t the 1000 (octal) bit, or sticky bit,
     * is on [see chmod(1)], and execution is on T the 1000 bit is turned on, and execution is off (undefined bit-state) e z/OS external link bit. Final letter
     * may be appended: + file has extended security attributes (e.g. ACL) Note: local listings on MacOSX also use '@'; this is not allowed for here as does not
     * appear to be shown by FTP servers {@code @} file has extended attributes
     */
    private static let REGEX = "([bcdelfmpSs-])" + // file type
            "(((r|-)(w|-)([xsStTL-]))((r|-)(w|-)([xsStTL-]))((r|-)(w|-)([xsStTL-])))\\+?" +  // permissions

            "\\s*" +  // separator TODO why allow it to be omitted??

            "(\\d+)" + // link count

            "\\s+" + // separator

            "(?:(\\S+(?:\\s\\S+)*?)\\s+)?" + // owner name (optional spaces)
            "(?:(\\S+(?:\\s\\S+)*)\\s+)?" + // group name (optional spaces)
            "(\\d+(?:,\\s*\\d+)?)" + // size or n,m

            "\\s+" + // separator

            /*
             * numeric or standard format date: yyyy-mm-dd (expecting hh:mm to follow) MMM [d]d [d]d MMM N.B. use non-space for MMM to allow for languages such
             * as German which use diacritics (e.g. umlaut) in some abbreviations. Japanese uses numeric day and month with suffixes to distinguish them [d]dXX
             * [d]dZZ
             */
            "(" + "(?:\\d+[-/]\\d+[-/]\\d+)" + // yyyy-mm-dd
            "|(?:\\S{3}\\s+\\d{1,2})" + // MMM [d]d
            "|(?:\\d{1,2}\\s+\\S{3})" + // [d]d MMM
            "|(?:\\d{1,2}" + JA_MONTH + "\\s+\\d{1,2}" + JA_DAY + ")" + ")" + 

            "\\s+" + // separator

            /*
             * year (for non-recent standard format) - yyyy or time (for numeric or recent standard format) [h]h:mm or Japanese year - yyyyXX
             */
            "((?:\\d+(?::\\d+)?)|(?:\\d{4}" + JA_YEAR + "))" + // (20)

            "\\s" + // separator

            "(.*)" // the rest (21)

    // if true, leading spaces are trimmed from file names
    // this was the case for the original implementation
    let trimLeadingSpaces: ?Bool // package protected for access from test code

    /**
     * The default constructor for a UnixFTPEntryParser object.
     *
     * @throws IllegalArgumentException Thrown if the regular expression is unparseable. Should not be seen under normal conditions.
     *                                  If this exception is seen, this is a sign that {@code REGEX} is not a valid regular expression.
     */

    public init() {
        super(REGEX)
        this.trimLeadingSpaces = None
        configure(None)
    }

    /**
     * This constructor allows the creation of a UnixFTPEntryParser object with something other than the default configuration.
     *
     * @param config The {@link FTPClientConfig configuration} object used to configure this parser.
     * @throws IllegalArgumentException Thrown if the regular expression is unparseable. Should not be seen under normal conditions.
     *                                  If this exception is seen, this is a sign that {@code REGEX} is not a valid regular expression.
     * @since 1.4
     */
    public init(config: ?FTPClientConfig) {
        super(REGEX)
        this.trimLeadingSpaces = false
        configure(config)
    }

    /**
     * This constructor allows the creation of a UnixFTPEntryParser object with something other than the default configuration.
     *
     * @param config            The {@link FTPClientConfig configuration} object used to configure this parser.
     * @param trimLeadingSpaces if {@code true}, trim leading spaces from file names
     * @throws IllegalArgumentException Thrown if the regular expression is unparseable. Should not be seen under normal conditions.
     *                                  If this exception is seen, this is a sign that {@code REGEX} is not a valid regular expression.
     * @since 3.4
     */
    public init(config: ?FTPClientConfig, _trimLeadingSpaces: Bool) {
        super(REGEX)
        this.trimLeadingSpaces = _trimLeadingSpaces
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
        let _type: Int64
        var isDevice: Bool = false

        if (matches(entry)) {
            let typeStr = group(1).getOrThrow()
            let hardLinkCount = group(15).getOrThrow()
            let usr = group(16).getOrThrow()
            let grp = group(17).getOrThrow()
            let filesize = group(18).getOrThrow()
            let datestr = group(19).getOrThrow() + " " + group(20).getOrThrow()
            var name = group(21).getOrThrow()
            if (trimLeadingSpaces.isNone()) {
                name = Regex("^\\s+").matcher(name).replace("")
            }

            try {
                if (group(19).getOrThrow().contains(JA_MONTH)) { // special processing for Japanese format
                    let jaParser = FTPTimestampParserImpl()
                    jaParser.configure(FTPClientConfig(FTPClientConfig.SYST_UNIX, DEFAULT_DATE_FORMAT_JA, DEFAULT_RECENT_DATE_FORMAT_JA))
                    file.setTimestamp(jaParser.parseTimestamp(datestr))
                } else {
                    file.setTimestamp(super.parseTimestamp(datestr))
                }
            } catch (e: Exception) {
                // intentionally do nothing
            }

            // A 'whiteout' file is an ARTIFICIAL entry in any of several types of
            // 'translucent' filesystems, of which a 'union' filesystem is one.

            // bcdelfmpSs-
            match (typeStr[0]) {
            case b'd' =>
                _type = FTPFile.DIRECTORY_TYPE
            case b'e' => // NET-39 => z/OS external link
                _type = FTPFile.SYMBOLIC_LINK_TYPE
            case b'l' =>
                _type = FTPFile.SYMBOLIC_LINK_TYPE
            case b'b' | b'c' =>
                isDevice = true
                _type = FTPFile.FILE_TYPE // TODO change this if DEVICE_TYPE implemented
            case b'f' | b'-'=>
                _type = FTPFile.FILE_TYPE
            case _ => // e.g. ? and w = whiteout
                _type = FTPFile.UNKNOWN_TYPE
            }

            file.setType(_type)

            var g = 4
            for (access in 0..3) {
                // Use != '-' to avoid having to check for suid and sticky bits
                file.setPermission(access, FTPFile.READ_PERMISSION, group(g).getOrThrow() != "-")
                file.setPermission(access, FTPFile.WRITE_PERMISSION, group(g + 1).getOrThrow() != "-")

                let execPerm = group(g + 2).getOrThrow()
                file.setPermission(access, FTPFile.EXECUTE_PERMISSION, execPerm != "-" && !Char(execPerm[0]).isAsciiUpperCase())

                g += 4
            }

            if (!isDevice) {
                try {
                    file.setHardLinkCount(Int64.parse(hardLinkCount))
                } catch (e: Exception) {
                    // intentionally do nothing
                }
            }

            file.setUser(usr)
            file.setGroup(grp)

            try {
                file.setSize(Int64.parse(filesize))
            } catch (e: Exception ) {
                // intentionally do nothing
            }

            // oddball cases like symbolic links, file names
            // with spaces in them.
            if (_type == FTPFile.SYMBOLIC_LINK_TYPE) {

                let end: Int64 = name.indexOf(" -> ").getOrThrow()
                // Give up if no link indicator is present
                if (end == -1) {
                    file.setName(name)
                } else {
                    file.setName(name[0..end])
                    file.setLink(name[end + 4 .. name.size])
                }

            } else {
                file.setName(name)
            }
            return file
        }
        return None
    }
    /**
     * Preparses the list to discard "total nnn" lines.
     */
    public override func preParse(original: ArrayList<String>): ArrayList<String> {
        // NET-389
        original.removeIf{entry => TOTAL_PATTERN.matcher(entry).fullMatch().isSome()}
        return original
    }
}