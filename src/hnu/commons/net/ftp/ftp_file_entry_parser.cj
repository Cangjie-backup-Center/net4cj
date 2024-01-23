package hnu.commons.net.ftp

from std import collection.ArrayList
from std import io.InputStream
from std import io.StringReader
from std import regex.Regex
from std import regex.RegexOption
from std import regex.RegexException
from std import regex.Matcher
from std import regex.MatchData

public interface FTPFileEntryParser {
    /**
     * Parses a line of an FTP server file listing and converts it into a usable format in the form of an <code> FTPFile </code> instance. If the file listing
     * line doesn't describe a file, <code> null </code> should be returned, otherwise a <code> FTPFile </code> instance representing the files in the directory
     * is returned.
     *
     * @param listEntry A line of text from the file listing
     * @return An FTPFile instance corresponding to the supplied entry
     */
    func parseFTPEntry(listEntry: String): ?FTPFile

    /**
     * This method is a hook for those implementors (such as VMSVersioningFTPEntryParser, and possibly others) which need to perform some action upon the
     * FTPFileList after it has been created from the server stream, but before any clients see the list.
     *
     * The default implementation can be a no-op.
     *
     * @param original Original list after it has been created from the server stream
     *
     * @return Original list as processed by this method.
     */
    func preParse(original: LinkedList<String>): LinkedList<String>

    /**
     * Reads the next entry using the supplied BufferedReader object up to whatever delimits one entry from the next. Implementors must define this for the
     * particular ftp system being parsed. In many but not all cases, this can be defined simply by calling BufferedReader.readLine().
     *
     * @param reader The BufferedReader object from which entries are to be read.
     *
     * @return A string representing the next ftp entry or null if none found.
     * @throws IOException thrown on any IO Error reading from the reader.
     */
    func readNextEntry(reader: StringReader<StreamingSocket>): ?String
}

public abstract class FTPFileEntryParserImpl <: FTPFileEntryParser {

    /**
     * This method is a hook for those implementors (such as VMSVersioningFTPEntryParser, and possibly others) which need to perform some action upon the
     * FTPFileList after it has been created from the server stream, but before any clients see the list.
     *
     * The default implementation can be a no-op.
     *
     * @param original Original list after it has been created from the server stream
     *
     * @return Original list as processed by this method.
     */
    public open override func preParse(original: LinkedList<String>): LinkedList<String> {
        return original
    }

    /**
     * Reads the next entry using the supplied BufferedReader object up to whatever delimits one entry from the next. Implementors must define this for the
     * particular ftp system being parsed. In many but not all cases, this can be defined simply by calling BufferedReader.readLine().
     *
     * @param reader The BufferedReader object from which entries are to be read.
     *
     * @return A string representing the next ftp entry or null if none found.
     * @throws IOException thrown on any IO Error reading from the reader.
     */
    public open override func readNextEntry(reader: StringReader<StreamingSocket>): ?String {
        return match (reader.readln()) {
            case Some(line) => line.trimRight("\r")
            case None => None
        }
    }
}

public class DefaultFTPFileEntryParser <: FTPFileEntryParserImpl {
    /**
     * Parses a line of an FTP server file listing and converts it into a usable format in the form of an <code> FTPFile </code> instance. If the file listing
     * line doesn't describe a file, <code> null </code> should be returned, otherwise a <code> FTPFile </code> instance representing the files in the directory
     * is returned.
     *
     * @param listEntry A line of text from the file listing
     * @return An FTPFile instance corresponding to the supplied entry
     */
    public override func parseFTPEntry(listEntry: String): ?FTPFile {
        return FTPFile(listEntry)
    }
}

/**
 * This implementation allows to pack some FileEntryParsers together and handle the case where the returned dir style isn't clearly defined. The matching parser
 * will be cached. If the cached parser won't match due to the server changed the dir style, a new matching parser will be searched.
 */
public class CompositeFileEntryParser <: FTPFileEntryParserImpl {
    private let ftpFileEntryParsers: Array<FTPFileEntryParser>
    private var cachedFtpFileEntryParser: ?FTPFileEntryParser

    public init(parsers: Array<FTPFileEntryParser>) {
        cachedFtpFileEntryParser = None
        ftpFileEntryParsers = parsers
    }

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

public abstract class RegexFTPFileEntryParserImpl <: FTPFileEntryParserImpl {

    /**
     * internal pattern the matcher tries to match, representing a file entry
     */
    private var pattern: Regex

    /**
     * internal match result used by the parser
     */
    private var result: ?MatchData = None

    /**
     * Internal PatternMatcher object used by the parser. It has protected scope in case subclasses want to make use of it for their own purposes.
     */
    protected var _matcher_: ?Matcher = None

    /**
     * The constructor for a RegexFTPFileEntryParserImpl object. The expression is compiled with flags = 0.
     *
     * @param regex The new regular expression
     */
    public init(regex: String) {
        this(regex, RegexOption())
    }

    /**
     * The constructor for a RegexFTPFileEntryParserImpl object.
     *
     * @param regex The new regular expression
     * @param option the option to apply, see {@link RegexOption}.
     */
    public init(regex: String, option: RegexOption) {
        try {
            pattern = Regex(regex, option)
        } catch (e: RegexException) {
            throw IllegalArgumentException("Unparseable regex supplied: " + regex)
        }
    }

    /**
     * Convenience method
     *
     * @return the number of groups in the internal MatchResult.
     */
    public func getGroupCnt(): Int64 {
        return result?.groupNumber() ?? 0
    }

    /**
     * For debugging purposes - returns a string shows each match group by number.
     *
     * @return a string shows each match group by number.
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
     * Convenience method delegates to the internal MatchResult's matchStr() method.
     *
     * @param group match group number to be retrieved
     *
     * @return the content of the <code>group'th</code> group of the internal match or null if this method is called without a match having been made.
     */
    public func group(group: Int64): ?String {
        return result?.matchStr(group)
    }

    /**
     * Convenience method delegates to the internal MatchResult's matches() method.
     *
     * @param s the String to be matched
     * @return true if s matches this object's regular expression.
     */
    public func matches(s: String): Bool {
        this.result = None
        _matcher_ = pattern.matcher(s)
        this.result = _matcher_.getOrThrow().fullMatch()
        return this.result.isSome()
    }

    /**
     * Alter the current regular expression being utilised for entry parsing and create a new {@link Pattern} instance.
     *
     * @param regex The new regular expression
     * @param option the option to apply, see {@link RegexOption}.
     */
    public func setRegex(regex: String): Unit {
        setRegex(regex, RegexOption())
    }

    /**
     * Alter the current regular expression being utilised for entry parsing and create a new {@link Pattern} instance.
     *
     * @param regex The new regular expression
     * @param option the option to apply, see {@link RegexOption}.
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
 * <p>
 * This abstract class implements the common timestamp parsing algorithm for all the concrete parsers. Classes derived from this one will parse file listings
 * via a supplied regular expression that pulls out the date portion as a separate string which is passed to the underlying {@link FTPTimestampParser delegate}
 * to handle parsing of the file timestamp.
 * <p>
 * This class also implements the {@link Configurable Configurable} interface to allow the parser to be configured from the outside.
 */
public abstract class ConfigurableFTPFileEntryParserImpl <: RegexFTPFileEntryParserImpl & Configurable {
    private let timestampParser: FTPTimestampParser

    public init(regex: String) {
        super(regex)
        timestampParser = FTPTimestampParserImpl()
    }

    public init(regex: String, option: RegexOption) {
        super(regex, option)
        timestampParser = FTPTimestampParserImpl()
    }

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
     * Each concrete subclass must define this member to create a default configuration to be used when that subclass is instantiated without a
     * {@link FTPClientConfig FTPClientConfig} parameter being specified.
     *
     * @return the default configuration for the subclass.
     */
    protected func getDefaultConfiguration(): FTPClientConfig

    /**
     * This method is called by the concrete parsers to delegate timestamp parsing to the timestamp parser.
     *
     * @param timestampStr the timestamp string pulled from the file listing by the regular expression parser, to be submitted to the
     *                     <code>timestampParser</code> for extracting the timestamp.
     * @return a <code>java.util.Calendar</code> containing results of the timestamp parse.
     * @throws ParseException on parse error
     */
    public func parseTimestamp(timestampStr: String): DateTime {
        return this.timestampParser.parseTimestamp(timestampStr)
    }
}
