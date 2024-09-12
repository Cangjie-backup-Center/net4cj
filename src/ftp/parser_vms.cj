package commonsNet.ftp

import std.convert.Parsable
import std.collection.LinkedList
import std.collection.HashMap
import std.io.StringReader
import std.core.StringBuilder
import std.regex.Regex

/** 
 * 一个用于 VMS 操作系统的 FTP 文件条目解析器的实现类。\n
 * 处理的输出行示例如下：\n
 * <pre>
 *  "1-JUN.LIS;1              9/9           2-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,RE)",
 *  "1-JUN.LIS;2              9/9           2-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,RE)",
 *  "DATA.DIR;1               1/9           2-JUN-1998 07:32:04  [GROUP,OWNER]    (RWED,RWED,RWED,RE)",
 * </pre>
 * @notic VMSFTPEntryParser 只能通过 DefaultFTPParserFactory 按类名实例化，自动检测方案不会自动选择它。
 */
public class VMSFTPEntryParser <: ConfigurableFTPFileEntryParserImpl {
    /**默认的日期格式。 */
    private static let DEFAULT_DATE_FORMAT = "d-MMM-yyyy HH:mm:ss" // 9-NOV-2001 12:30:24

    /**此解析器使用的正则表达式。*/
    private static let REGEX: String = "(.*?;[0-9]+)\\s*" + // 1 file and version
        "(\\d+)(?:/\\d+)?\\s*" + // 2 size/allocated
        "(\\S+)\\s+(\\S+)\\s+" + // 3+4 date and time
        "\\[(([0-9$A-Za-z_]+)|([0-9$A-Za-z_]+),([0-9$a-zA-Z_]+))\\]?\\s*" + // 5(6,7,8) owner
        "\\([a-zA-Z]*,([a-zA-Z]*),([a-zA-Z]*),([a-zA-Z]*)\\)" // 9,10,11 Permissions (O,G,W)

    // TODO - perhaps restrict permissions to [RWED]* ?
    /**记录是否支持版本控制的标记位。*/
    private let isVersioning: Bool

    /**构造一个默认的 VMSFTPEntryParser 实例。*/
    public init() {
        this(false)
    }

    /**
     * 构造一个默认的 VMSFTPEntryParser 实例，并且对是否支持版本控制进行设置。
     *
     * @param isVersioning 是否支持版本控制
     */
    public init(isVersioning: Bool) {
        this(None, isVersioning)
    }

    /**
     * 构造一个 VMSFTPEntryParser 实例，可以使用指定{@link FTPClientConfig FTPClientConfig}对象进行配置。
     *
     * @param config 用于配置此解析器的 FTPClientConfig 对象
     */
    public init(config: ?FTPClientConfig) {
        this(config, false)
    }

    /**
     * 构造一个 VMSFTPEntryParser 实例，可以使用指定{@link FTPClientConfig FTPClientConfig}对象进行配置，并设置是否支持版本控制。
     *
     * @param config 用于配置此解析器的 FTPClientConfig 对象
     * @param isVersioning 是否支持版本控制
     */
    public init(config: ?FTPClientConfig, isVersioning: Bool) {
        super(REGEX)
        this.isVersioning = isVersioning
        configure(config)
    }

    /**
     * 获取在没有显式指定 FTPClientConfig 参数时使用的默认 FTP 客户端配置。
     *
     * @return 此解析器的默认配置。
     */
    protected override func getDefaultConfiguration(): FTPClientConfig {
        return FTPClientConfig(FTPClientConfig.SYST_VMS, DEFAULT_DATE_FORMAT, None)
    }

    /*
     * DO NOT USE
     *
     * @param listStream the stream
     * @return the array of files
     * @throws IOException on error
     * @deprecated (2.2) No other FTPFileEntryParser implementations have this method.
     */

    /*
       @Deprecated
       public FTPFile[] parseFileList(final java.io.InputStream listStream) throws IOException {
        final org.apache.commons.net.ftp.FTPListParseEngine engine = new org.apache.commons.net.ftp.FTPListParseEngine(this);
        engine.readServerList(listStream, null);
        return engine.getFiles();
       }
     */

    /**
     * 解析 VMS FTP 服务器文件列表中的一行，并将其转换为 {@link FTPFile} 实例。如果文件列表行不描述文件，则返回 None 。
     *
     * @param entry 文件列表中的一行文本
     * @return 与提供的条目对应的 FTPFile 实例
     */
    public override func parseFTPEntry(entry: String): ?FTPFile {
        // one block in VMS equals 512 bytes
        let longBlock: Int64 = 512
        let monthHandler = {
            str: String => if (let Some(mData) <- Regex("[A-Z]{3}").matcher(str).find()) {
                let pos = mData.matchPosition()
                return str[0..pos.start + 1] + str[pos.start + 1..pos.end].toAsciiLower() + str[pos.end..]
            } else {
                return str
            }
        }
        if (matches(entry)) {
            let f = FTPFile()
            f.setRawListing(entry)
            var name = group(1).getOrThrow()
            let size = group(2).getOrThrow()
            let datestr = monthHandler(group(3).getOrThrow()) + " " + group(4).getOrThrow()
            let owner = group(5).getOrThrow()
            let permissions = [group(9) ?? "", group(10) ?? "", group(11) ?? ""]
            try {
                f.setTimestamp(parseTimestamp(datestr))
            } catch (e: Exception) {
                e.printStackTrace()
                // intentionally do nothing
            }

            let grp: String
            let user: String
            let t = owner.split(",")
            match (t.size) {
                case 1 =>
                    grp = ""
                    user = t[0]
                case 2 =>
                    grp = t[0]
                    user = t[1]
                case _ =>
                    grp = ""
                    user = ""
            }

            if (name.lastIndexOf(".DIR").isSome()) {
                f.setType(FTPFile.DIRECTORY_TYPE)
            } else {
                f.setType(FTPFile.FILE_TYPE)
            }
            // set FTPFile name
            // Check also for versions to be returned or not
            if (!isVersioning) {
                name = name[0..name.lastIndexOf(b';').getOrThrow()]
            }
            f.setName(name)
            // size is retreived in blocks and needs to be put in bytes
            // for us humans and added to the FTPFile array
            let sizeInBytes: Int64 = Int64.parse(size) * longBlock
            f.setSize(sizeInBytes)

            f.setGroup(grp)
            f.setUser(user)
            // set group and owner

            // Set file permission.
            // VMS has (SYSTEM,OWNER,GROUP,WORLD) users that can contain
            // R (read) W (write) E (execute) D (delete)

            // iterate for OWNER GROUP WORLD permissions
            for (access in 0..3) {
                let _permission: String = permissions[access]

                f.setPermission(access, FTPFile.READ_PERMISSION, _permission.indexOf(b'R').isSome())
                f.setPermission(access, FTPFile.WRITE_PERMISSION, _permission.indexOf(b'W').isSome())
                f.setPermission(access, FTPFile.EXECUTE_PERMISSION, _permission.indexOf(b'E').isSome())
            }

            return f
        }
        return None
    }

    // DEPRECATED METHODS - for API compatibility only - DO NOT USE

    /*
     * Reads the next entry using the supplied BufferedReader object up to whatever delimits one entry from the next. This parser cannot use the default
     * implementation of simply calling BufferedReader.readLine(), because one entry may span multiple lines.
     *
     * @param reader The BufferedReader object from which entries are to be read.
     *
     * @return A string representing the next ftp entry or null if none found.
     * @throws IOException thrown on any IO Error reading from the reader.
     */

    // public override func readNextEntry(reader: StringReader<InputStream>): ?String {
    //     var line: ?String = reader.readln()
    //     let entry = StringBuilder()
    //     while (line != None) {
    //         if (line.getOrThrow().startsWith("Directory") || line.getOrThrow().startsWith("Total")) {
    //             line = reader.readln()
    //             continue
    //         }

    //         entry.append(line)
    //         if (line.getOrThrow().trimAscii().endsWith(")")) {
    //             break
    //         }
    //         line = reader.readln()
    //     }
    //     return if (entry.size == 0) {
    //         None
    //     } else {
    //         entry.toString()
    //     }
    // }    
    /**
     * 用于预解析文件列表。\n
     * 如果需要进行版本控制，会首先找到条目中的最新版本，然后删除掉版本号小于最新版本的条目。
     *
     * @param original 从服务器流创建的原始 FTPFileList
     * @return 经过此方法处理后的 FTPFileList
     */
    public override func preParse(original: LinkedList<String>): LinkedList<String> {
        original.removeIf {
            it => it.startsWith("Directory") || it.startsWith("Total")
        }

        if (!isVersioning) {
            return original
        }

        let existingEntries = HashMap<String, Int64>()
        let preparsePattern = Regex("(.*?);([0-9]+)\\s*.*")
        for (_entry in original) {
            let entry = _entry.trimAscii()
            let _preparse_matcher_ = preparsePattern.matches(entry)
            if (_preparse_matcher_.isSome()) {
                let name = _preparse_matcher_.getOrThrow().matchStr(1)
                let version = _preparse_matcher_.getOrThrow().matchStr(2)

                let nv: Int64 = Int64.parse(version)
                let existing = existingEntries.get(name)
                if (existing.isSome() && nv < existing.getOrThrow()) {
                    continue
                }
                existingEntries.put(name, nv)
            }
        }

        original.removeIf {
            ori =>
            let entry = ori.trimAscii()
            let _preparse_matcher_ = preparsePattern.matches(entry)
            if (_preparse_matcher_.isSome()) {
                let name = _preparse_matcher_.getOrThrow().matchStr(1)
                let version = _preparse_matcher_.getOrThrow().matchStr(2)

                let nv: Int64 = Int64.parse(version)
                let existing = existingEntries.get(name)

                return existing.isSome() && nv < existing.getOrThrow()
            }
            return false
        }

        // we've now removed all entries less than with less than the largest
        // version number for each name that were listed after the largest.
        // we now must remove those with smaller than the largest version number
        // for each name that were found before the largest

        return original
    }
}
