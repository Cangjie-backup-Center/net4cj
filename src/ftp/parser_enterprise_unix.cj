package commonsNet.ftp

import std.convert.Parsable
import std.time.DateTime

/**
 * 解析 Sterling Commerce 的 Connect Enterprise Unix FTP 服务器的输出行。
 *
 * 处理的输出行示例如下：\n
 * "-C--E-----FTP B QUA1I1      18128       41 Aug 12 13:56 QUADTEST"\n
 * @notic EnterpriseUnixFTPEntryParser 只能通过 DefaultFTPParserFactory 按类名实例化，自动检测方案不会自动选择它。
 */
public class EnterpriseUnixFTPEntryParser <: RegexFTPFileEntryParserImpl {

    /**月份缩写集合，用于确定解析器匹配的是哪个月份。*/
    private static let MONTHS = "(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)"

    /**EnterpriseUnixFTPEntryParser 使用的正则表达式。*/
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

    /**构造一个默认的 EnterpriseUnixFTPEntryParser 实例。*/
    public init() {
        super(REGEX)
    }

    /**
     * 解析 unix FTP 服务器文件列表中的一行，并将其转换为 FTPFile 实例。
     *
     * 如果文件列表行不描述文件，则返回 None 。
     * @param entry 文件列表中的一行文本
     * @return 对应于提供的条目的 FTPFile 实例
     */
    public override func parseFTPEntry(entry: String): ?FTPFile {
        let file = FTPFile()
        file.setRawListing(entry)

        if (matches(entry)) {
            let usr = group(14).getOrThrow()
            let grp = group(15).getOrThrow()
            let filesize = group(16).getOrThrow()
            let mo = group(17).getOrThrow()
            let da = group(18).getOrThrow()
            let yr = group(20).getOrThrow()
            let hr = group(21).getOrThrow()
            let min = group(22).getOrThrow()
            let name = group(23).getOrThrow()

            file.setType(FTPFile.FILE_TYPE)
            file.setUser(usr)
            file.setGroup(grp)
            try {
                file.setSize(Int64.parse(filesize))
            } catch (_: IllegalArgumentException) {
                // intentionally do nothing
            }

            let pos = MONTHS.indexOf(mo).getOrThrow()
            let month = pos / 4
            try {
                var time: DateTime
                if (!yr.isEmpty()) {
                    // it's a year; there are no hours and minutes
                    time = DateTime.of(
                        year: Int64.parse(yr),
                        month: month,
                        dayOfMonth: Int64.parse(da)
                    )
                } else {
                    let now = DateTime.now()
                    // it must be hour/minute, or we wouldn't have matched
                    time = DateTime.of(
                        year: now.year,
                        month: month,
                        dayOfMonth: Int64.parse(da),
                        hour: Int64.parse(hr),
                        minute: Int64.parse(min)
                    )
                    // if the time we're reading is greater than now, it must be last year
                    if (now < time) {
                        time = time.addYears(-1)
                    }
                }
                file.setTimestamp(time)
            } catch (_: IllegalArgumentException) {
                // do nothing, date will be uninitialized
            }
            file.setName(name)

            return file
        }
        return None
    }
}
