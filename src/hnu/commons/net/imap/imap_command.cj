package hnu.commons.net.imap

/**
 * IMAP命令
 */
public class IMAPCommand {

    // 在任意状态都可用的命令
    /**
     * 任意状态都可用
     */
    public static const CAPABILITY = "CAPABILITY"

    /**
     * 任意状态都可用
     */
    public static const NOOP = "NOOP"

    /**
     * 任意状态都可用
     */
    public static const LOGOUT = "LOGOUT"

    // 在Not Authenticated状态可用的命令Commands
    /**
     * 在Not Authenticated状态可用
     */
    public static const STARTTLS = "STARTTLS"

    /**
     * 在Not Authenticated状态可用
     */
    public static const AUTHENTICATE = "AUTHENTICATE"

    /**
     * 在Not Authenticated状态可用
     */
    public static const LOGIN = "LOGIN"

    /**
     * 在Not Authenticated状态可用
     */
    public static const XOAUTH = "XOAUTH"

    // 在authenticated状态可用的命令
    /**
     * 在authenticated状态可用
     */
    public static const SELECT = "SELECT"

    /**
     * 在authenticated状态可用
     */
    public static const EXAMINE = "EXAMINE"

    /**
     * 在authenticated状态可用
     */
    public static const CREATE = "CREATE"

    /**
     * 在authenticated状态可用
     */
    public static const DELETE = "DELETE"

    /**
     * 在authenticated状态可用
     */
    public static const RENAME = "RENAME"
    /**
     * 在authenticated状态可用
     */
    public static const SUBSCRIBE = "SUBSCRIBE"
    /**
     * 在authenticated状态可用
     */
    public static const UNSUBSCRIBE = "UNSUBSCRIBE"
    /**
     * 在authenticated状态可用
     */
    public static const LIST = "LIST"
    /**
     * 在authenticated状态可用
     */
    public static const LSUB = "LSUB"
    /**
     * 在authenticated状态可用
     */
    public static const STATUS = "STATUS" // P2 = list in ()

    /**
     * 在authenticated状态可用
     */
    public static const APPEND = "APPEND" // mbox [(flags)] [date-time] literal

    // 在selected(authenticated的子状态)状态可用的命令
    /**
     * 在selected(authenticated的子状态)状态可用
     */
    public static const CHECK = "CHECK"

    /**
     * 在selected(authenticated的子状态)状态可用
     */
    public static const CLOSE = "CLOSE"

    /**
     * 在selected(authenticated的子状态)状态可用
     */
    public static const EXPUNGE = "EXPUNGE"

    /**
     * 在selected(authenticated的子状态)状态可用
     */
    public static const SEARCH = "SEARCH"

    /**
     * 在selected(authenticated的子状态)状态可用
     */
    public static const FETCH = "FETCH"

    /**
     * 在selected(authenticated的子状态)状态可用
     */
    public static const STORE = "STORE"

    /**
     * 在selected(authenticated的子状态)状态可用
     */
    public static const COPY = "COPY"

    /**
     * 在selected(authenticated的子状态)状态可用
     */
    public static const UID = "UID"
}
