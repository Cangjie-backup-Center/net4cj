package commonsNet.ftp

import std.time.TimeParseException
import std.convert.Parsable

/**
 * 一个用于 OS2 操作系统的 FTP 文件条目解析器的实现类。
 */
public class OS2FTPEntryParser <: ConfigurableFTPFileEntryParserImpl {
    /** 默认的日期格式。*/
    private static let DEFAULT_DATE_FORMAT: String = "MM-dd-yy HH:mm"; // 11-09-01 12:30

    /**此解析器使用的正则表达式。*/
    private static let REGEX: String = "\\s*([0-9]+)\\s*" + "(\\s+|[A-Z]+)\\s*" + "(DIR|\\s+)\\s*" +
        "(\\S+)\\s+(\\S+)\\s+" + "(\\S.*)";

    /** 
     * 构造一个默认的 OS2FTPEntryParser 实例。
     */
    public init() {
        this(None);
    }

    /**
     * 构造一个 OS2FTPEntryParser 实例，可以使用指定{@link FTPClientConfig FTPClientConfig}对象进行配置。
     *
     * @param config 用于配置此解析器的 FTPClientConfig 对象
     */
    public init(config: ?FTPClientConfig) {
        super(REGEX);
        configure(config);
    }

    /**
     * 获取在没有显式指定 FTPClientConfig 参数时使用的默认 FTP 客户端配置。
     *
     * @return 此解析器的默认配置。
     */
    protected override func getDefaultConfiguration(): FTPClientConfig {
        return FTPClientConfig(FTPClientConfig.SYST_OS2, DEFAULT_DATE_FORMAT, None);
    }

    /**
     * 解析 OS2 FTP 服务器文件列表中的一行，并将其转换为 {@link FTPFile} 实例。如果文件列表行不描述文件，则返回 None 。
     *
     * @param entry 文件列表中的一行文本
     * @return 与提供的条目对应的 FTPFile 实例
     */
    public func parseFTPEntry(entry: String): ?FTPFile {
        let f: FTPFile = FTPFile();
        if (matches(entry)) {
            let size: ?String = group(1);
            let attrib: ?String = group(2);
            let dirString: ?String = group(3);
            let name: ?String = group(6).getOrThrow();
            var datestr: String = (group(4) ?? "") + " " + (group(5) ?? "")

            try {
                f.setTimestamp(super.parseTimestamp(datestr));
            } catch (_: TimeParseException) {
                // intentionally do nothing
            }

            // is it a DIR or a file
            if (dirString.isSome()) {
                if ((dirString.getOrThrow().trimAscii() == "DIR") || (attrib.getOrThrow().trimAscii() == "DIR")) {
                    f.setType(FTPFile.DIRECTORY_TYPE);
                } else {
                    f.setType(FTPFile.FILE_TYPE);
                }
            }

            // set the name
            f.setName((name ?? "").trimAscii())

            // set the size
            try {
                f.setSize(Int64.parse(size.getOrThrow().trimAscii()))
            } catch (_: Exception) {
                f.setSize(0)
            }

            return f;
        }
        return None;
    }
}
