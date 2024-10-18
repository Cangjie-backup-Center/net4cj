package commonsNet.ftp

import std.regex.Regex
import std.collection.ArrayList
import std.collection.LinkedList
import std.convert.Parsable

/**
 * 用于处理 Unix 系统的标准文件列表的解析器。
 */
public class UnixFTPEntryParser <: ConfigurableFTPFileEntryParserImpl {

    /**默认的日期格式。*/
    static let DEFAULT_DATE_FORMAT = "MMM d yyyy" // Nov 9 2001

    /**默认的最近日期格式。*/
    static let DEFAULT_RECENT_DATE_FORMAT = "MMM d H:m" // Nov 9 20:06

    /**全数字化日期格式。*/
    static let NUMERIC_DATE_FORMAT = "yyyy-M-d H:m" // 2001-11-09 20:06

    // Suffixes used in Japanese listings after the numeric values
    /**日语中的月份后缀。*/
    private static let JA_MONTH = "\u{6708}"
    /**日语中的日期后缀。*/
    private static let JA_DAY = "\u{65e5}"
    /**日语中的年份后缀。*/
    private static let JA_YEAR = "\u{5e74}"
    /**日语默认日期格式。*/
    private static let DEFAULT_DATE_FORMAT_JA = "M" + JA_MONTH + " d" + JA_DAY + " yyyy" + JA_YEAR // 6月 3日 2003年

    /**日语默认最近日期格式。*/
    private static let DEFAULT_RECENT_DATE_FORMAT_JA = "M" + JA_MONTH + " d" + JA_DAY + " HH:mm" // 8月 17日 20:10

    /**描述文件总数的列表行对应的正则表达式。*/
    private static let TOTAL_PATTERN = Regex("^total \\d+$")

    /**用于设置全数字化日期格式的 FTPClientConfig 配置。*/
    public static let NUMERIC_DATE_CONFIG: FTPClientConfig = FTPClientConfig(
        FTPClientConfig.SYST_UNIX,
        NUMERIC_DATE_FORMAT,
        None
    )

    /** 
     * 此解析器使用的正则表达式。
     *
     * 权限：r 文件可读 w 文件可写 x 文件可执行 - 未授予指定的权限 \n
     * L 强制锁定发生（组ID位打开且组执行位关闭）
     * s 设置用户ID或组ID位打开，相应的用户或组执行位也打开 S 未定义的位状态（设置用户ID位打开，用户执行位关闭） t 1000（八进制）位，或粘性位，打开（参见chmod(1)），并且执行打开 T 1000位打开，执行关闭（未定义的位状态） \n
     * e z/OS外部链接位\n
     * 最后一个字母可能附加：+ 文件具有扩展安全属性（例如ACL）\n
     * @notic MacOSX 上的本地列表也使用'@'；在这里不允许这样做，因为FTP服务器似乎不显示{@}文件具有扩展属性\n
     */
    private static let REGEX = "([bcdelfmpSs-])" + // file type
        "(((r|-)(w|-)([xsStTL-]))((r|-)(w|-)([xsStTL-]))((r|-)(w|-)([xsStTL-])))\\+?" + // permissions

            "\\s*" + // separator TODO why allow it to be omitted??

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
            "(" +
        "(?:\\d+[-/]\\d+[-/]\\d+)" + // yyyy-mm-dd
            "|(?:\\S{3}\\s+\\d{1,2})" + // MMM [d]d
            "|(?:\\d{1,2}\\s+\\S{3})" + // [d]d MMM
            "|(?:\\d{1,2}" + JA_MONTH +
        "\\s+\\d{1,2}" + JA_DAY + ")" + ")" + "\\s+" + // separator

            /*
             * year (for non-recent standard format) - yyyy or time (for numeric or recent standard format) [h]h:mm or Japanese year - yyyyXX
             */
            "((?:\\d+(?::\\d+)?)|(?:\\d{4}" + JA_YEAR + "))" + // (20)

            "\\s" + // separator

            "(.*)" // the rest (21)

    // if true, leading spaces are trimmed from file names
    // this was the case for the original implementation
    let trimLeadingSpaces: Bool // package protected for access from test code

    /** 
     * 构造一个默认的 UnixFTPEntryParser 实例。
     */
    public init() {
        this(None)
    }

    /**
     * 构造一个 UnixFTPEntryParser 实例，可以使用指定{@link FTPClientConfig FTPClientConfig}对象进行配置。
     *
     * @param config 用于配置此解析器的 FTPClientConfig 对象
     */
    public init(config: ?FTPClientConfig) {
        this(config, false)
    }

    /**
     * 构造一个 UnixFTPEntryParser 实例，可以使用指定{@link FTPClientConfig FTPClientConfig}对象进行配置。
     *
     * @param config 用于配置此解析器的 FTPClientConfig 对象
     * @param  trimLeadingSpaces 是否从文件名中删除前导空格S
     */
    public init(config: ?FTPClientConfig, trimLeadingSpaces: Bool) {
        super(REGEX)
        this.trimLeadingSpaces = trimLeadingSpaces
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
     * 解析Unix（标准）FTP服务器文件列表中的一行，并将其转换为 {@link FTPFile} 实例。如果文件列表行没有描述文件，则返回 None 。
     *
     * @param entry 文件列表中的一行文本
     * @return 与提供的条目对应的 FTPFile 实例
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
            if (trimLeadingSpaces) {
                name = Regex("^\\s+").matcher(name).replace("")
            }

            try {
                if (group(19).getOrThrow().contains(JA_MONTH)) { // special processing for Japanese format
                    let jaParser = FTPTimestampParserImpl()
                    jaParser.configure(
                        FTPClientConfig(FTPClientConfig.SYST_UNIX, DEFAULT_DATE_FORMAT_JA, DEFAULT_RECENT_DATE_FORMAT_JA
                    ))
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
                case b'd' => _type = FTPFile.DIRECTORY_TYPE
                case b'e' => // NET-39 => z/OS external link
                    _type = FTPFile.SYMBOLIC_LINK_TYPE
                case b'l' => _type = FTPFile.SYMBOLIC_LINK_TYPE
                case b'b' | b'c' =>
                    isDevice = true
                    _type = FTPFile.FILE_TYPE // TODO change this if DEVICE_TYPE implemented
                case b'f' | b'-' => _type = FTPFile.FILE_TYPE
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
                file.setPermission(access, FTPFile.EXECUTE_PERMISSION,
                    execPerm != "-" && !Rune(execPerm[0]).isAsciiUpperCase())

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
            } catch (e: Exception) {
                // intentionally do nothing
            }

            // oddball cases like symbolic links, file names
            // with spaces in them.
            if (_type == FTPFile.SYMBOLIC_LINK_TYPE) {
                if (let Some(end) <- name.indexOf(" -> ")) {
                    file.setName(name[0..end])
                    file.setLink(name[end + 4..name.size])
                } else {
                    // Give up if no link indicator is present
                    file.setName(name)
                }
            } else {
                file.setName(name)
            }
            return file
        }
        return None
    }

    /**
     * 用于预解析文件列表。
     *
     * 对描述文件总数的列表行进行删除。
     *
     * @param original 从服务器流创建的原始 FTPFileList
     * @return 经过此方法处理后的 FTPFileList
     */
    public override func preParse(original: LinkedList<String>): LinkedList<String> {
        // NET-389
        original.removeIf {entry => TOTAL_PATTERN.matcher(entry).fullMatch().isSome()}
        return original
    }
}
