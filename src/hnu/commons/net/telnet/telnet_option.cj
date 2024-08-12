package hnu.commons.net.telnet

/**
 * The TelnetOption class cannot be instantiated and only serves as a storehouse for telnet option constants.
 * <p>
 * Details regarding Telnet option specification can be found in RFC 855.
 * </p>
 *
 * @see org.apache.commons.net.telnet.Telnet
 * @see org.apache.commons.net.telnet.TelnetClient
 */
public class TelnetOption {
    /** 选项代码可以具有的最大值： 255 */
    public static let MAX_OPTION_VALUE = 255;

    public static let BINARY = 0;

    public static let ECHO = 1;

    public static let PREPARE_TO_RECONNECT = 2;

    public static let SUPPRESS_GO_AHEAD = 3;

    public static let APPROXIMATE_MESSAGE_SIZE = 4;

    public static let STATUS = 5;

    public static let TIMING_MARK = 6;

    public static let REMOTE_CONTROLLED_TRANSMISSION = 7;

    public static let NEGOTIATE_OUTPUT_LINE_WIDTH = 8;

    public static let NEGOTIATE_OUTPUT_PAGE_SIZE = 9;

    public static let NEGOTIATE_CARRIAGE_RETURN = 10;

    public static let NEGOTIATE_HORIZONTAL_TAB_STOP = 11;

    public static let NEGOTIATE_HORIZONTAL_TAB = 12;

    public static let NEGOTIATE_FORMFEED = 13;

    public static let NEGOTIATE_VERTICAL_TAB_STOP = 14;

    public static let NEGOTIATE_VERTICAL_TAB = 15;

    public static let NEGOTIATE_LINEFEED = 16;

    public static let EXTENDED_ASCII = 17;

    public static let FORCE_LOGOUT = 18;

    public static let BYTE_MACRO = 19;

    public static let DATA_ENTRY_TERMINAL = 20;

    public static let SUPDUP = 21;

    public static let SUPDUP_OUTPUT = 22;

    public static let SEND_LOCATION = 23;

    public static let TERMINAL_TYPE = 24;

    public static let END_OF_RECORD = 25;

    public static let TACACS_USER_IDENTIFICATION = 26;

    public static let OUTPUT_MARKING = 27;

    public static let TERMINAL_LOCATION_NUMBER = 28;

    public static let REGIME_3270 = 29;

    public static let X3_PAD = 30;

    public static let WINDOW_SIZE = 31;

    public static let TERMINAL_SPEED = 32;

    public static let REMOTE_FLOW_CONTROL = 33;

    public static let LINEMODE = 34;

    public static let X_DISPLAY_LOCATION = 35;

    public static let OLD_ENVIRONMENT_VARIABLES = 36;

    public static let AUTHENTICATION = 37;

    public static let ENCRYPTION = 38;

    public static let NEW_ENVIRONMENT_VARIABLES = 39;

    public static let EXTENDED_OPTIONS_LIST = 255;

    // @SuppressWarnings("unused")
    private static let FIRST_OPTION = BINARY;

    private static let LAST_OPTION = EXTENDED_OPTIONS_LIST;

    private static let optionString = [ "BINARY", "ECHO", "RCP", "SUPPRESS GO AHEAD", "NAME", "STATUS", "TIMING MARK", "RCTE", "NAOL", "NAOP",
            "NAOCRD", "NAOHTS", "NAOHTD", "NAOFFD", "NAOVTS", "NAOVTD", "NAOLFD", "EXTEND ASCII", "LOGOUT", "BYTE MACRO", "DATA ENTRY TERMINAL", "SUPDUP",
            "SUPDUP OUTPUT", "SEND LOCATION", "TERMINAL TYPE", "END OF RECORD", "TACACS UID", "OUTPUT MARKING", "TTYLOC", "3270 REGIME", "X.3 PAD", "NAWS",
            "TSPEED", "LFLOW", "LINEMODE", "XDISPLOC", "OLD-ENVIRON", "AUTHENTICATION", "ENCRYPT", "NEW-ENVIRON", "TN3270E", "XAUTH", "CHARSET", "RSP",
            "Com Port Control", "Suppress Local Echo", "Start TLS", "KERMIT", "SEND-URL", "FORWARD_X", "", "", "", "", "", "", "", "", "", "", "", "", "", "",
            "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "",
            "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "",
            "TELOPT PRAGMA LOGON", "TELOPT SSPI LOGON", "TELOPT PRAGMA HEARTBEAT", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "",
            "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "",
            "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "",
            "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "Extended-Options-List" ]

    /**
     * 返回与给定选项代码对应的 telnet 协议选项的字符串表示形式。
     *
     * @param code telnet 协议选项的选项代码
     * @return telnet 协议选项的字符串表示形式
     */
    public static func getOption(code: Int64): String {
        if (optionString[code].isEmpty()) {
            return "UNASSIGNED"
        }
        return optionString[code]
    }

    /**
     * 确定给定的选项代码是否有效。如果有效则返回 true，否则返回 false。
     *
     * @param code 要测试的选项代码。
     * @return 如果选项代码有效则为 True，否则为 false。
     **/
    public static func isValidOption(code: Int64): Bool {
        return code <= LAST_OPTION
    }

    private TelnetOption() {
    }
}
