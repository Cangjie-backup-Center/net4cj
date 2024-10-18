package commonsNet.ftp

import std.regex.Regex
import std.time.TimeParseException
import std.collection.LinkedList


/** 一个用于IBM zOS/MVS操作系统的 FTP 文件条目解析器的实现类。*/
public class MVSFTPEntryParser <: ConfigurableFTPFileEntryParserImpl {

    /**列表类型常量：未知的文件列表*/
    static let UNKNOWN_LIST_TYPE = -1

    /**列表类型常量：文件列表*/
    static let FILE_LIST_TYPE = 0

    /**列表类型常量：成员列表*/
    static let MEMBER_LIST_TYPE = 1

    /**列表类型常量：Unix 列表*/
    static let UNIX_LIST_TYPE = 2

    /**列表类型常量：JES 一级列表*/
    static let JES_LEVEL_1_LIST_TYPE = 3

    /**列表类型常量：JES 二级列表*/
    static let JES_LEVEL_2_LIST_TYPE = 4

    //Dates are ignored for file lists, but are used for member lists where possible
    /**默认日期格式。*/
    static let DEFAULT_DATE_FORMAT = "yyyy/MM/dd HH:mm" // 2001/09/18

    /**
     * 文件列表条目正则表达式。
     * 
     * 可以参阅：(https://www.ibm.com/support/knowledgecenter/zosbasics/com.ibm.zos.zconcepts/zconcepts_159.htm)\n
     * 匹配条目示例如下：\n
     * <pre>
     *  Volume Unit    Referred Ext Used Recfm Lrecl BlkSz Dsorg Dsname
     *  B10142 3390   2006/03/20  2   31  F       80    80  PS   MDI.OKL.WORK
     * </pre>
     */
    static let FILE_LIST_REGEX = "\\S+\\s+" + // volume
        // ignored
        "\\S+\\s+" + // unit - ignored
        "\\S+\\s+" + // access date - ignored
        "\\S+\\s+" + // extents -ignored
        // If the values are too large, the fields may be merged (NET-639)
        "(?:\\S+\\s+)?" + // used - ignored
        "\\S+\\s+" + // recfm - ignored
        "\\S+\\s+" + // logical record length -ignored
            "\\S+\\s+" + // block size - ignored
            "(PS|PO|PO-E)\\s+" + // Dataset organisation. Many exist
            // but only support: PS, PO, PO-E
            "(\\S+)\\s*" // Dataset Name (file name)

    /**
     * 成员列表条目正则表达式。
     *
     * 匹配条目示例如下：\n
     * <pre>
     *   Name      VV.MM   Created       Changed      Size  Init   Mod   Id
     *   TBSHELF   01.03 2002/09/12 2002/10/11 09:37    11    11     0 KIL001
     * </pre>
     */
    static let MEMBER_LIST_REGEX = "(\\S+)\\s+" + // name
        "\\S+\\s+" + // version, modification (ignored)
        "\\S+\\s+" + // create date (ignored)
        "(\\S+)\\s+" + // modification date
        "(\\S+)\\s+" + // modification time
        "\\S+\\s+" + // size in lines (ignored)
        "\\S+\\s+" + // size in lines at creation(ignored)
            "\\S+\\s+" + // lines modified (ignored)
            "\\S+\\s*" // id of user who modified (ignored)

    /**
     * JES一级列表条目正则表达式，没有标题行。
     *
     * 匹配条目示例如下：\n
     * <pre>
     *   IBMUSER1  JOB01906  OUTPUT    3 Spool Files
     *   012345678901234567890123456789012345678901234
     *             1         2         3         4
     * </pre>
     */
    static let JES_LEVEL_1_LIST_REGEX = "(\\S+)\\s+" + // job name ignored
        "(\\S+)\\s+" + // job number
        "(\\S+)\\s+" + // job status (OUTPUT,INPUT,ACTIVE)
        "(\\S+)\\s+" + // number of spool files
        "(\\S+)\\s+" + // Text "Spool" ignored
        "(\\S+)\\s*" // Text "Files" ignored

    /**
     * JES二级列表条目正则表达式。
     *
     * 匹配条目示例如下：\n
     * <pre>
     * JOBNAME  JOBID    OWNER    STATUS CLASS
     * IBMUSER1 JOB01906 IBMUSER  OUTPUT A        RC=0000 3 spool files
     * IBMUSER  TSU01830 IBMUSER  OUTPUT TSU      ABEND=522 3 spool files
     * </pre>
     * \n
     * 实际FTP会话示例如下:\n
     *
     * <pre>
     * ftp> quote site filetype=jes
     * 200 SITE command was accepted
     * ftp> ls
     * 200 Port request OK.
     * 125 List started OK for JESJOBNAME=IBMUSER*, JESSTATUS=ALL and JESOWNER=IBMUSER
     * JOBNAME  JOBID    OWNER    STATUS CLASS
     * IBMUSER1 JOB01906 IBMUSER  OUTPUT A        RC=0000 3 spool files
     * IBMUSER  TSU01830 IBMUSER  OUTPUT TSU      ABEND=522 3 spool files
     * 250 List completed successfully.
     * ftp> ls job01906
     * 200 Port request OK.
     * 125 List started OK for JESJOBNAME=IBMUSER*, JESSTATUS=ALL and JESOWNER=IBMUSER
     * JOBNAME  JOBID    OWNER    STATUS CLASS
     * IBMUSER1 JOB01906 IBMUSER  OUTPUT A        RC=0000
     * --------
     * ID  STEPNAME PROCSTEP C DDNAME   BYTE-COUNT
     * 001 JES2              A JESMSGLG       858
     * 002 JES2              A JESJCL         128
     * 003 JES2              A JESYSMSG       443
     * 3 spool files
     * 250 List completed successfully.
     * </pre>
     */
    static let JES_LEVEL_2_LIST_REGEX = "(\\S+)\\s+" + // job name ignored
        "(\\S+)\\s+" + // job number
        "(\\S+)\\s+" + // owner ignored
        "(\\S+)\\s+" + // job status (OUTPUT,INPUT,ACTIVE) ignored
        "(\\S+)\\s+" + // job class ignored
        "(\\S+).*" // rest ignored

    /**列表类型。*/
    private var isType = UNKNOWN_LIST_TYPE

    /** Unix 风格的FTP条目解析器。*/
    private var unixFTPEntryParser: ?UnixFTPEntryParser = None

    /**
     * 构造一个默认的 MVSFTPEntryParser 对象。
     */
    public init() {
        super("") // note the regex is set in preParse.
        super.configure(None) // configure parser with default configurations
    }

    /**
     * 获取在没有显式指定 FTPClientConfig 参数时使用的默认 FTP 客户端配置。
     *
     * @return 此解析器的默认配置。
     */
    protected override func getDefaultConfiguration(): FTPClientConfig {
        return FTPClientConfig(FTPClientConfig.SYST_MVS, DEFAULT_DATE_FORMAT, None)
    }

    /**
     * 解析与ZOS/MVS文件相关的数据集条目，并将其转换为 {@link FTPFile} 实例。如果相应内容不描述文件或格式错误，则返回 None 。
     *
     * ZOS/MVS文件列表格式如下:\n
     * <pre>
     * Format of ZOS/MVS file list: 1 2 3 4 5 6 7 8 9 10
     * Volume Unit Referred Ext Used Recfm Lrecl BlkSz Dsorg Dsname
     * B10142 3390 2006/03/20 2 31 F 80 80 PS MDI.OKL.WORK
     * ARCIVE Not Direct Access Device KJ.IOP998.ERROR.PL.UNITTEST
     * B1N231 3390 2006/03/20 1 15 VB 256 27998 PO PLU
     * B1N231 3390 2006/03/20 1 15 VB 256 27998 PO-E PLB
     * Migrated                                                HLQ.DATASET.NAME
     * </pre>
     * 正则表达式中分组如下：\n
     * [1] Volume [2] Unit [3] Referred [4] Ext: number of extents [5] Used [6] Recfm: Record format [7]Lrecl: Logical record length \n
     * [8] BlkSz: Block size [9] Dsorg: Dataset organisation. Many exists but only support: PS, PO, PO-E [10] Dsname: Dataset name
     * @param entry 与ZOS/MVS文件相关的数据集条目
     * @return 与条目内容对应的 FTPFile 实例
     * @throws NoneValueException 传入条目解析后存在缺失
     */
    private func parseFileList(entry: String): ?FTPFile {
        if (matches(entry)) {
            let file = FTPFile()
            file.setRawListing(entry)
            let name = group(2).getOrThrow()
            let dsorg = group(1).getOrThrow()
            file.setName(name)

            // DSORG
            if ("PS" == dsorg) {
                file.setType(FTPFile.FILE_TYPE)
            } else if ("PO" == dsorg || "PO-E" == dsorg) {
                // regex already ruled out anything other than PO or PO-E
                file.setType(FTPFile.DIRECTORY_TYPE)
            } else {
                return None
            }

            return file
        }

        let migrated = entry.startsWith("Migrated")
        if (migrated || entry.startsWith("ARCIVE")) {
            // Type of file is unknown for migrated datasets
            let file = FTPFile()
            file.setRawListing(entry)
            file.setType(FTPFile.UNKNOWN_TYPE)
            file.setName(Regex("\\s+").matcher(entry).split()[if (migrated) {
                    1
                } else {
                    5
                }])
            return file
        }

        return None
    }

    /**
     * 解析z/OS - MVS FTP服务器文件列表中的一行，并将其转换为 {@link FTPFile} 实例。如果文件列表行不描述一个文件，则返回 None 。
     *
     * @param entry 文件列表中的一行文本
     * @return 与提供的条目对应的FTPFile实例
     */
    public override func parseFTPEntry(entry: String): ?FTPFile {
        if (isType == FILE_LIST_TYPE) {
            return parseFileList(entry)
        } else if (isType == MEMBER_LIST_TYPE) {
            return parseMemberList(entry)
        } else if (isType == UNIX_LIST_TYPE) {
            return unixFTPEntryParser.getOrThrow().parseFTPEntry(entry)
        } else if (isType == JES_LEVEL_1_LIST_TYPE) {
            return parseJeslevel1List(entry)
        } else if (isType == JES_LEVEL_2_LIST_TYPE) {
            return parseJeslevel2List(entry)
        }

        return None
    }

    /**
     * 解析 JES 一级列表条目。
     *
     * @see JES_LEVEL_1_LIST_REGEX
     * @param entry 与 ZOS/MVS 文件相关的数据集条目
     * @return 与条目内容对应的 FTPFile 实例
     * @throws NoneValueException 传入条目解析后存在缺失
     */
    private func parseJeslevel1List(entry: String): ?FTPFile {
        return parseJeslevelList(entry, 3)
    }

    /**
     * 解析 JES 二级列表条目。
     *
     * @see JES_LEVEL_2_LIST_REGEX
     * @param entry 与 ZOS/MVS 文件相关的数据集条目
     * @return 与条目内容对应的 FTPFile 实例
     * @throws NoneValueException 传入条目解析后存在缺失
     */
    private func parseJeslevel2List(entry: String): ?FTPFile {
        return parseJeslevelList(entry, 4)
    }

    /**
     * 解析 JES 列表条目。
     *
     * @param entry 与 ZOS/MVS 文件相关的数据集条目
     * @param match 用于判断 JES 列表的正则表达式匹配组索引
     * @return 与条目内容对应的 FTPFile 实例
     * @throws NoneValueException 传入条目解析后存在缺失
     */
    private func parseJeslevelList(entry: String, matchNum: Int64): ?FTPFile {
        if (matches(entry)) {
            let file = FTPFile()
            if (group(matchNum).getOrThrow().toAsciiUpper() == ("OUTPUT")) {
                file.setRawListing(entry);
                let name = group(2); /* Job Number, used by GET */
                file.setName(name.getOrThrow())
                file.setType(FTPFile.FILE_TYPE)
                return file
            }
        }
        return None
    }

    /**
     * 解析成员列表条目。
     *
     * @param entry 与 ZOS/MVS 文件相关的数据集条目
     * @return 与条目内容对应的 FTPFile 实例
     * @throws NoneValueException 传入条目解析后存在缺失
     */
    private func parseMemberList(entry: String): ?FTPFile {
        let file = FTPFile()
        if (matches(entry)) {
            file.setRawListing(entry)
            let name = group(1).getOrThrow()
            let datestr = group(2).getOrThrow() + " " + group(3).getOrThrow()
            file.setName(name)
            file.setType(FTPFile.FILE_TYPE)
            try {
                file.setTimestamp(super.parseTimestamp(datestr))
            } catch (_: TimeParseException) {
                // just ignore parsing errors.
                // TODO check this is ok
                // Drop thru to try simple parser
            }
            return file;
        }

        /*
         * Assigns the name to the first word of the entry. Only to be used from a safe context, for example from a memberlist, where the regex for some reason
         * fails. Then just assign the name field of FTPFile.
         */
        if (!entry.trimAscii().isEmpty()) {
            file.setRawListing(entry)
            let name = entry.split(" ")[0]
            file.setName(name)
            file.setType(FTPFile.FILE_TYPE)
            return file
        }
        return None
    }

    /**
     * 用于预解析文件列表。
     *
     * 它根据输入的文件列表类型来设置相应的正则表达式和解析器。另外，如果列表类型不是 {@link JES_LEVEL_1_LIST_TYPE} ，它会从原始列表中删除头部信息。
     *
     * @param orig 从服务器流创建的原始 FTP 文件列表 FTPFileList
     * @return 经过此方法处理后的原始 FTP 文件列表 FTPFileList
     */
    public override func preParse(orig: LinkedList<String>): LinkedList<String> {
        // simply remove the header line. Composite logic will take care of the
        // two different types of
        // list in short order.
        if (!orig.isEmpty()) {
            let header = orig.first.getOrThrow()
            if (header.contains("Volume") && header.contains("Dsname")) {
                setType(FILE_LIST_TYPE)
                super.setRegex(FILE_LIST_REGEX)
            } else if (header.contains("Name") && header.contains("Id")) {
                setType(MEMBER_LIST_TYPE)
                super.setRegex(MEMBER_LIST_REGEX)
            } else if (header.indexOf("total") == 0) {
                setType(UNIX_LIST_TYPE)
                unixFTPEntryParser = UnixFTPEntryParser()
            } else if ((header.indexOf("Spool Files") ?? -1) >= 30) {
                setType(JES_LEVEL_1_LIST_TYPE)
                super.setRegex(JES_LEVEL_1_LIST_REGEX)
            } else if (header.indexOf("JOBNAME") == 0 && (header.indexOf("JOBID") ?? -1) > 8) { // header contains JOBNAME JOBID OWNER // STATUS CLASS
                setType(JES_LEVEL_2_LIST_TYPE)
                super.setRegex(JES_LEVEL_2_LIST_REGEX)
            } else {
                setType(UNKNOWN_LIST_TYPE)
            }

            if (isType != JES_LEVEL_1_LIST_TYPE) { // remove header is necessary
                orig.remove(orig.firstNode().getOrThrow())
            }
        }

        return orig
    }

    /**
     * 设置正在处理的列表类型。
     *
     * @param t 列表类型对应的常量
     */
    func setType(t: Int64): Unit {
        isType = t
    }

    /**
     * 获取正在处理的列表类型。
     * @return 列表类型对应的常量
     */
    func getType() {
        return isType
    }
}
