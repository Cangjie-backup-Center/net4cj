/**@file 配置FTP客户端的 FTPClientConfig 类*/
package commonsNet.ftp


import std.time.TimeZone

/**
 * @brief FTPClientConfig 类用于配置 {@link FTPClient} 对象、 {@link FTPClient} 中使用到的对象、所有实现接口 {@link Configurable} 的类。
 *
 * 主要用于配置 FTP 客户端设置，指定文件时间戳的格式和语言，确保 FTP 客户端能够正确的与 FTP 服务器进行交互。
 */
public class FTPClientConfig {

    /** 基于 Unix 操作系统的 FTP 服务器标识符*/
    public static let SYST_UNIX = "UNIX";

    /**
     * 备用的 Unix 操作系统的 FTP 服务器标识符。\n
     * 与 {@link SYST_UNIX} 相同，但是这种解析器会删除文件名中的前导空格。
     */
    public static let SYST_UNIX_TRIM_LEADING = "UNIX_LTRIM";

    /**基于 Vms 操作系统的 FTP 服务器标识符*/
    public static let SYST_VMS = "VMS";

    /**基于 WindowsNT 操作系统的 FTP 服务器标识符*/
    public static let SYST_NT = "WINDOWS";

    /**基于 OS/2 操作系统的 FTP 服务器标识符*/
    public static let SYST_OS2 = "OS/2";

    /** 基于 OS/400 操作系统的 FTP 服务器标识符*/
    public static let SYST_OS400 = "OS/400";

    /** 基于 AS/400 操作系统的 FTP 服务器标识符*/
    public static let SYST_AS400 = "AS/400";

    /** 基于 MVS 操作系统的 FTP 服务器标识符*/
    public static let SYST_MVS = "MVS";

    /**
     * 一些服务器在响应 SYST 命令时返回一个 "UNKNOWN Type: L8" 的消息。这可能发生在所涉及的 FTP 服务器编译时没有包含系统信息的情况下。
     * 此时会将这些服务器设置为 Unix 类型。\n
     * 本标识符用于表示这类的 FTP 服务器。
     */
    public static let SYST_L8 = "TYPE: L8";

    /**基于 Netware 操作系统的 FTP 服务器标识符*/
    public static let SYST_NETWARE = "NETWARE";

    // Full string is "MACOS Peter's Server"
    /**基于 Mac 中 OS-X 之前操作系统的 FTP 服务器标识符 */
    public static let SYST_MACOS_PETER = "MACOS PETER"; // NET-436

    /**所连接服务器的系统类型*/
    private let serverSystemKey: String

    /**用于解析器解析文件时间戳的默认日期格式*/
    private var defaultDateFormatStr: ?String = None

    /** 
     * 用于解析器解析文件时间戳的辅助日期格式。\n
     * 通常用于解析不到一年的时间戳，使用在基于 Unix 的系统上。\n
     * 如果为None，将不会使用此格式进行解析。
     */
    private var recentDateFormatStr: ?String = None

    /** 
     * 如果为true，能处理因时间不同步条件而产生的问题。
     * @see #setLenientFutureDates()
     */
    private var lenientFutureDates = true; // NET-407

    /**
     * 表示所使用的 ISO-639 语言代码的字符串，用于配置文件时间戳解析器所使用的月份名称集合。\n
     * 如果提供的代码不被支持，解析器会使用 en_US 月份名称集合。
     */
    private var serverLanguageCode: String = ""

    /** 
     * 用户自定义一组与 {@link #serverLanguageCode} 所指定不同月份名称。\n
     * 此属性为一个包含12个字符串的字符串，每个小字符串由三个字符（只支持8位ASCII字符）组成，之间用管道符 '|' 分隔。\n
     * 例如，可以假设 FTP 服务器使用的月份名称集合为 "jan|feb|mar|apr|maí|jún|júl|ágú|sep|okt|nóv|des" 。
     */
    private var shortMonthNames: String = ""

    /**FTP 服务器文件列表中使用的时区*/
    private var serverTimeZone: ?TimeZone = None

    /**
     * 如果为true，会在解析失败时创建FTPFile条目，其中FTPFile将只包含未解析的条目。否则，不会创建。
     * @see #setUnparseableEntries()
     */
    private var saveUnparseableEntries: Bool = false

    /**
     * 无参构造函数，构造一个 FTPClientConfig 实例，系统类型默认设置为 Unix 。\n
     * 主要使用在测试中。
     */
    public init() {
        this(SYST_UNIX)
    }

    /**
     * 主构造函数，构造一个 FTPClientConfig 实例。
     *
     * @param systemKey 所连接服务器的系统类型
     */
    public init(systemKey: String) {
        this.serverSystemKey = systemKey
    }

    /**
     * 复制构造函数。
     *
     * @param config 源配置
     */
    public init(config: FTPClientConfig) {
        this.serverSystemKey = config.serverSystemKey
        this.defaultDateFormatStr = config.defaultDateFormatStr
        this.lenientFutureDates = config.lenientFutureDates
        this.recentDateFormatStr = config.recentDateFormatStr
        this.saveUnparseableEntries = config.saveUnparseableEntries
        this.serverLanguageCode = config.serverLanguageCode
        this.serverTimeZone = config.serverTimeZone
        this.shortMonthNames = config.shortMonthNames
    }

    // Copy constructor, intended for use by FTPClient only

    /**
     * 复制构造函数。
     *
     * @param systemKey 所连接服务器的系统类型
     * @param config 源配置
     */
    init(systemKey: String, config: FTPClientConfig) {
        this.serverSystemKey = systemKey
        this.defaultDateFormatStr = config.defaultDateFormatStr
        this.lenientFutureDates = config.lenientFutureDates
        this.recentDateFormatStr = config.recentDateFormatStr
        this.saveUnparseableEntries = config.saveUnparseableEntries
        this.serverLanguageCode = config.serverLanguageCode
        this.serverTimeZone = config.serverTimeZone
        this.shortMonthNames = config.shortMonthNames
    }

    /**
     * 根据所给系统类型和日期格式构造一个 FTPClientConfig 实例。
     *
     * @param systemKey 所连接的服务器的系统类型。{@link #getServerSystemKey() systemKey}相关信息。
     * @param defaultDateFormatStr 默认日期格式。{@link #setDefaultDateFormatStr() defaultDateFormatStr}相关信息。
     * @param recentDateFormatStr  辅助日期格式。{@link #setRecentDateFormatStr() recentDateFormatStr}相关信息。
     */
    public init(systemKey: String, defaultDateFormatStr: String, recentDateFormatStr: ?String) {
        this(systemKey)
        this.defaultDateFormatStr = defaultDateFormatStr
        this.recentDateFormatStr = recentDateFormatStr
    }

    /**
     *  构造函数，此处给出了系统类型、日期格式、语言代码等大部分属性值。
     *
     * @param systemKey 所连接的服务器的系统类型。{@link #getServerSystemKey() systemKey}相关信息。
     * @param defaultDateFormatStr 默认日期格式。{@link #setDefaultDateFormatStr() defaultDateFormatStr}相关信息。
     * @param recentDateFormatStr  辅助日期格式。{@link #setRecentDateFormatStr() recentDateFormatStr}相关信息。
     * @param serverLanguageCode 语言代码。
     * @param shortMonthNames 自定义月份集合字符串。
     * @param serverTimeZone 服务器文件系统所使用时区。
     */
    public init(
        systemKey: String,
        defaultDateFormatStr: String,
        recentDateFormatStr: ?String,
        serverLanguageCode: String,
        shortMonthNames: String,
        serverTimeZone: ?TimeZone
    ) {
        this(systemKey)
        this.defaultDateFormatStr = defaultDateFormatStr
        this.recentDateFormatStr = recentDateFormatStr
        this.serverLanguageCode = serverLanguageCode
        this.shortMonthNames = shortMonthNames
        this.serverTimeZone = serverTimeZone
    }

    /**
     * 构造函数，对 FTPClientConfig 中所有的属性进行了设置。
     *
     * @param systemKey 所连接的服务器的系统类型。{@link #getServerSystemKey() systemKey}相关信息。
     * @param defaultDateFormatStr 默认日期格式。{@link #setDefaultDateFormatStr() defaultDateFormatStr}相关信息。
     * @param recentDateFormatStr  辅助日期格式。{@link #setRecentDateFormatStr() recentDateFormatStr}相关信息。
     * @param serverLanguageCode 语言代码。
     * @param shortMonthNames 自定义月份集合字符串。
     * @param serverTimeZone 服务器文件系统所使用时区。
     * @param lenientFutureDates 如果为true，会处理因时间不同步条件而产生的问题。{@link  #setLenientFutureDates() lenientFutureDates}相关信息。
     * @param saveUnparseableEntries 解析失败时是否创建FTPFile条目。{@link  #setUnparseableEntries() saveUnparseableEntries}相关信息。
     */
    public init(
        systemKey: String,
        defaultDateFormatStr: String,
        recentDateFormatStr: ?String,
        serverLanguageCode: String,
        shortMonthNames: String,
        serverTimeZone: ?TimeZone,
        lenientFutureDates: Bool,
        saveUnparseableEntries: Bool
    ) {
        this(systemKey);
        this.defaultDateFormatStr = defaultDateFormatStr
        this.lenientFutureDates = lenientFutureDates
        this.recentDateFormatStr = recentDateFormatStr
        this.saveUnparseableEntries = saveUnparseableEntries
        this.serverLanguageCode = serverLanguageCode
        this.shortMonthNames = shortMonthNames
        this.serverTimeZone = serverTimeZone
    }

    /**
     * 获取默认日期格式。
     *
     * @return 表示默认日期格式的字符串
     */
    public func getDefaultDateFormatStr() {
        return defaultDateFormatStr
    }

    /**
     * 获取辅助日期格式。
     *
     * @return 表示辅助日期格式的字符串
     */
    public func getRecentDateFormatStr() {
        return recentDateFormatStr
    }

    /**
     * 获取语言代码。
     *
     * @return 表示语言代码的字符串
     */
    public func getServerLanguageCode() {
        return serverLanguageCode
    }

    /**
     * 获取服务器系统类型。\n
     * 返回值应为 FTPClientConfig.SYST_* 中的一个，或者为实现了 FTPFileEntryParser 和 Configurable 接口的解析器的完全限定类名。
     *
     * @return 表示服务器系统类型的字符串
     */
    public func getServerSystemKey() {
        return serverSystemKey
    }

    /**
     * 获取服务器文件列表中使用的时区。
     *
     * @return 服务器文件列表使用的时区
     */
    public func getServerTimeZone() {
        return serverTimeZone
    }

    /**
     * 获取自定义月份名称集合。
     *
     * @return 表示自定义月份名称集合的字符串
     */
    public func getShortMonthNames() {
        return shortMonthNames
    }

    /**
     * 当解析失败会创建 {@link FTPFile FTPFile} 条目时，返回 true 。其中 FTPFile 将只包含未解析的条目，{@link FTPFile#isValid()}会返回 false 。否则返回 false 。
     *
     * @return 当解析失败会创建 FTPFile 条目时，返回 true 。否则，返回 false 。
     */
    public func getUnparseableEntries() {
        return this.saveUnparseableEntries
    }

    /**
     * 获取{@link #setLenientFutureDates(boolean) lenientFutureDates}的属性值。
     *
     * @return lenientFutureDates的值
     */
    public func isLenientFutureDates() {
        return lenientFutureDates
    }

    /**
     * 设置默认日期格式 defaultDateFormatStr 。\n
     * 这个属性指定了一个主要的日期格式，该格式将由使用次配置的解析器用于解析文件时间戳。\n
     * 如果出入参数为 None ，解析器将使用在 en_US 区域设置下的最常用日期格式作为默认值。\n
     * 此日期格式应符合java.text.SimpleDateFormat中描述的格式要求。(https://www.example.com/server-utils-docs)
     *
     * @param defaultDateFormatStr 所设置的日期格式字符串
     */
    public func setDefaultDateFormatStr(defaultDateFormatStr: ?String): Unit {
        this.defaultDateFormatStr = defaultDateFormatStr
    }

    /**
     * 设置属性 lenientFutureDates 的值。该属性为 Bool 类型，默认为 true ，并且只有当属性 recentDateFormatStr 不为 None 时，它的值才有意义。\n
     * 如果将该属性设置为 true ，那么当解析器遇到一个可以用最近日期格式解析的日期时，只有当解析到的日期超过当前日期一天时（如：本地的日期为2024-7-3，而解析到的日期为2024-7-4），解析器才会将其归类为前一年的日期。
     * 这样使得在服务器时间不同步的情况下也能解析正确。主要用于 Unix 系统。
     *
     * @param lenientFutureDates 如果为 true ，能处理因时间不同步条件而产生的问题
     */
    public func setLenientFutureDates(lenientFutureDates: Bool): Unit {
        this.lenientFutureDates = lenientFutureDates
    }

    /**
     * 设置辅助日期格式 recentDateFormatStr 。主要用于 Unix 系统。
     *
     * @param recentDateFormatStr 所设置的日期格式字符串
     */
    public func setRecentDateFormatStr(recentDateFormatStr: ?String): Unit {
        this.recentDateFormatStr = recentDateFormatStr
    }

    /**
     * 设置语言代码。
     *
     * @param serverLanguageCode 所设置的语言代码字符串
     */
    public func setServerLanguageCode(serverLanguageCode: String): Unit {
        this.serverLanguageCode = serverLanguageCode
    }

    /**
     * 设置 FTP 服务器所在时区。
     *
     * @param serverTimeZone 所设置的时区
     */
    public func setServerTimeZone(serverTimeZone: ?TimeZone): Unit {
        this.serverTimeZone = serverTimeZone
    }

    /**
     * 设置文件时间戳解析器所使用的月份名称。
     *
     * @param shortMonthNames 使用的月份名称字符串
     * @see #shortMonthNames
     */
    public func setShortMonthNames(shortMonthNames: String): Unit {
        this.shortMonthNames = shortMonthNames
    }

    /**
     * 设置解析失败后是否创建FTPFile条目。\n
     *
     * 如果设置为 true ，在解析失败的情况下，将创建 FTPFile 对象，其中将仅包含未解析的条目，即 {@link FTPFile#getRawListing()}方法返回的原始列表字符串。
     * 同时，{@link FTPFile#isValid()}方法将返回 false ，指示该 FTPFile 条目无效。\n
     * 如果为false，则不会创建 FTPFile 对象。
     *
     * @param saveUnparseable 是否创建FTPFile条目
     */
    public func setUnparseableEntries(saveUnparseable: Bool): Unit {
        this.saveUnparseableEntries = saveUnparseable
    }
}
