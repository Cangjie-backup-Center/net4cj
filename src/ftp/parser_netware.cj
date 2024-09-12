package commonsNet.ftp

import std.time.TimeParseException
import std.convert.Parsable

/**
 * 一个用于Netware操作系统的 FTP 文件条目解析器的实现类。
 * 一些针对Novell特定操作的专有扩展不受支持。更多信息参见(http://www.novell.com/documentation/nw65/index.html?page=/documentation/nw65/ftp_enu/data/fbhbgcfa.html)
 */
public class NetwareFTPEntryParser <: ConfigurableFTPFileEntryParserImpl {
    /** 默认的日期格式。*/
    private static let DEFAULT_DATE_FORMAT: String = "MMM dd yyyy";

    /**
     * 默认的最近日期格式。
     */
    private static let DEFAULT_RECENT_DATE_FORMAT: String = "MMM dd HH:mm";

    /**此解析器使用的正则表达式。*/
    private static let REGEX: String = "(d|-){1}\\s+" + "\\[([-A-Z]+)\\]\\s+" + "(\\S+)\\s+" + "(\\d+)\\s+" +
        "(\\S+\\s+\\S+\\s+((\\d+:\\d+)|(\\d{4})))" + "\\s+(.*)";

    /**构造一个默认的 NetwareFTPEntryParser 实例。*/
    public init() {
        this(None);
    }

    /**
     * 构造一个 NetwareFTPEntryParser 实例，并使用给定 {@link FTPClientConfig }进行配置。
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
        return FTPClientConfig(FTPClientConfig.SYST_NETWARE, DEFAULT_DATE_FORMAT, DEFAULT_RECENT_DATE_FORMAT);
    }

    /**
     * 解析 Netware FTP 服务器文件列表中的一行，并将其转换为 {@link FTPFile} 实例。如果文件列表行不描述文件，则返回 None 。
     * <p>
     * Netware文件权限格式为：RWCEAFMS，解释如下：
     * <ul>
     * <li><b>S</b> - 超级用户；所有权利。
     * <li><b>R</b> - 读取；打开和读取或执行的权利。
     * <li><b>W</b> - 写入；打开并修改的权利。
     * <li><b>C</b> - 创建；分配一个已删除的文件以进行恢复的权利。
     * <li><b>E</b> - 擦除；删除的权利。
     * <li><b>M</b> - 修改；重命名文件并更改属性的权利。
     * <li><b>F</b> - 文件扫描；查看目录或文件列表的权利。
     * <li><b>A</b> - 访问控制；修改受托人分配和继承权限掩码的权利。
     * </ul>
     *
     * 有关详细信息，请参阅(http://www.novell.com/documentation/nfap10/index.html?page=/documentation/nfap10/nfaubook/data/abxraws.html)。
     *
     * @param entry 文件列表中的一行文本
     * @return 与提供的条目对应的 FTPFile 实例
     */
    public override func parseFTPEntry(entry: String): ?FTPFile {
        let f: FTPFile = FTPFile();
        if (matches(entry)) {
            let dirString: ?String = group(1);
            let attrib: ?String = group(2);
            let user: ?String = group(3);
            let size: ?String = group(4);
            let datestr: ?String = group(5);
            let name: ?String = group(9);

            try {
                if (datestr.isSome()) {
                    f.setTimestamp(super.parseTimestamp(datestr.getOrThrow()));
                }
            } catch (e: TimeParseException) {
                // intentionally do nothing
            }

            // is it a DIR or a file
            f.setType(FTPFile.FILE_TYPE);
            if (dirString.isSome()) {
                if (dirString.getOrThrow().trimAscii() == "d") {
                    f.setType(FTPFile.DIRECTORY_TYPE);
                }
            }

            f.setUser(user ?? "")
            // set the name
            f.setName((name ?? "").trimAscii())

            // set the size
            try {
                f.setSize(Int64.parse(size.getOrThrow().trimAscii()))
            } catch (_: Exception) {
                f.setSize(0)
            }

            // Now set the permissions (or at least a subset thereof - full permissions would probably require
            // subclassing FTPFile and adding extra metainformation there)
            if (attrib.isSome()) {
                if (attrib.getOrThrow().indexOf("R").isSome()) {
                    f.setPermission(FTPFile.USER_ACCESS, FTPFile.READ_PERMISSION, true);
                }
                if (attrib.getOrThrow().indexOf("W").isSome()) {
                    f.setPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION, true);
                }
            }

            return f;
        }
        return None;
    }
}
