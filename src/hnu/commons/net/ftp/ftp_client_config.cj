package hnu.commons.net.ftp

public class FTPClientConfig {

    /**
     * Identifier by which a Unix-based ftp server is known throughout the commons-net ftp system.
     */
    public static let SYST_UNIX = "UNIX";

    /**
     * Identifier for alternate UNIX parser; same as {@link #SYST_UNIX} but leading spaces are trimmed from file names. This is to maintain backwards
     * compatibility with the original behavior of the parser which ignored multiple spaces between the date and the start of the file name.
     *
     * @since 3.4
     */
    public static let SYST_UNIX_TRIM_LEADING = "UNIX_LTRIM";

    /**
     * Identifier by which a vms-based ftp server is known throughout the commons-net ftp system.
     */
    public static let SYST_VMS = "VMS";

    /**
     * Identifier by which a WindowsNT-based ftp server is known throughout the commons-net ftp system.
     */
    public static let SYST_NT = "WINDOWS";

    /**
     * Identifier by which an OS/2-based ftp server is known throughout the commons-net ftp system.
     */
    public static let SYST_OS2 = "OS/2";

    /**
     * Identifier by which an OS/400-based ftp server is known throughout the commons-net ftp system.
     */
    public static let SYST_OS400 = "OS/400";

    /**
     * Identifier by which an AS/400-based ftp server is known throughout the commons-net ftp system.
     */
    public static let SYST_AS400 = "AS/400";

    /**
     * Identifier by which an MVS-based ftp server is known throughout the commons-net ftp system.
     */
    public static let SYST_MVS = "MVS";

    /**
     * Some servers return an "UNKNOWN Type: L8" message in response to the SYST command. We set these to be a Unix-type system. This may happen if the ftpd in
     * question was compiled without system information.
     *
     * NET-230 - Updated to be UPPERCASE so that the check done in createFileEntryParser will succeed.
     */
    public static let SYST_L8 = "TYPE: L8";

    /**
     * Identifier by which a Netware-based ftp server is known throughout the commons-net ftp system.
     */
    public static let SYST_NETWARE = "NETWARE";

    /**
     * Identifier by which a Mac pre OS-X -based ftp server is known throughout the commons-net ftp system.
     */
    // Full string is "MACOS Peter's Server"; the substring below should be enough
    public static let SYST_MACOS_PETER = "MACOS PETER"; // NET-436

    private let serverSystemKey: String
    private var defaultDateFormatStr: ?String = None

    private var recentDateFormatStr: ?String = None

    private var lenientFutureDates = true; // NET-407

    private var serverLanguageCode: String = ""

    private var shortMonthNames: String = ""

    private var serverTimeZoneId: ?String = None

    private var saveUnparseableEntries: Bool = false

    /**
     * Convenience constructor mainly for use in testing. Constructs a UNIX configuration.
     */
    public init() {
        this(SYST_UNIX)
    }

    /**
     * The main constructor for an FTPClientConfig object
     *
     * @param systemKey key representing system type of the server being connected to. See {@link #getServerSystemKey() serverSystemKey} If set to the empty
     *                  string, then FTPClient uses the system type returned by the server. However, this is not recommended for general use; the correct system
     *                  type should be set if it is known.
     */
    public init(systemKey: String) {
        this.serverSystemKey = systemKey
    }

    /**
     * Copy constructor
     *
     * @param config source
     */
    public init(config: FTPClientConfig) {
        this.serverSystemKey = config.serverSystemKey
        this.defaultDateFormatStr = config.defaultDateFormatStr
        this.lenientFutureDates = config.lenientFutureDates
        this.recentDateFormatStr = config.recentDateFormatStr
        this.saveUnparseableEntries = config.saveUnparseableEntries
        this.serverLanguageCode = config.serverLanguageCode
        this.serverTimeZoneId = config.serverTimeZoneId
        this.shortMonthNames = config.shortMonthNames
    }

    // Copy constructor, intended for use by FTPClient only
    init(systemKey: String, config: FTPClientConfig) {
        this.serverSystemKey = systemKey
        this.defaultDateFormatStr = config.defaultDateFormatStr
        this.lenientFutureDates = config.lenientFutureDates
        this.recentDateFormatStr = config.recentDateFormatStr
        this.saveUnparseableEntries = config.saveUnparseableEntries
        this.serverLanguageCode = config.serverLanguageCode
        this.serverTimeZoneId = config.serverTimeZoneId
        this.shortMonthNames = config.shortMonthNames
    }

    /**
     * Constructor which allows setting of the format string member fields
     *
     * @param systemKey            key representing system type of the server being connected to. See {@link #getServerSystemKey() serverSystemKey}
     * @param defaultDateFormatStr See {@link #setDefaultDateFormatStr(String) defaultDateFormatStr}
     * @param recentDateFormatStr  See {@link #setRecentDateFormatStr(String) recentDateFormatStr}
     */
    public init(systemKey: String, defaultDateFormatStr: String, recentDateFormatStr: ?String) {
        this(systemKey)
        this.defaultDateFormatStr = defaultDateFormatStr
        this.recentDateFormatStr = recentDateFormatStr
    }

    /**
     * Constructor which allows setting of most member fields
     *
     * @param systemKey            key representing system type of the server being connected to. See {@link #getServerSystemKey() serverSystemKey}
     * @param defaultDateFormatStr See {@link #setDefaultDateFormatStr(String) defaultDateFormatStr}
     * @param recentDateFormatStr  See {@link #setRecentDateFormatStr(String) recentDateFormatStr}
     * @param serverLanguageCode   See {@link #setServerLanguageCode(String) serverLanguageCode}
     * @param shortMonthNames      See {@link #setShortMonthNames(String) shortMonthNames}
     * @param serverTimeZoneId     See {@link #setServerTimeZoneId(String) serverTimeZoneId}
     */
    public init(
        systemKey: String,
        defaultDateFormatStr: String,
        recentDateFormatStr: ?String,
        serverLanguageCode: String,
        shortMonthNames: String,
        serverTimeZoneId: String
    ) {
        this(systemKey)
        this.defaultDateFormatStr = defaultDateFormatStr
        this.recentDateFormatStr = recentDateFormatStr
        this.serverLanguageCode = serverLanguageCode
        this.shortMonthNames = shortMonthNames
        this.serverTimeZoneId = serverTimeZoneId
    }

    /**
     * Constructor which allows setting of all member fields
     *
     * @param systemKey              key representing system type of the server being connected to. See {@link #getServerSystemKey() serverSystemKey}
     * @param defaultDateFormatStr   See {@link #setDefaultDateFormatStr(String) defaultDateFormatStr}
     * @param recentDateFormatStr    See {@link #setRecentDateFormatStr(String) recentDateFormatStr}
     * @param serverLanguageCode     See {@link #setServerLanguageCode(String) serverLanguageCode}
     * @param shortMonthNames        See {@link #setShortMonthNames(String) shortMonthNames}
     * @param serverTimeZoneId       See {@link #setServerTimeZoneId(String) serverTimeZoneId}
     * @param lenientFutureDates     See {@link #setLenientFutureDates(boolean) lenientFutureDates}
     * @param saveUnparseableEntries See {@link #setUnparseableEntries(boolean) saveUnparseableEntries}
     */
    public init(
        systemKey: String,
        defaultDateFormatStr: String,
        recentDateFormatStr: ?String,
        serverLanguageCode: String,
        shortMonthNames: String,
        serverTimeZoneId: String,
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
        this.serverTimeZoneId = serverTimeZoneId
    }

    /**
     * getter for the {@link #setDefaultDateFormatStr(String) defaultDateFormatStr} property.
     *
     * @return Returns the defaultDateFormatStr property.
     */
    public func getDefaultDateFormatStr() {
        return defaultDateFormatStr
    }

    /**
     * getter for the {@link #setRecentDateFormatStr(String) recentDateFormatStr} property.
     *
     * @return Returns the recentDateFormatStr property.
     */
    public func getRecentDateFormatStr() {
        return recentDateFormatStr
    }

    /**
     * <p>
     * getter for the {@link #setServerLanguageCode(String) serverLanguageCode} property.
     * </p>
     *
     * @return Returns the serverLanguageCode property.
     */
    public func getServerLanguageCode() {
        return serverLanguageCode
    }

    /**
     * Getter for the serverSystemKey property. This property specifies the general type of server to which the client connects. Should be either one of the
     * <code>FTPClientConfig.SYST_*</code> codes or else the fully qualified class name of a parser implementing both the <code>FTPFileEntryParser</code> and
     * <code>Configurable</code> interfaces.
     *
     * @return Returns the serverSystemKey property.
     */
    public func getServerSystemKey() {
        return serverSystemKey
    }

    /**
     * getter for the {@link #setServerTimeZoneId(String) serverTimeZoneId} property.
     *
     * @return Returns the serverTimeZoneId property.
     */
    public func getServerTimeZoneId() {
        return serverTimeZoneId
    }

    /**
     * <p>
     * getter for the {@link #setShortMonthNames(String) shortMonthNames} property.
     * </p>
     *
     * @return Returns the shortMonthNames.
     */
    public func getShortMonthNames() {
        return shortMonthNames
    }

    /**
     * @return true if list parsing should return FTPFile entries even for unparseable response lines
     *         <p>
     *         If true, the FTPFile for any unparseable entries will contain only the unparsed entry {@link FTPFile#getRawListing()} and
     *         {@link FTPFile#isValid()} will return {@code false}
     */
    public func getUnparseableEntries() {
        return this.saveUnparseableEntries
    }

    /**
     * <p>
     * getter for the {@link #setLenientFutureDates(boolean) lenientFutureDates} property.
     * </p>
     *
     * @return Returns the lenientFutureDates (default true).
     */
    public func isLenientFutureDates() {
        return lenientFutureDates
    }

    /**
     * <p>
     * setter for the defaultDateFormatStr property. This property specifies the main date format that will be used by a parser configured by this configuration
     * to parse file timestamps. If this is not specified, such a parser will use as a default value, the most commonly used format which will be in as used in
     * <code>en_US</code> locales.
     * </p>
     * <p>
     * This should be in the format described for <code>java.text.SimpleDateFormat</code>. property.
     * </p>
     *
     * @param defaultDateFormatStr The defaultDateFormatStr to set.
     */
    public func setDefaultDateFormatStr(defaultDateFormatStr: ?String): Unit {
        this.defaultDateFormatStr = defaultDateFormatStr
    }

    /**
     * <p>
     * setter for the lenientFutureDates property. This boolean property (default: true) only has meaning when a {@link #setRecentDateFormatStr(String)
     * recentDateFormatStr} property has been set. In that case, if this property is set true, then the parser, when it encounters a listing parseable with the
     * recent date format, will only consider a date to belong to the previous year if it is more than one day in the future. This will allow all out-of-synch
     * situations (whether based on "slop" - i.e. servers simply out of synch with one another or because of time zone differences - but in the latter case it
     * is highly recommended to use the {@link #setServerTimeZoneId(String) serverTimeZoneId} property instead) to resolve correctly.
     * </p>
     * <p>
     * This is used primarily in unix-based systems.
     * </p>
     *
     * @param lenientFutureDates set true to compensate for out-of-synch conditions.
     */
    public func setLenientFutureDates(lenientFutureDates: Bool): Unit {
        this.lenientFutureDates = lenientFutureDates
    }

    /**
     * <p>
     * setter for the recentDateFormatStr property. This property specifies a secondary date format that will be used by a parser configured by this
     * configuration to parse file timestamps, typically those less than a year old. If this is not specified, such a parser will not attempt to parse using an
     * alternate format.
     * </p>
     * <p>
     * This is used primarily in unix-based systems.
     * </p>
     * <p>
     * This should be in the format described for <code>java.text.SimpleDateFormat</code>.
     * </p>
     *
     * @param recentDateFormatStr The recentDateFormatStr to set.
     */
    public func setRecentDateFormatStr(ecentDateFormatStr: ?String): Unit {
        this.recentDateFormatStr = recentDateFormatStr
    }

    /**
     * <p>
     * setter for the serverLanguageCode property. This property allows user to specify a <a href="http://www.ics.uci.edu/pub/ietf/http/related/iso639.txt">
     * two-letter ISO-639 language code</a> that will be used to configure the set of month names used by the file timestamp parser. If neither this nor the
     * {@link #setShortMonthNames(String) shortMonthNames} is specified, parsing will assume English month names, which may or may not be significant, depending
     * on whether the date format(s) specified via {@link #setDefaultDateFormatStr(String) defaultDateFormatStr} and/or {@link #setRecentDateFormatStr(String)
     * recentDateFormatStr} are using numeric or alphabetic month names.
     * </p>
     * <p>
     * If the code supplied is not supported here, <code>en_US</code> month names will be used. We are supporting here those language codes which, when a
     * <code> java.util.Locale</code> is constructed using it, and a <code>java.text.SimpleDateFormat</code> is constructed using that Locale, the array
     * returned by the SimpleDateFormat's <code>getShortMonths()</code> method consists solely of three 8-bit ASCII character strings. Additionally, languages
     * which do not meet this requirement are included if a common alternative set of short month names is known to be used. This means that users who can tell
     * us of additional such encodings may get them added to the list of supported languages by contacting the Apache Commons Net team.
     * </p>
     * <p>
     * <strong> Please note that this attribute will NOT be used to determine a locale-based date format for the language. </strong> Experience has shown that
     * many if not most FTP servers outside the United States employ the standard <code>en_US</code> date format orderings of <code>MMM d yyyy</code> and
     * <code>MMM d HH:mm</code> and attempting to deduce this automatically here would cause more problems than it would solve. The date format must be changed
     * via the {@link #setDefaultDateFormatStr(String) defaultDateFormatStr} and/or {@link #setRecentDateFormatStr(String) recentDateFormatStr} parameters.
     * </p>
     *
     * @param serverLanguageCode The value to set to the serverLanguageCode property.
     */
    public func setServerLanguageCode(serverLanguageCode: String): Unit {
        this.serverLanguageCode = serverLanguageCode
    }

    /**
     * <p>
     * setter for the serverTimeZoneId property. This property allows a time zone to be specified corresponding to that known to be used by an FTP server in
     * file listings. This might be particularly useful to clients such as Ant that try to use these timestamps for dependency checking.
     * </p>
     * <p>
     * This should be one of the identifiers used by <code>java.util.TimeZone</code> to refer to time zones, for example, <code>America/Chicago</code> or
     * <code>Asia/Rangoon</code>.
     * </p>
     *
     * @param serverTimeZoneId The serverTimeZoneId to set.
     */
    public func setServerTimeZoneId(serverTimeZoneId: String): Unit {
        this.serverTimeZoneId = serverTimeZoneId
    }

    /**
     * <p>
     * setter for the shortMonthNames property. This property allows the user to specify a set of month names used by the server that is different from those
     * that may be specified using the {@link #setServerLanguageCode(String) serverLanguageCode} property.
     * </p>
     * <p>
     * This should be a string containing twelve strings each composed of three characters, delimited by pipe (|) characters. Currently, only 8-bit ASCII
     * characters are known to be supported. For example, a set of month names used by a hypothetical Icelandic FTP server might conceivably be specified as
     * <code>"jan|feb|mar|apr|ma&#xED;|j&#xFA;n|j&#xFA;l|&#xE1;g&#xFA;|sep|okt|n&#xF3;v|des"</code>.
     * </p>
     *
     * @param shortMonthNames The value to set to the shortMonthNames property.
     */
    public func setShortMonthNames(shortMonthNames: String): Unit {
        this.shortMonthNames = shortMonthNames
    }

    /**
     * Allow list parsing methods to create basic FTPFile entries if parsing fails.
     * <p>
     * In this case, the FTPFile will contain only the unparsed entry {@link FTPFile#getRawListing()} and {@link FTPFile#isValid()} will return {@code false}
     *
     * @param saveUnparseable if true, then create FTPFile entries if parsing fails
     */
    public func setUnparseableEntries(saveUnparseable: Bool): Unit {
        this.saveUnparseableEntries = saveUnparseable
    }
}
