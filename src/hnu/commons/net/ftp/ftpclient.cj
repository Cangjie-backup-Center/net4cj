package hnu.commons.net.ftp;

from std import regex.*;
from std import random.*;
from std import collection.*;

public class FTP_Client <: FTP & Configurable {

    //系统属性，可用于重写系统类型（被定义后可用于创建任何自动创建的解析器）
    public static let  FTP_SYSTEM_TYPE : String = "org.apache.commons.net.ftp.systemType";

    //系统属性，可用于重写系统类型（在SYST命令失败时将使用该值）
    public static let FTP_SYSTEM_TYPE_DEFAULT : String = "org.apache.commons.net.ftp.systemType.default";


    //定义{@link#isIpAddressFromPasvResponse（）}默认值的系统属性。
    //此属性（如果存在）为以下内容配置默认值：
    //如果客户端接收到服务器对PASV请求的响应，则该响应将包含一个IP地址。如果此属性为true，则客户端将根据服务器的请求使用该IP地址。
    //如果此属性为false或不存在，则客户端将忽略该IP地址，而是使用控制连接的远程地址。
    /*
    * @see #isIpAddressFromPasvResponse()
    * @see #setIpAddressFromPasvResponse(boolean)
    * @since 3.9.0
    */
    public static let FTP_IP_ADDRESS_FROM_PASV_RESPONSE : String = "org.apache.commons.net.ftp.ipAddressFromPasvResponse";

    
    //可选systemType属性文件（{@value}）的名称，该文件是使用{@link Class#getResourceAsStream（String）}加载
    //类型是systemType（由｛@link FTPClient#getSystemType｝确定）
    //值是替换类型或parserClass，它被传递给｛@link FTPFileEntryParserFactory#createFileEntryParser（String）｝
    /**例子
     * <pre>
     * Plan 9=Unix
     * OS410=org.apache.commons.net.ftp.parser.OS400FTPEntryParser
     * </pre>
     */
    public static let SYSTEM_TYPE_PROPERTIES : String = "/systemType.properties";

    //一个常数，表示FTP会话希望所有传输都发生在客户端（本地）和服务器之间，并且服务器应连接到客户端的数据端口以启动数据传输。
    //这是创建FTPClient实例时的默认数据连接模式。
    public static let ACTIVE_LOCAL_DATA_CONNECTION_MODE : Int32= 0;

    //一个常量，指示FTP会话希望所有传输都发生在两个远程服务器之间
    //并且客户端连接的服务器应连接到另一个服务器的数据端口以启动数据传输。
    public static let ACTIVE_REMOTE_DATA_CONNECTION_MODE : Int32= 1;

    //指示FTP会话期望所有传输发生在客户端（本地）和服务器之间并且服务器处于被动模式的常数，
    //要求客户端连接到服务器的数据端口以启动传输。
    public static let PASSIVE_LOCAL_DATA_CONNECTION_MODE : Int32= 2;

    /**
     * A constant indicating the FTP session is expecting all transfers to occur between two remote servers and that the server the client is connected to is in
     * passive mode, requiring the other server to connect to the first server's data port to initiate a data transfer.
     */
    public static let PASSIVE_REMOTE_DATA_CONNECTION_MODE : Int32 = 3;

    /** Pattern for PASV mode responses. Groups: (n,n,n,n),(n),(n) */
    private static let PARMS_PAT : Regex =Regex("(\\d{1,3},\\d{1,3},\\d{1,3},\\d{1,3}),(\\d{1,3}),(\\d{1,3})");

    private static let properties_singleton : PropertiesSingleton = PropertiesSingleton();

    //private static func getOverrideProperties() : Properties{
    //    return properties_singleton.PROPERTIES;
    //}


    static func parsePathname(reply: String) : String {
        
        let param : String= reply[(REPLY_CODE_LEN + 1)..reply.size];
        if (param.startsWith("\"")) {
            let  sb : StringBuilder = StringBuilder();
            var quoteSeen : Bool= false;
            // start after initial quote
            let param_temp =param[1..param.size]; 
            for (c in param_temp) {
                let ch : Char= Char(c);
                if (ch == '"') {
                    if (quoteSeen) {
                        sb.append(ch);
                        quoteSeen = false;
                    } else {
                        // don't output yet, in case doubled
                        quoteSeen = true;
                    }
                } else {
                    if (quoteSeen) { // found lone trailing quote within string
                        return sb.toString();
                    }
                    sb.append(ch); // just another character
                }
            }
            if (quoteSeen) { // found lone trailing quote at end of string
                return sb.toString();
            }
        }
        // malformed reply, return all after reply code and space
        return param;
    }

    private var dataConnectionMode : Int32;
    private var dataTimeout : Duration;

    private var passivePort : Int32;
    private var passiveHost : String;
    private let random : Random;
    private var activeMinPort : Int32;
    private var activeMaxPort : Int32;
    //private InetAddress activeExternalHost;

    /** overrides __activeExternalHost in EPRT/PORT commands. */
    //private InetAddress reportActiveExternalHost;

    /** The address to bind to on passive connections, if necessary. */
    //private InetAddress passiveLocalHost;
    private var fileType : Int32;
    
    private var fileFormat : Int32;// fields are written, but currently not read
    private var fileStructure : Int32;// field is written, but currently not read
    private var fileTransferMode : Int32;// field is written, but currently not read

    private var remoteVerificationEnabled : Bool;

    private var restartOffset : Int64;

    //private var parserFactory : FTPFileEntryParserFactory;

    private var bufferSize : Int32; // buffersize for buffered data streams

    private var sendDataSocketBufferSize : Int32;

    private var receiveDataSocketBufferSize : Int32;

    private var listHiddenFiles : Bool;

    private var useEPSVwithIPv4 : Bool; // whether to attempt EPSV with an IPv4 connection

    // __systemName is a cached value that should not be referenced directly
    // except when assigned in getSystemName and __initDefaults.
    private var systemName : String;

    // __entryParser is a cached value that should not be referenced directly
    // except when assigned in listFiles(String, String) and __initDefaults.
    //private var entryParser : FTPFileEntryParser ;

    // Key used to create the parser; necessary to ensure that the parser type is not ignored
    private var entryParserKey : String;

    private var configuration : FTPClientConfig;

    // Listener used by store/retrieve methods to handle keepalive
    private var copyStreamListener : CopyStreamListener;

    // How long to wait before sending another control keep-alive message
    private var controlKeepAliveTimeout : Duration= Duration.Zero;

    // How long to wait for keepalive message replies before continuing
    // Most FTP servers don't seem to support concurrent control and data connection usage
    private var controlKeepAliveReplyTimeout : Duration= Duration.second;

    // Debug counts for NOOP acks
    private var cslDebug : Array<Int32>;

    /**
     * Enable or disable replacement of internal IP in passive mode. Default enabled using {code NatServerResolverImpl}.
     */
    //private var passiveNatWorkaroundStrategy : HostnameResolver= new NatServerResolverImpl(this);

    /** Controls the automatic server encoding detection (only UTF-8 supported). */
    private var autodetectEncoding : Bool;

    /** Map of FEAT responses. If null, has not been initialized. */
    private var featuresMap : HashMap<String, Set<String>>;

    //private var ipAddressFromPasvResponse : Bool= Boolean.getBoolean(FTPClient.FTP_IP_ADDRESS_FROM_PASV_RESPONSE);


    /**
     * Default FTPClient constructor. Creates a new FTPClient instance with the data connection mode set to <code> ACTIVE_LOCAL_DATA_CONNECTION_MODE </code>,
     * the file type set to <code> FTP.ASCII_FILE_TYPE </code>, the file format set to <code> FTP.NON_PRINT_TEXT_FORMAT </code>, the file structure set to
     * <code> FTP.FILE_STRUCTURE </code>, and the transfer mode set to <code> FTP.STREAM_TRANSFER_MODE </code>.
     * <p>
     * The list parsing auto-detect feature can be configured to use lenient future dates (short dates may be up to one day in the future) as follows:
     *
     * <pre>
     * FTPClient ftp = new FTPClient();
     * FTPClientConfig config = new FTPClientConfig();
     * config.setLenientFutureDates(true);
     * ftp.configure(config);
     * </pre>
     */
    
    public FTP_Client() {
        initDefaults();
        dataTimeout = Duration.millisecond * (-1);
        remoteVerificationEnabled = true;
        parserFactory = new DefaultFTPFileEntryParserFactory();
        configuration = null;
        listHiddenFiles = false;
        useEPSVwithIPv4 = false;
        random = Random();
        passiveLocalHost = null;
    }

   // protected override func _connectAction_() : Unit{
   //     _connectAction_(None);
   // }

}

