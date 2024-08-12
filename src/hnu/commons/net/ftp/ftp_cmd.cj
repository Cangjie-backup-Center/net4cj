package hnu.commons.net.ftp

/**FTP中可执行的操作命令集合。*/
public class FTPCmd {
    public static let ABOR = "ABOR"

    public static let ACCT = "ACCT"

    public static let ALLO = "ALLO"

    public static let APPE = "APPE"

    public static let CDUP = "CDUP"

    public static let CWD = "CWD"

    public static let DELE = "DELE"

    public static let EPRT = "EPRT"

    public static let EPSV = "EPSV"

    public static let FEAT = "FEAT"

    public static let HELP = "HELP"

    public static let LIST = "LIST"

    public static let MDTM = "MDTM"

    public static let MFMT = "MFMT"

    public static let MKD = "MKD"

    public static let MLSD = "MLSD"

    public static let MLST = "MLST"

    public static let MODE = "MODE"

    public static let NLST = "NLST"

    public static let NOOP = "NOOP"

    public static let PASS = "PASS"

    public static let PASV = "PASV"

    public static let PORT = "PORT"

    public static let PWD = "PWD"

    public static let QUIT = "QUIT"

    public static let REIN = "REIN"

    public static let REST = "REST"

    public static let RETR = "RETR"

    public static let RMD = "RMD"

    public static let RNFR = "RNFR"

    public static let RNTO = "RNTO"

    public static let SITE = "SITE"

    public static let SIZE = "SIZE"

    public static let SMNT = "SMNT"

    public static let STAT = "STAT"

    public static let STOR = "STOR"

    public static let STOU = "STOU"

    public static let STRU = "STRU"

    public static let SYST = "SYST"

    public static let TYPE = "TYPE"

    public static let USER = "USER"

    // Aliases

   /**别名。*/
    public static let ABORT = ABOR;

   /**别名。*/
    public static let ACCOUNT = ACCT;

   /**别名。*/
    public static let ALLOCATE = ALLO;

   /**别名。*/
    public static let APPEND = APPE;

   /**别名。*/
    public static let CHANGE_TO_PARENT_DIRECTORY = CDUP;

   /**别名。*/
    public static let CHANGE_WORKING_DIRECTORY = CWD;

   /**别名。*/
    public static let DATA_PORT = PORT;

   /**别名。*/
    public static let DELETE = DELE;

   /**别名。*/
    public static let FEATURES = FEAT;

   /**别名。*/
    public static let FILE_STRUCTURE = STRU;

   /**别名。*/
    public static let GET_MOD_TIME = MDTM;

   /**别名。*/
    public static let LOGOUT = QUIT;

   /**别名。*/
    public static let MAKE_DIRECTORY = MKD;

   /**别名。*/
    public static let MOD_TIME = MDTM;

   /**别名。*/
    public static let NAME_LIST = NLST;

   /**别名。*/
    public static let PASSIVE = PASV;

   /**别名。*/
    public static let PASSWORD = PASS;

   /**别名。*/
    public static let PRINT_WORKING_DIRECTORY = PWD;

   /**别名。*/
    public static let REINITIALIZE = REIN;

   /**别名。*/
    public static let REMOVE_DIRECTORY = RMD;

   /**别名。*/
    public static let RENAME_FROM = RNFR;

   /**别名。*/
    public static let RENAME_TO = RNTO;

   /**别名。*/
    public static let REPRESENTATION_TYPE = TYPE;

   /**别名。*/
    public static let RESTART = REST;

   /**别名。*/
    public static let RETRIEVE = RETR;

   /**别名。*/
    public static let SET_MOD_TIME = MFMT;

   /**别名。*/
    public static let SITE_PARAMETERS = SITE;

   /**别名。*/
    public static let STATUS = STAT;

   /**别名。*/
    public static let STORE = STOR;

   /**别名。*/
    public static let STORE_UNIQUE = STOU;

   /**别名。*/
    public static let STRUCTURE_MOUNT = SMNT;

   /**别名。*/
    public static let SYSTEM = SYST;

   /**别名。*/
    public static let TRANSFER_MODE = MODE;

   /**别名。*/
    public static let USERNAME = USER;
}
