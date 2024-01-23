package hnu.commons.net.ftp

from std import convert.Parsable

/**
 * Parser for the Connect Enterprise Unix FTP Server From Sterling Commerce. Here is a sample of the sort of output line this parser processes:
 *
 * <pre>
 * "-C--E-----FTP B QUA1I1      18128       41 Aug 12 13:56 QUADTEST"
 * </pre>
 * <p>
 * Note: EnterpriseUnixFTPEntryParser can only be instantiated through the DefaultFTPParserFactory by class name. It will not be chosen by the autodetection
 * scheme.
 * </p>
 *
 */
public class EnterpriseUnixFTPEntryParser <: RegexFTPFileEntryParserImpl {

    /**
     * months abbreviations looked for by this parser. Also used to determine <b>which</b> month has been matched by the parser.
     */
    private static let MONTHS = "(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)"

    /**
     * this is the regular expression used by this parser.
     */
    private static let REGEX = "(([\\-]|[A-Z])([\\-]|[A-Z])([\\-]|[A-Z])([\\-]|[A-Z])([\\-]|[A-Z])" +
        "([\\-]|[A-Z])([\\-]|[A-Z])([\\-]|[A-Z])([\\-]|[A-Z])([\\-]|[A-Z]))" + "(\\S*)\\s*" + // 12
        "(\\S+)\\s*" + // 13
        "(\\S*)\\s*" + // 14 user
        "(\\d*)\\s*" + // 15 group
        "(\\d*)\\s*" + // 16 filesize
        MONTHS + // 17 month
        "\\s*" + // TODO should the space be optional?
        // TODO \\d* should be \\d? surely ? Otherwise 01111 is allowed
        "((?:[012]\\d*)|(?:3[01]))\\s*" + // 18 date [012]\d* or 3[01]
        "((\\d\\d\\d\\d)|((?:[01]\\d)|(?:2[0123])):([012345]\\d))\\s" +
    // 20 \d\d\d\d = year OR
    // 21 [01]\d or 2[0123] hour + ':'
    // 22 [012345]\d = minute
    "(\\S*)(\\s*.*)" // 23 name

    /**
     * The sole constructor for a EnterpriseUnixFTPEntryParser object.
     *
     */
    public init() {
        super(REGEX)
    }

    /**
     * Parses a line of a unix FTP server file listing and converts it into a usable format in the form of an <code> FTPFile </code> instance. If the file
     * listing line doesn't describe a file, <code> null </code> is returned, otherwise a <code> FTPFile </code> instance representing the files in the
     * directory is returned.
     *
     * @param entry A line of text from the file listing
     * @return An FTPFile instance corresponding to the supplied entry
     */
    public override func parseFTPEntry(entry: String): ?FTPFile {
        let file = FTPFile()
        file.setRawListing(entry)

        if (matches(entry)) {
            let usr = group(14)
            let grp = group(15)
            let filesize = group(16)
            let mo = group(17)
            let da = group(18)
            let yr = group(20)
            let hr = group(21)
            let min = group(22)
            let name = group(23)

            file.setType(FTPFile.FILE_TYPE)
            file.setUser(usr.getOrThrow())
            file.setGroup(grp.getOrThrow())
            try {
                file.setSize(Int64.parse(filesize.getOrThrow()))
            } catch (_: IllegalArgumentException) {
                // intentionally do nothing
            }

            let pos = MONTHS.indexOf(mo.getOrThrow()).getOrThrow()
            let month = pos / 4
            try {
                let time: DateTime
                if (yr.isSome()) {
                    // it's a year; there are no hours and minutes
                    time = DateTime.of(
                        year: Int64.parse(yr.getOrThrow()),
                        month: month,
                        dayOfMonth: Int64.parse(da.getOrThrow())
                    )
                } else {
                    let now = DateTime.now()
                    // it must be hour/minute, or we wouldn't have matched
                    time = DateTime.of(
                        year: now.year,
                        month: month,
                        dayOfMonth: Int64.parse(da.getOrThrow()),
                        hour: Int64.parse(hr.getOrThrow()),
                        minute: Int64.parse(min.getOrThrow())
                    )
                    // if the time we're reading is greater than now, it must be last year
                    if (now < time) {
                        time.addYears(-1)
                    }
                }
                file.setTimestamp(time)
            } catch (_: IllegalArgumentException) {
                // do nothing, date will be uninitialized
            }
            file.setName(name.getOrThrow())

            return file
        }
        return None
    }
}
