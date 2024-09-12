package commonsNet.ftp

import std.convert.Parsable
import std.time.TimeParseException

/**
 * 一个用于 NT 操作系统的 FTP 文件条目解析器的实现类。
 */
public class NTFTPEntryParser <: ConfigurableFTPFileEntryParserImpl {
    /** 默认的日期格式。*/
    private static let DEFAULT_DATE_FORMAT = "MM-dd-yy hh:mma"; // 11-09-01 12:30PM

    /**
     * 默认的最近日期格式。
     */
    private static let DEFAULT_DATE_FORMAT2 = "MM-dd-yy HH:mm"; // 11-09-01 18:30

    /**此解析器使用的正则表达式。*/
    private static let REGEX = "(\\d\\S+)\\s+(\\S+)\\s+" + //MM-dd-yy whitespace hh:mma|kk:mm; swallow trailing spaces
        "(?:(<DIR>)|([0-9]+))\\s+" + // <DIR> or ddddd; swallow trailing spaces
        "(\\S.*)" // First non-space followed by rest of line (name)

    /**使用的时间戳解析器。*/
    private let timestampParser: FTPTimestampParser

    /** 
     *构造一个默认的 NTFTPEntryParser 实例。
     */
    public init() {
        this(None)
    }

    /**
     *构造一个 NTFTPEntryParser 实例，可以使用指定{@link FTPClientConfig FTPClientConfig}对象进行配置。
     *
     * @param config 用于配置此解析器的 FTPClientConfig 对象
     */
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
     * 获取在没有显式指定 FTPClientConfig 参数时使用的默认 FTP 客户端配置。
     *
     * @return 此解析器的默认配置。
     */
    public override func getDefaultConfiguration(): FTPClientConfig {
        return FTPClientConfig(FTPClientConfig.SYST_NT, DEFAULT_DATE_FORMAT, None)
    }

    /**
     * 解析 NT FTP 服务器文件列表中的一行，并将其转换为 {@link FTPFile} 实例。如果文件列表行不描述文件，则返回 None 。
     *
     * @param entry 文件列表中的一行文本
     * @return 与提供的条目对应的 FTPFile 实例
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
