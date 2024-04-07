package hnu.commons.net.ftp

public class OS400FTPEntryParser <: ConfigurableFTPFileEntryParserImpl {

    private static let DEFAULT_DATE_FORMAT : String= "yy/MM/dd HH:mm:ss"; // 01/11/09 12:30:24

    // user      // size, empty for members  // date stuff, empty for members  // *STMF/*DIR/*FILE/*MEM  // file name, missing, when CWD is a *FILE
    private static let REGEX : String= "(\\S+)\\s+"  + "(?:(\\d+)\\s+)?" + "(?:(\\S+)\\s+(\\S+)\\s+)?"  + "(\\*STMF|\\*DIR|\\*FILE|\\*MEM)\\s+"  + "((\\S+\\s*)+)?"; 
    
    /**
     * The default constructor for a OS400FTPEntryParser object.
     *
     * @throws IllegalArgumentException Thrown if the regular expression is unparseable. Should not be seen under normal conditions. If it is seen, this is a
     *                                  sign that <code>REGEX</code> is not a valid regular expression.
     */
    public init() {
        this(None);
    }

    /**
     * This constructor allows the creation of an OS400FTPEntryParser object with something other than the default configuration.
     *
     * @param config The {@link FTPClientConfig configuration} object used to configure this parser.
     * @throws IllegalArgumentException Thrown if the regular expression is unparseable. Should not be seen under normal conditions. If it is seen, this is a
     *                                  sign that <code>REGEX</code> is not a valid regular expression.
     * @since 1.4
     */
    public init(config :? FTPClientConfig) {
        super(REGEX);
        configure(config);
    }

    /**
     * Defines a default configuration to be used when this class is instantiated without a {@link FTPClientConfig FTPClientConfig} parameter being specified.
     *
     * @return the default configuration for this parser.
     */
    protected override func  getDefaultConfiguration() : FTPClientConfig{
        return FTPClientConfig(FTPClientConfig.SYST_OS400, DEFAULT_DATE_FORMAT, None);
    }

    /**
     *
     * @param string String value that is checked for <code>null</code> or empty.
     * @return {@code true} for <code>null</code> or empty values, else {@code false}.
     */
    private func isNullOrEmpty(string :? String) : Bool{
        if(string.isNone()){
            return true;
        }else if(string.getOrThrow().isEmpty()){
            return true;
        }else{
            return false;
        }
        
    }

    public func parseFTPEntry( entry : String) :? FTPFile{
        let file : FTPFile = FTPFile();
        file.setRawListing(entry);
        var _type : Int64 = FTPFile.UNKNOWN_TYPE;

        if (matches(entry)) {
            let usr :? String= group(1);
            let filesize :? String= group(2);
            var datestr : String= "";
            if (!isNullOrEmpty(group(3)) || !isNullOrEmpty(group(4))) {
                if(!isNullOrEmpty(group(3))){
                   datestr = group(3).getOrThrow() + " ";
                }else{
                    datestr =" " + group(4).getOrThrow();
                }
            }
            let typeStr :? String= group(5);
            var name :? String= group(6);

            var mustScanForPathSeparator : Bool= true;

            try {
                file.setTimestamp(super.parseTimestamp(datestr));
            } catch (e : TimeParseException ) {
                // intentionally do nothing
            }


            if(typeStr.isSome()){
                if (typeStr.getOrThrow().toAsciiUpper()=="*STMF") {
                    _type = FTPFile.FILE_TYPE;
                    if (isNullOrEmpty(filesize) || isNullOrEmpty(name)) {
                        return None;
                    }
                } else if (typeStr.getOrThrow().toAsciiUpper()=="*DIR") {
                    _type = FTPFile.DIRECTORY_TYPE;
                    if (isNullOrEmpty(filesize) || isNullOrEmpty(name)) {
                        return None;
                    }
                } else if (typeStr.getOrThrow().toAsciiUpper()=="*FILE") {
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
                    mustScanForPathSeparator = false;
                    _type = FTPFile.FILE_TYPE;
                } else if (typeStr.getOrThrow().toAsciiUpper()=="*MEM") {
                    mustScanForPathSeparator = false;
                    _type = FTPFile.FILE_TYPE;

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
                    name = name.getOrThrow().replace("/", "\\");
                }   
            }
            
            file.setType(_type);

            if(usr.isSome()){
                file.setUser(usr.getOrThrow());
            }else{
                file.setUser(String.empty);
            }
            

            try {
                if(filesize.isSome()){
                    file.setSize(Int64.parse(filesize.getOrThrow()))
                }else{
                    file.setSize(0);
                }
            } catch (e : IllegalArgumentException) {
                // intentionally do nothing
            }

            if(name.isSome()){
                if (name.getOrThrow().endsWith("/")) {
                    name = name.getOrThrow()[0..(name.getOrThrow().size-1)];
                }
                if (mustScanForPathSeparator) {
                    if (name.getOrThrow().lastIndexOf("/").isSome()) {
                        var pos : Int64=name.getOrThrow().lastIndexOf("/").getOrThrow();
                        name = name.getOrThrow()[pos+1..name.getOrThrow().size];
                    }
                }
            }else{
                file.setName(String.empty);
            }
            return file;
        }
        return None;
    }

}