package commonsNet.ftp

import std.collection.ArrayList
import std.collection.LinkedList
import std.io.InputStream
import std.io.StringReader
import std.regex.Regex
import std.regex.RegexOption
import std.regex.RegexException
import std.regex.Matcher
import std.regex.MatchData
import std.time.DateTime

/**FTP文件条目解析器。*/
public interface FTPFileEntryParser {
    /**
     * 解析FTP服务器文件列表的一行，并将其转换为 FTPFile 实例形式。
     *
     * 如果文件列表行描述的不是一个文件，则应返回 None ，否则将返回表示文本行描述对应的 FTPFile 实例。
     *
     * @param listEntry 来自文件列表的文本行
     *
     * @return 与提供的条目对应的 FTPFile 实例
     */
    func parseFTPEntry(listEntry: String): ?FTPFile

    /**
     * 为接口的实现者（如 VMSVersioningFTPEntryParser ，或其他实现）提供钩子。
     *
     * 可以执行一些操作，这些操作作用于从服务器流创建 {@link FTPFileList} 后，但在任何客户端看到 FTPFileList 之前。\n
     * 默认实现为空。
     *
     * @param original 从服务器流创建的原始 FTPFileList
     * @return 经过此方法处理后的 FTPFileList
     */
    func preParse(original: LinkedList<String>): LinkedList<String>

    /**
     * 从提供的对象中读取下一个条目内容，直到遇到条目的分隔符。
     *
     * 特定的 ftp 系统的文件条目解析器必须实现这个方法，在一般情况下，可以直接调用 StringReader<StreamingSocket>.readln() 来实现。
     *
     * @param reader 从中读取条目的 StringReader 对象
     *
     * @return 表示下一个 ftp 条目的字符串，如果找不到则返回 None
     */
    func readNextEntry(reader: StringReader<InputStream>): ?String
}

/**
 * FTPFileEntryParser 的实现类，包含 FTPFileEntryParser 接口的默认功能。
 */
public abstract class FTPFileEntryParserImpl <: FTPFileEntryParser {
    /**
     * 为接口的实现者（如 VMSVersioningFTPEntryParser ，或其他实现）提供钩子。
     *
     * 可以执行一些操作，这些操作作用于从服务器流创建 {@link FTPFileList} 后，但在任何客户端看到 FTPFileList 之前。\n
     * 默认实现为空。
     *
     * @param original 从服务器流创建的原始 FTPFileList
     * @return 经过此方法处理后的 FTPFileList
     */
    public open override func preParse(original: LinkedList<String>): LinkedList<String> {
        return original
    }

    /**
     * 从提供的对象中读取下一个条目内容，直到遇到条目的分隔符。
     *
     * @param reader 从中读取条目的 StringReader 对象
     *
     * @return 表示下一个 ftp 条目的字符串，如果找不到则返回 None
     *
     * @throws ContentFormatException 从流中读取时读到不合法字符
     */
    public open override func readNextEntry(reader: StringReader<InputStream>): ?String {
        return match (reader.readln()) {
            case Some(line) => line.trimEnd("\r")
            case None => None
        }
    }
}

/**
 * 这个类将多个 FileEntryParser 组合在一起，用于处理返回目录样式不明确的情况。
 *
 * 匹配上的解析器会被缓存。另外，如果服务器的目录样式改变，会重新缓存匹配上的解析器。
 */
public class CompositeFileEntryParser <: FTPFileEntryParserImpl {
    /**文件条目解析器数组，包含所用可以用于匹配的解析器类型。*/
    private let ftpFileEntryParsers: Array<FTPFileEntryParser>
    /**匹配到的解析器*/
    private var cachedFtpFileEntryParser: ?FTPFileEntryParser

    /**
     * 构造函数。接收一个 FTPFileEntryParser 类型的数组，作为匹配的解析器候选，同时将匹配到的解析器初始化为None。
     *
     * @param parsers 用于匹配的解析器数组
     */
    public init(parsers: Array<FTPFileEntryParser>) {
        cachedFtpFileEntryParser = None
        ftpFileEntryParsers = parsers
    }

    /**
     * 解析FTP服务器文件列表的一行，并将其转换为 FTPFile 实例形式。
     *
     * 首先如果已经有匹配上的解析器，直接使用这个解析器对条目进行解析，转换为 FTPFile 实例。否则，依次使用解析器数组中记录的解析器对条目进行解析，
     * 当能够正确解析时，除了将条目转换为 FTPFile 实例外，还会缓存匹配上的解析器在成员变量 cachedFtpFileEntryParser 中。
     *
     * @param listEntry 来自文件列表的文本行
     *
     * @return 与提供的条目对应的 FTPFile 实例
     */
    public override func parseFTPEntry(listEntry: String): ?FTPFile {
        if (let Some(p) <- cachedFtpFileEntryParser) {
            return p.parseFTPEntry(listEntry)
        }
        for (p in ftpFileEntryParsers) {
            if (let Some(matched) <- p.parseFTPEntry(listEntry)) {
                cachedFtpFileEntryParser = p
                return matched
            }
        }

        return None
    }
}

/**所有基于正则表达式的FTP文件条目解析器的基类。*/
public abstract class RegexFTPFileEntryParserImpl <: FTPFileEntryParserImpl {
    /**内部模式，用于匹配文件条目。*/
    private var pattern: Regex

    /**内部匹配结果，供解析器使用。*/
    private var result: ?MatchData = None

    /**内部 Matcher 对象，为 Regex 的匹配器，用于扫描输入序列并进行匹配。*/
    protected var _matcher_: ?Matcher = None

    /**
     * 构造一个 RegexFTPFileEntryParserImpl 对象，正则匹配模式为普通模式。
     *
     * @param regex 用于初始化此对象的正则表达式
     *
     * @throws RegexException 初始化失败
     * @throws IllegalArgumentException 用于初始化的正则表达式中包含空字符
     */
    public init(regex: String) {
        this(regex, RegexOption())
    }

    /**
     * 构造一个 RegexFTPFileEntryParserImpl 对象，并指定正则匹配的模式。
     *
     * @param regex 用于初始化此对象的正则表达式。
     *
     * @param option 指定正则匹配的模式，参见{@link regex.RegexOption}。
     *
     * @throws IllegalArgumentException 提供了无法解析的正则表达式
     */
    public init(regex: String, option: RegexOption) {
        try {
            pattern = Regex(regex, option)
        } catch (e: RegexException) {
            throw IllegalArgumentException("Unparseable regex supplied: " + regex)
        }
    }

    /**
     * 便捷方法，获取内部 MatchData 中的组数。
     *
     * @return 内部 MatchData 中的组数
     */
    public func getGroupCnt(): Int64 {
        return result?.groupNumber() ?? 0
    }

    /**
     * 获取按编号显示每个匹配组的字符串。
     *
     * @return 按编号显示每个匹配组的字符串
     */
    public func getGroupsAsString(): String {
        let b = StringBuilder()
        if (let Some(res) <- result) {
            for (i in 1..=(res.groupNumber())) {
                b.append("${i}) ${res.matchStr(i)}\n")
            }
        }
        return b.toString()
    }

    /**
     * 获取某个匹配组的内容
     *
     * @param group 要检索的匹配组号
     *
     * @return 第 group 组的内部匹配内容。如果没有对应内容，则返回 None 。
     *
     * @throws IndexOutOfBoundsException 输入的匹配组号值不符合规定
     */
    public func group(group: Int64): ?String {
        if (getGroupCnt() < group) {
            return None
        }
        return result?.matchStr(group)
    }

    /**
     * 判断传入字符串是否与正则表达式匹配。
     *
     * @param s 要匹配的字符串
     *
     * @return 如果 s 与该对象的正则表达式匹配，则为 true 。否则为 false 。
     */
    public func matches(s: String): Bool {
        this.result = None
        _matcher_ = pattern.matcher(s)
        this.result = _matcher_.getOrThrow().fullMatch()
        return this.result.isSome()
    }

    /**
     * 更改当前用于条目解析的正则表达式，并创建一个新的 {@link Regex} 实例。正则匹配模式为普通模式。
     *
     * @param regex 新的正则表达式
     *
     * @throws RegexException 初始化失败
     *
     * @throws IllegalArgumentException 用于初始化的正则表达式中包含空字符
     */
    public func setRegex(regex: String): Unit {
        setRegex(regex, RegexOption())
    }

    /**
     * 更改当前用于条目解析的正则表达式，并创建一个新的 {@link Regex} 实例。
     *
     * @param regex 新的正则表达式
     * @param option 指定正则匹配的模式，参见 {@link regex.RegexOption} 。
     *
     * @throws IllegalArgumentException 提供了无法解析的正则表达式
     */
    public func setRegex(regex: String, option: RegexOption): Unit {
        try {
            pattern = Regex(regex, option)
        } catch (e: RegexException) {
            throw IllegalArgumentException("Unparseable regex supplied: " + regex)
        }
    }
}

/**
 * 实现了所有具体解析器常用的时间戳解析算法的抽象类。
 *
 * 从这个类派生的类将通过提供的正则表达式解析文件列表，该正则表达式将日期部分作为单独的字符串提取出来，然后传递给底层的 FTPTimestampParser 委托来处理文件时间戳的解析。\n
 * 这个类还实现了Configurable接口，允许从外部配置解析器。
 */
public abstract class ConfigurableFTPFileEntryParserImpl <: RegexFTPFileEntryParserImpl & Configurable {
    /**用于处理文件时间戳的解析器*/
    private let timestampParser: FTPTimestampParser

    /**
     * 构造一个 ConfigurableFTPFileEntryParserImpl 对象，正则匹配模式为普通模式。
     *
     * @param regex 用于解析文件列表的正则表达式
     *
     * @throws RegexException 初始化失败
     * @throws IllegalArgumentException 用于初始化的正则表达式中包含空字符
     */
    public init(regex: String) {
        super(regex)
        timestampParser = FTPTimestampParserImpl()
    }

    /**
     * 构造一个 ConfigurableFTPFileEntryParserImpl 对象。
     *
     * @param regex 用于主要解析文件列表的正则表达式。
     * @param option 指定正则匹配的模式，参见 regex.RegexOption
     *
     * @throws IllegalArgumentException 提供了无法解析的正则表达式
     */
    public init(regex: String, option: RegexOption) {
        super(regex, option)
        timestampParser = FTPTimestampParserImpl()
    }

    /**
     * 实现Configurable接口中的方法，用于配置解析器。
     *
     * 如果传入的 FTPClientConfig 对象为 None ，则使用默认配置;否则，将传入的配置应用到 timestampParser 对象上。
     *
     * @param config 用于配置此解析器的 FTPClientConfig
     */
    public override func configure(config: ?FTPClientConfig) {
        if (this.timestampParser is Configurable) {
            let defaultCfg = getDefaultConfiguration()
            if (let Some(config) <- config) {
                if (config.getDefaultDateFormatStr().isNone()) {
                    config.setDefaultDateFormatStr(defaultCfg.getDefaultDateFormatStr())
                }
                if (config.getRecentDateFormatStr().isNone()) {
                    config.setRecentDateFormatStr(defaultCfg.getRecentDateFormatStr())
                }
                (this.timestampParser as Configurable).getOrThrow().configure(config)
            } else {
                (this.timestampParser as Configurable).getOrThrow().configure(defaultCfg)
            }
        }
    }

    /**
     * 每个具体子类必须定义此成员函数，用于创建在没有指定 FTPClientConfig 参数的情况下实例化子类时使用的默认配置。
     *
     * @return 子类的默认配置。
     */
    protected func getDefaultConfiguration(): FTPClientConfig

    /**
     * 具体解析器调用此方法将时间戳解析委托给 FTPTimestampParser。
     *
     * @param timestampStr 由正则表达式解析器从文件列表中提取的时间戳字符串，提交给 FTPTimestampParser 以提取时间戳。
     *
     * @return 包含时间戳解析结果的 DateTime 对象。
     */
    public func parseTimestamp(timestampStr: String): DateTime {
        return this.timestampParser.parseTimestamp(timestampStr)
    }
}
