package hnu.commons.net.nntp

/**
 * NNTPCommand stores a set of constants for NNTP command. To interpret the meaning of the codes, familiarity with RFC 977 is assumed.
 */
public class NNTPCommand {
    public static let ARTICLE = "ARTICLE"
    public static let BODY = "BODY"
    public static let GROUP = "GROUP"
    public static let HEAD = "HEAD"
    public static let HELP = "HELP"
    public static let IHAVE = "IHAVE"
    public static let LAST = "LAST"
    public static let LIST = "LIST"
    public static let NEWGROUPS = "NEWGROUPS"
    public static let NEWNEWS = "NEWNEWS"
    public static let NEXT = "NEXT"
    public static let POST = "POST"
    public static let QUIT = "QUIT"
    public static let SLAVE = "SLAVE"
    public static let STAT = "STAT"
    public static let AUTHINFO = "AUTHINFO"
    public static let XOVER = "XOVER"
    public static let XHDR = "XHDR"
}
