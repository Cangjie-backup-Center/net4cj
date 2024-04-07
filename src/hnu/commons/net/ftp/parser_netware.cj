package hnu.commons.net.ftp

public class NetwareFTPEntryParser <: ConfigurableFTPFileEntryParserImpl {
    /**
     * Default date format is e.g. Feb 22 2006
    */
    private static let  DEFAULT_DATE_FORMAT : String= "MMM dd yyyy";

    /**
     * Default recent date format is e.g. Feb 22 17:32
     */
    private static let DEFAULT_RECENT_DATE_FORMAT : String= "MMM dd HH:mm";

    /**
     * this is the regular expression used by this parser. Example: d [-W---F--] SCION_VOL2 512 Apr 13 23:12 VOL2
     */
    private static let REGEX : String= "(d|-){1}\\s+" + "\\[([-A-Z]+)\\]\\s+" + "(\\S+)\\s+" + "(\\d+)\\s+" + "(\\S+\\s+\\S+\\s+((\\d+:\\d+)|(\\d{4})))" + "\\s+(.*)"; 

    /**
     * The default constructor for a NetwareFTPEntryParser object.
     *
     * @throws IllegalArgumentException Thrown if the regular expression is unparseable. Should not be seen under normal conditions. If it is seen, this is a
     *                                  sign that <code>REGEX</code> is not a valid regular expression.
     */
    public init() {
        this(None);
    }

    /**
     * This constructor allows the creation of an NetwareFTPEntryParser object with something other than the default configuration.
     *
     * @param config The {@link FTPClientConfig configuration} object used to configure this parser.
     * @throws IllegalArgumentException Thrown if the regular expression is unparseable. Should not be seen under normal conditions. If it is seen, this is a
     *                                  sign that <code>REGEX</code> is not a valid regular expression.
     * @since 1.4
     */
    public init(config: ?FTPClientConfig) {
        super(REGEX);
        configure(config);
    }
   
    /**
     * Defines a default configuration to be used when this class is instantiated without a {@link FTPClientConfig FTPClientConfig} parameter being specified.
     *
     * @return the default configuration for this parser.
     */
    protected override func getDefaultConfiguration() : FTPClientConfig {
        return FTPClientConfig(FTPClientConfig.SYST_NETWARE, DEFAULT_DATE_FORMAT, DEFAULT_RECENT_DATE_FORMAT);
    }

    /**
     * Parses a line of an NetwareFTP server file listing and converts it into a usable format in the form of an <code> FTPFile </code> instance. If the file
     * listing line doesn't describe a file, <code> null </code> is returned, otherwise a <code> FTPFile </code> instance representing the files in the
     * directory is returned.
     * <p>
     * Netware file permissions are in the following format: RWCEAFMS, and are explained as follows:
     * <ul>
     * <li><b>S</b> - Supervisor; All rights.
     * <li><b>R</b> - Read; Right to open and read or execute.
     * <li><b>W</b> - Write; Right to open and modify.
     * <li><b>C</b> - Create; Right to create; when assigned to a file, allows a deleted file to be recovered.
     * <li><b>E</b> - Erase; Right to delete.
     * <li><b>M</b> - Modify; Right to rename a file and to change attributes.
     * <li><b>F</b> - File Scan; Right to see directory or file listings.
     * <li><b>A</b> - Access Control; Right to modify trustee assignments and the Inherited Rights Mask.
     * </ul>
     *
     * See <a href="http://www.novell.com/documentation/nfap10/index.html?page=/documentation/nfap10/nfaubook/data/abxraws.html"> here</a> for more details
     *
     * @param entry A line of text from the file listing
     * @return An FTPFile instance corresponding to the supplied entry
     */
    public override func parseFTPEntry(entry : String) :? FTPFile{

        let f : FTPFile= FTPFile();
        if (matches(entry)) {
            let dirString :? String= group(1);
            let attrib :? String= group(2);
            let user :? String= group(3);
            let size :? String= group(4);
            let datestr :? String= group(5);
            let name :? String= group(9);

            try {
                if(datestr.isSome()){
                    f.setTimestamp(super.parseTimestamp(datestr.getOrThrow()));
                }else{
                    f.setTimestamp(super.parseTimestamp(String.empty));
                }
            } catch (e: TimeParseException) {
                // intentionally do nothing
            }

            // is it a DIR or a file
            f.setType(FTPFile.FILE_TYPE);
            if(dirString.isSome()){
                if (dirString.getOrThrow().trimAscii()=="d") {
                    f.setType(FTPFile.DIRECTORY_TYPE);
                }
            }

            if(user.isSome()){
                f.setUser(user.getOrThrow());
            }else{
                f.setUser(String.empty);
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
            

            // Now set the permissions (or at least a subset thereof - full permissions would probably require
            // subclassing FTPFile and adding extra metainformation there)
            if(attrib.isSome()){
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

