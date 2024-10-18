package commonsNet.ftp


import std.time.DateTime
import std.time.TimeZone
import std.time.TimeParseException

import std.regex.Regex


/**用于解析FTP服务器中的时间戳。*/
public interface FTPTimestampParser {

    /**
     * 解析提供的日期时间戳参数。此参数通常已通过正则表达式机制从较长的FTP列表中提取。
     *
     * @param timestampStr 要解析的FTP目录列表的时间戳部分
     *
     * @return 根据解析信息创建的 DateTime 对象
     */
    func parseTimestamp(timestampStr: String): DateTime
}

/**
 * {@link FTPTimestampParser} 接口的默认实现，同时实现了 {@link Configurable} 接口，允许从外部配置解析。
 */
public class FTPTimestampParserImpl <: FTPTimestampParser & Configurable {

    /**默认日期格式，不包括最近日期（格式中包括年份）。*/
    private var defaultDateFormatString: String = UnixFTPEntryParser.DEFAULT_DATE_FORMAT

    /**用于格式化最近日期的格式（没有年份）。可能为空。*/
    private var recentDateFormatString: ?String = UnixFTPEntryParser.DEFAULT_RECENT_DATE_FORMAT

    /**服务器所在的时区*/
    private var serverTimeZone: TimeZone = TimeZone.Local

    /**构造一个默认的 FTPTimestampParserImpl 对象实例。*/
    public init() {
    }

    /**
     * 根据配置信息配置 FTPTimestampParser 。
     *
     * @param config 服务器配置
     *
     * @throws NoneValueException 提供的配置中 defaultDateFormatStr 为 None
     */
    public override func configure(config: ?FTPClientConfig) {
        if (let Some(config) <- config) {
            setDefaultDateFormatStr(config.getDefaultDateFormatStr().getOrThrow())
            setRecentDateFormatStr(config.getRecentDateFormatStr())
            setServerTimeZone(config.getServerTimeZone() ?? TimeZone.Local)
        }
    }

    /**
     * 实现 FTPTimestampParser 接口中的 {@link FTPTimestampParser#parseTimestamp() parseTimestamp(timestampStr: String) }方法。
     *
     * 如果已定义 {@link recentDateFormatString} 成员，则尝试使用它解析提供的字符串。如果解析失败，或者未定义该成员，则尝试使用 {@link defaultDateFormat} 成员进行解析。如果仍然失败，抛出异常。\n
     * 此方法假设服务器时间与本地时间相同。
     *
     * @param timestampStr 要解析的时间戳
     *
     * @return 包含解析后的时间戳的 DateTime 对象
     *
     * @throws TimeParseException 当无法正常解析时，或存在同一 format 的多次取值
     * @throws IllegalArgumentException format格式不正确
     */
    public override func parseTimestamp(timestampStr: String): DateTime {
        return parseTimestamp(timestampStr, DateTime.now(timeZone: serverTimeZone))
    }

    /**
     * 解析时间戳
     *
     * 如果已定义 {@link recentDateFormatString} 成员，则尝试使用它解析提供的字符串。如果解析失败，或者未定义该成员，则尝试使用 {@link defaultDateFormat} 成员进行解析。如果仍然失败，抛出异常。\n
     * 此方法允许传入一个表示服务器当前时间的 DateTime 实例。
     *
     * @param timestampStr 要解析的时间戳
     * @param serverTime   服务器的当前时间
     * @return 包含解析后的时间戳的 DateTime 对象
     * @throws TimeParseException 当无法正常解析时，或存在同一 format 的多次取值
     * @throws IllegalArgumentException format格式不正确
     */
    public func parseTimestamp(timestamp: String, serverTime: DateTime): DateTime { // TODO java 代码中这一部分做了更多的操作，不确定是否能应对一些特殊情况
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

    /**
     * 获取默认日期格式。
     *
     * @return 表示默认日期格式的字符串
     */
    public func getDefaultDateFormatStr() {
        return defaultDateFormatString
    }

    /**
     * 获取最近日期格式。
     *
     * @return 表示最近日期格式的字符串
     */
    public func getRecentDateFormatStr() {
        return recentDateFormatString
    }

    /**
     * 获取服务器的时区。
     *
     * @return 服务器所在的时区
     */
    public func getServerTimeZone() {
        return serverTimeZone
    }

    /**
     * 设置默认日期格式。
     *
     * @param format 表示默认日期格式的字符串
     */
    public func setDefaultDateFormatStr(format: String) {
        defaultDateFormatString = format
    }

    /**
     * 设置最近日期格式。
     *
     * @param format 表示最近日期格式的字符串
     */
    public func setRecentDateFormatStr(format: ?String) {
        recentDateFormatString = format
    }

    /**
     * 设置最服务器时区。
     *
     * @param timeZone 用于配置的时区
     */
    public func setServerTimeZone(timeZone: TimeZone) {
        serverTimeZone = timeZone
    }
}
