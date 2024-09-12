package commonsNet.ftp


import std.convert.Parsable

/**一个用于早期 macOS-X 系统的 FTP 文件条目解析器的实现类。*/
public class MacOsPeterFTPEntryParser <: ConfigurableFTPFileEntryParserImpl {
    /**默认的日期格式。*/
    static let DEFAULT_DATE_FORMAT = "MMM d yyyy"; // Nov 9 2001

    /**默认的最近日期格式。*/
    static let DEFAULT_RECENT_DATE_FORMAT = "MMM d HH:mm"; // Nov 9 20:06

    /**MacOsPeterFTPEntryParser 使用的正则表达式。*/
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

    /**构造一个默认的 MacOsPeterFTPEntryParser 实例。*/
    public init() {
        this(None)
    }

    /**
     * 构造一个 MacOsPeterFTPEntryParser 实例，并使用给定 {@link FTPClientConfig }进行配置。
     * @param config 用于配置此解析器的 FTPClientConfig 对象
     */
    public init(config: ?FTPClientConfig) {
        super(REGEX)
        configure(config)
    }

    /**
     * 获取在没有显式指定 FTPClientConfig 参数时使用的默认 FTP 客户端配置。
     *
     * @return 此解析器的默认配置。
     */
    protected override func getDefaultConfiguration(): FTPClientConfig {
        return FTPClientConfig(FTPClientConfig.SYST_UNIX, DEFAULT_DATE_FORMAT, DEFAULT_RECENT_DATE_FORMAT)
    }

    /**
     * 解析 unix FTP 服务器文件列表中的一行，并将其转换为 FTPFile 实例。如果文件列表行不描述文件，则返回 None 。
     * @param entry 文件列表中的一行文本
     * @return 对应于提供的条目的 FTPFile 实例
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
                    execPerm != "-" && !Rune(execPerm[0]).isAsciiUpperCase()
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
