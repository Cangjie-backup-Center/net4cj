package commonsNet.ftp

import std.time.TimeParseException
import std.convert.Parsable

@When[os == "Windows"]
const PATH_SEPARATOR = "\\"
@When[os != "Windows"]
const PATH_SEPARATOR = "/"

/**
 * 一个用于 OS400 操作系统的 FTP 文件条目解析器的实现类。
 */
public class OS400FTPEntryParser <: ConfigurableFTPFileEntryParserImpl {
    /** 默认的日期格式。*/
    private static let DEFAULT_DATE_FORMAT: String = "yy/MM/dd HH:mm:ss"; // 01/11/09 12:30:24

    // user      // size, empty for members  // date stuff, empty for members  // *STMF/*DIR/*FILE/*MEM  // file name, missing, when CWD is a *FILE
    /**此解析器使用的正则表达式。*/
    private static let REGEX: String = "(\\S+)\\s+" + "(?:(\\d+)\\s+)?" + "(?:(\\S+)\\s+(\\S+)\\s+)?" +
        "(\\*STMF|\\*DIR|\\*FILE|\\*MEM)\\s+" + "((\\S+\\s*)+)?";

    /** 
     * 构造一个默认的 OS400FTPEntryParser 实例。
     */
    public init() {
        this(None);
    }

    /**
     * 构造一个 OS400FTPEntryParser 实例，可以使用指定{@link FTPClientConfig FTPClientConfig}对象进行配置。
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
        return FTPClientConfig(FTPClientConfig.SYST_OS400, DEFAULT_DATE_FORMAT, None);
    }

    /**
     * 检查字符串是否为空或None。
     * @param 需要检查的字符串
     * @return 当传入的字符串为空或None时，返回true；否则返回false。
     */
    private func isNullOrEmpty(string: ?String): Bool {
        if (string.isNone()) {
            return true;
        } else if (string.getOrThrow().isEmpty()) {
            return true;
        } else {
            return false;
        }
    }

    /**
     * 解析 OS400 FTP 服务器文件列表中的一行，并将其转换为 {@link FTPFile} 实例。如果文件列表行不描述文件，则返回 None 。
     *
     * @param entry 文件列表中的一行文本
     * @return 与提供的条目对应的 FTPFile 实例
     */
    public func parseFTPEntry(entry: String): ?FTPFile {
        let file: FTPFile = FTPFile();
        file.setRawListing(entry);
        var _type: Int64 = FTPFile.UNKNOWN_TYPE;

        if (matches(entry)) {
            let usr: ?String = group(1);
            let filesize: ?String = group(2);
            var datestr: String = "";
            if (!isNullOrEmpty(group(3)) || !isNullOrEmpty(group(4))) {
                datestr = (group(3) ?? "") + " " + (group(4) ?? "")
            }
            let typeStr: ?String = group(5);
            var name: ?String = group(6);

            var mustScanForPathSeparator: Bool = true;
            try {
                file.setTimestamp(super.parseTimestamp(datestr));
            } catch (e: TimeParseException) {
                // intentionally do nothing
            }

            if (typeStr.isSome()) {
                if (typeStr.getOrThrow().toAsciiUpper() == "*STMF") {
                    _type = FTPFile.FILE_TYPE
                    if (isNullOrEmpty(filesize) || isNullOrEmpty(name)) {
                        return None;
                    }
                } else if (typeStr.getOrThrow().toAsciiUpper() == "*DIR") {
                    _type = FTPFile.DIRECTORY_TYPE
                    if (isNullOrEmpty(filesize) || isNullOrEmpty(name)) {
                        return None;
                    }
                } else if (typeStr.getOrThrow().toAsciiUpper() == "*FILE") {
                    // File, defines the structure of the data (columns of a row)
                    // but the data is stored in one or more members. Typically, a
                    // source file contains multiple members whereas it is
                    // recommended (but not enforced) to use one member per data
                    // file.
                    // Save files are a special type of files which are used
                    // to save objects, e.g. for backups.
                    if (name.isNone() || !name.getOrThrow().toAsciiUpper().endsWith(".SAVF")) {
                        return None;
                    }
                    mustScanForPathSeparator = false
                    _type = FTPFile.FILE_TYPE
                } else if (typeStr.getOrThrow().toAsciiUpper() == "*MEM") {
                    mustScanForPathSeparator = false
                    _type = FTPFile.FILE_TYPE

                    if (isNullOrEmpty(name)) {
                        return None;
                    }
                    if (!(isNullOrEmpty(filesize) && isNullOrEmpty(datestr))) {
                        return None;
                    }

                    // Quick and dirty bug fix to make SelectorUtils work.
                    // Class SelectorUtils uses 'File.separator' to splitt
                    // a given path into pieces. But actually it had to
                    // use the separator of the FTP server, which is a forward
                    // slash in case of an AS/400.
                    name = name.getOrThrow().replace("/", PATH_SEPARATOR)
                }
            }

            file.setType(_type)
            file.setUser(usr ?? "")

            try {
                file.setSize(Int64.parse(filesize.getOrThrow()))
            } catch (e: Exception) {
                // intentionally do nothing
            }

            var nameVal = name ?? ""
            if (nameVal.endsWith("/")) {
                nameVal = nameVal[0..nameVal.size - 1]
            }
            if (mustScanForPathSeparator) {
                if (let Some(pos) <- nameVal.lastIndexOf("/")) {
                    nameVal = nameVal[pos + 1..]
                }
            }
            file.setName(nameVal)
            return file;
        }
        return None;
    }
}
