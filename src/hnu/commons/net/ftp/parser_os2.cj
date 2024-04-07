package hnu.commons.net.ftp

public class OS2FTPEntryParser <: ConfigurableFTPFileEntryParserImpl {

    private static let DEFAULT_DATE_FORMAT : String = "MM-dd-yy HH:mm"; // 11-09-01 12:30
    /**
     * this is the regular expression used by this parser.
     */
    private static let REGEX : String= "\\s*([0-9]+)\\s*" + "(\\s+|[A-Z]+)\\s*" + "(DIR|\\s+)\\s*" + "(\\S+)\\s+(\\S+)\\s+" + "(\\S.*)";

    /**
     * The default constructor for a OS2FTPEntryParser object.
     *
     * @throws IllegalArgumentException Thrown if the regular expression is unparseable. Should not be seen under normal conditions. If it is seen, this is a
     *                                  sign that <code>REGEX</code> is not a valid regular expression.
     */
    public init() {
        this(None);
    }

    /**
     * This constructor allows the creation of an OS2FTPEntryParser object with something other than the default configuration.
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
    protected override func getDefaultConfiguration() : FTPClientConfig{
        return FTPClientConfig(FTPClientConfig.SYST_OS2, DEFAULT_DATE_FORMAT, None);
    }

    /**
     * Parses a line of an OS2 FTP server file listing and converts it into a usable format in the form of an <code> FTPFile </code> instance. If the file
     * listing line doesn't describe a file, <code> null </code> is returned, otherwise a <code> FTPFile </code> instance representing the files in the
     * directory is returned.
     *
     * @param entry A line of text from the file listing
     * @return An FTPFile instance corresponding to the supplied entry
     */
    public func parseFTPEntry(entry : String) :? FTPFile{
        let f : FTPFile= FTPFile();
        if (matches(entry)) {
            let size :? String= group(1);
            let attrib :? String= group(2);
            let dirString :? String= group(3);
            let name :? String= group(6).getOrThrow();
            var datestr : String = " ";
            if(group(4).isSome() && group(5).isSome()){
                datestr=group(4).getOrThrow() + " " + group(5).getOrThrow();
            }else if(group(4).isSome() && group(5).isNone()){
                datestr=group(4).getOrThrow() + " " ;
            }else if(group(4).isNone() && group(5).isSome()){
                datestr=" "+ group(5).getOrThrow();
            }

            

            try {
                f.setTimestamp(super.parseTimestamp(datestr));
            } catch (e : TimeParseException) {
                // intentionally do nothing
            }

            // is it a DIR or a file
            if(dirString.isSome()){
                if ((dirString.getOrThrow().trimAscii() == "DIR") || (attrib.getOrThrow().trimAscii() == "DIR")){
                    f.setType(FTPFile.DIRECTORY_TYPE);
                } else {
                    f.setType(FTPFile.FILE_TYPE);
                } 
            }
            

            // set the name
            if(name.isSome()){
                f.setName(name.getOrThrow().trimAscii());
            }else{
                f.setName(String.empty);
            }
            

            // set the size
            if(size.isSome()){
                f.setSize(Int64.parse(size.getOrThrow().trimAscii()));
            }else{
                f.setSize(0);
            }
    
            return f;
        }
        return None;

    }

}
