package hnu.commons.net.ftp

from std import collection.ArrayList
from std import collection.filter
from std import collection.map
from std import collection.collectArray
from std import io.InputStream
from std import io.StringReader

public class FTPListParseEngine {

    /**
     * An empty immutable {@code FTPFile} array.
     */
    private static let EMPTY_FTP_FILE_ARRAY: Array<FTPFile> = []

    private var entries: LinkedList<String> = LinkedList<String>()

    private var internalIterator = entries.iterator()

    private let parser: FTPFileEntryParser

    // Should invalid files (parse failures) be allowed?
    private let saveUnparseableEntries: Bool

    public init(parser: FTPFileEntryParser) {
        this(parser, None)
    }

    /**
     * Intended for use by FTPClient only
     *
     * @since 3.4
     */
    init(parser: FTPFileEntryParser, configuration: ?FTPClientConfig) {
        this.parser = parser
        if (configuration.isSome()) {
            this.saveUnparseableEntries = configuration.getOrThrow().getUnparseableEntries()
        } else {
            this.saveUnparseableEntries = false
        }
    }

    /**
     * Returns a list of FTPFile objects containing the whole list of files returned by the server as read by this object's parser. The files are filtered
     * before being added to the array.
     *
     * @param filter FTPFileFilter.
     *
     * @return a list of FTPFile objects containing the whole list of files returned by the server as read by this object's parser.
     *         <p>
     *         <b> NOTE:</b> This array may contain null members if any of the individual file listings failed to parse. The caller should check each entry for
     *         null before referencing it, or use a filter such as {@link FTPFileFilters#NOT_NONE} which does not allow null entries.
     */
    public func getFileList(fileFilter: (?FTPFile) -> Bool) {
        entries |>
            map<String, ?FTPFile> {
            e =>
            let file = parser.parseFTPEntry(e)
            return if (file.isNone() && saveUnparseableEntries) {
                FTPFile(e)
            } else {
                file
            }
        } |> filter(fileFilter) |> collectArray
    }

    /**
     * Returns an array of FTPFile objects containing the whole list of files returned by the server as read by this object's parser.
     *
     * @return an array of FTPFile objects containing the whole list of files returned by the server as read by this object's parser. None of the entries will
     *         be null
     */
    public func getFiles(): Array<FTPFile> {
        getFiles(FTPFileFilters.NOT_NONE) |> map<?FTPFile, FTPFile> {f => f.getOrThrow()} |> collectArray
    }

    /**
     * Returns an array of FTPFile objects containing the whole list of files returned by the server as read by this object's parser. The files are filtered
     * before being added to the array.
     *
     * @param filter FTPFileFilter, must not be <code>null</code>.
     *
     * @return an array of FTPFile objects containing the whole list of files returned by the server as read by this object's parser.
     *         <p>
     *         <b> NOTE:</b> This array may contain null members if any of the individual file listings failed to parse. The caller should check each entry for
     *         null before referencing it, or use a filter such as {@link FTPFileFilters#NOT_NONE} which does not allow null entries.
     */
    public func getFiles(filter: (?FTPFile) -> Bool): Array<?FTPFile> {
        return getFileList(filter).toArray()
    }

    /**
     * Returns an array of at most <code>quantityRequested</code> FTPFile objects starting at this object's internal iterator's current position. If fewer than
     * <code>quantityRequested</code> such elements are available, the returned array will have a length equal to the number of entries at and after the
     * current position. If no such entries are found, this array will have a length of 0.
     *
     * After this method is called this object's internal iterator is advanced by a number of positions equal to the size of the array returned.
     *
     * @param quantityRequested the maximum number of entries we want to get.
     *
     * @return an array of at most <code>quantityRequested</code> FTPFile objects starting at the current position of this iterator within its list and at least
     *         the number of elements which exist in the list at and after its current position.
     *         <p>
     *         <b> NOTE:</b> This array may contain null members if any of the individual file listings failed to parse. The caller should check each entry for
     *         null before referencing it.
     */
    public func getNext(quantityRequested: Int64): Array<?FTPFile> {
        let tmpResults = ArrayList<?FTPFile>()
        var count = quantityRequested
        while (count > 0) {
            if (let Some(entry) <- this.internalIterator.next()) {
                var temp = this.parser.parseFTPEntry(entry)
                if (temp.isNone() && saveUnparseableEntries) {
                    temp = FTPFile(entry)
                }
                tmpResults.append(temp)
                count--
            } else {
                break
            }
        }
        return tmpResults.toArray()
    }

    /**
     * Internal method for reading (and closing) the input into the <code>entries</code> list. After this method has completed, <code>entries</code> will
     * contain a collection of entries (as defined by <code>FTPFileEntryParser.readNextEntry()</code>), but this may contain various non-entry preliminary lines
     * from the server output, duplicates, and other data that will not be part of the final listing.
     *
     * @param inputStream The socket stream on which the input will be read.
     * @param charsetName The encoding to use.
     *
     */
    private func read(inputStream: StreamingSocket): Unit {
        try (reader = StringReader<StreamingSocket>(inputStream)) {
            while (let Some(line) <- this.parser.readNextEntry(reader)) {
                this.entries.append(line)
            }
        }
    }

    /**
     * Reads (and closes) the initial reading and preparsing of the list returned by the server. After this method has completed, this object will contain a
     * list of unparsed entries (Strings) each referring to a unique file on the server.
     *
     * @param inputStream input stream provided by the server socket.
     * @param charsetName the encoding to be used for reading the stream
     *
     * @throws IOException thrown on any failure to read from the sever.
     */
    public func readServerList(inputStream: StreamingSocket): Unit {
        this.entries = LinkedList<String>()
        read(inputStream)
        this.parser.preParse(this.entries)
        resetIterator()
    }

    /**
     * resets this object's internal iterator to the beginning of the list.
     */
    public func resetIterator(): Unit {
        this.internalIterator = this.entries.iterator()
    }
}
