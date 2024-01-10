package hnu.commons.net.ftp

from std import collection.ArrayList
from std import io.InputStream
from std import io.StringReader


/**
 * The interface describes a factory for creating FTPFileEntryParsers.
 */
public interface FTPFileEntryParserFactory {
    /**
     * <p>
     * Implementation should be a method that extracts a key from the supplied {@link FTPClientConfig FTPClientConfig} parameter and creates an object
     * implementing the interface FTPFileEntryParser and uses the supplied configuration to configure it.
     * </p>
     * <p>
     * Note that this method will generally not be called in scenarios that call for autodetection of parser type but rather, for situations where the user
     * knows that the server uses a non-default configuration and knows what that configuration is.
     * </p>
     *
     * @param config A {@link FTPClientConfig FTPClientConfig} used to configure the parser created
     *
     * @return the {@link FTPFileEntryParser} so created.
     * @throws ParserInitializationException Thrown on any exception in instantiation
     * @since 1.4
     */
    func createFileEntryParser(config: FTPClientConfig): FTPFileEntryParser

    /**
     * Implementation should be a method that decodes the supplied key and creates an object implementing the interface FTPFileEntryParser.
     *
     * @param key A string that somehow identifies an FTPFileEntryParser to be created.
     *
     * @return the FTPFileEntryParser created.
     * @throws ParserInitializationException Thrown on any exception in instantiation
     */
    func createFileEntryParser(key: String): FTPFileEntryParser
}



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
    func preParse(original: ArrayList<String>): ArrayList<String>

    /**
     * Reads the next entry using the supplied BufferedReader object up to whatever delimits one entry from the next. Implementors must define this for the
     * particular ftp system being parsed. In many but not all cases, this can be defined simply by calling BufferedReader.readLine().
     *
     * @param reader The BufferedReader object from which entries are to be read.
     *
     * @return A string representing the next ftp entry or null if none found.
     * @throws IOException thrown on any IO Error reading from the reader.
     */
    func readNextEntry(reader: StringReader<InputStream>): ?String
}


public class DefaultFTPFileEntryParserFactory <: FTPFileEntryParserFactory{
        /**
     * <p>
     * Implementation should be a method that extracts a key from the supplied {@link FTPClientConfig FTPClientConfig} parameter and creates an object
     * implementing the interface FTPFileEntryParser and uses the supplied configuration to configure it.
     * </p>
     * <p>
     * Note that this method will generally not be called in scenarios that call for autodetection of parser type but rather, for situations where the user
     * knows that the server uses a non-default configuration and knows what that configuration is.
     * </p>
     *
     * @param config A {@link FTPClientConfig FTPClientConfig} used to configure the parser created
     *
     * @return the {@link FTPFileEntryParser} so created.
     * @throws ParserInitializationException Thrown on any exception in instantiation
     * @since 1.4
     */
   override public func createFileEntryParser(config: FTPClientConfig): FTPFileEntryParser{
        return DefaultFTPFileEntryParser()
   }

    /**
     * Implementation should be a method that decodes the supplied key and creates an object implementing the interface FTPFileEntryParser.
     *
     * @param key A string that somehow identifies an FTPFileEntryParser to be created.
     *
     * @return the FTPFileEntryParser created.
     * @throws ParserInitializationException Thrown on any exception in instantiation
     */
   override public func createFileEntryParser(key: String): FTPFileEntryParser{
        return DefaultFTPFileEntryParser()
   }
}



public class DefaultFTPFileEntryParser <: FTPFileEntryParser {
    /**
     * Parses a line of an FTP server file listing and converts it into a usable format in the form of an <code> FTPFile </code> instance. If the file listing
     * line doesn't describe a file, <code> null </code> should be returned, otherwise a <code> FTPFile </code> instance representing the files in the directory
     * is returned.
     *
     * @param listEntry A line of text from the file listing
     * @return An FTPFile instance corresponding to the supplied entry
     */
    public override func parseFTPEntry(listEntry: String): ?FTPFile {
        return FTPFile()
    }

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
    public override func preParse(original: ArrayList<String>): ArrayList<String> {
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
    public override func readNextEntry(reader: StringReader<InputStream>): ?String {
        return reader.readln()
    }
}
