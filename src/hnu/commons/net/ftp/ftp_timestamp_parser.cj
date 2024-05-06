package hnu.commons.net.ftp

/**
 * This interface specifies the concept of parsing an FTP server's timestamp.
 *
 * @since 1.4
 */
public interface FTPTimestampParser {

    /**
     * Parses the supplied datestamp parameter. This parameter typically would have been pulled from a longer FTP listing via the regular expression mechanism
     *
     * @param timestampStr - the timestamp portion of the FTP directory listing to be parsed
     * @return a <code>DateTime</code> object initialized to the date parsed by the parser
     * @throws ParseException if none of the parser mechanisms belonging to the implementor can parse the input.
     */
    func parseTimestamp(timestampStr: String): DateTime
}

public class FTPTimestampParserImpl <: FTPTimestampParser & Configurable {

    /** The date format for all dates, except possibly recent dates. Assumed to include the year. */
    private var defaultDateFormatString: String = UnixFTPEntryParser.DEFAULT_DATE_FORMAT

    /** The format used for recent dates (which don't have the year). May be null. */
    private var recentDateFormatString: ?String = UnixFTPEntryParser.DEFAULT_RECENT_DATE_FORMAT

    private var serverTimeZone: TimeZone = TimeZone.Local

    public init() {
    }

    public override func configure(config: ?FTPClientConfig) {
        if (let Some(config) <- config) {
            setDefaultDateFormatStr(config.getDefaultDateFormatStr().getOrThrow())
            setRecentDateFormatStr(config.getRecentDateFormatStr())
            setServerTimeZone(config.getServerTimeZone() ?? TimeZone.Local)
        }
    }

    public override func parseTimestamp(timestampStr: String): DateTime {
        return parseTimestamp(timestampStr, DateTime.now(timeZone: serverTimeZone))
    }

    public func parseTimestamp(timestamp: String, serverTime: DateTime): DateTime { // TODO java 代码中这一部分做了更多的操作，不确定目前这样写是否能应对一些特殊情况
        let timestampStr = Regex("\\s+").matcher(timestamp).replaceAll(" ")
        let now = serverTime.inTimeZone(serverTimeZone)
        if (let Some(recentFormatStr) <- recentDateFormatString) { // 尝试使用近期格式解析

            let format = "${recentFormatStr} zzzz yyyy"
            try {
                // 使用现在的年份
                let parsed = DateTime.parse(
                    "${timestampStr} ${serverTimeZone} ${now.year}",
                    format
                )
                if (now < parsed) { // 时间晚于现在，说明是去年
                    return parsed.addYears(-1)
                }
                return parsed
            } catch (e: TimeParseException) { // 如果是2月29，今年不是润年会解析失败，尝试用去年进行解析
                try {
                    return DateTime.parse(
                        "${timestampStr} ${serverTimeZone} ${now.year - 1}",
                        format
                    )
                } catch (_) {}
            } catch (_: IllegalArgumentException) {}
        }

        let str = "${timestampStr} ${serverTimeZone}"
        let format = "${defaultDateFormatString} zzzz"
        try {
            // 近期格式解析失败，使用默认格式
            return DateTime.parse(str, format)
        } catch (e: TimeParseException) {
            // yy 解析4位数的年会抛异常
            if (!format.contains("yyyy") && format.contains("yy")) {
                return DateTime.parse(str, format.replace("yy", "yyyy"))
            } else {
                throw e
            }
        }
    }

    public func getDefaultDateFormatStr() {
        return defaultDateFormatString
    }
    public func getRecentDateFormatStr() {
        return recentDateFormatString
    }
    public func getServerTimeZone() {
        return serverTimeZone
    }

    public func setDefaultDateFormatStr(format: String) {
        defaultDateFormatString = format
    }

    public func setRecentDateFormatStr(format: ?String) {
        recentDateFormatString = format
    }

    public func setServerTimeZone(timeZone: TimeZone) {
        serverTimeZone = timeZone
    }
}
