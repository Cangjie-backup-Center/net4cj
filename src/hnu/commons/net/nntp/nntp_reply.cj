package hnu.commons.net.nntp

/**
 * NNTPReply类记录了NNTP响应码的一组常量，含义参考RFC 977.
 */
public class NNTPReply {

    /** NNTP reply code {@value}. */
    public static let HELP_TEXT_FOLLOWS = 100;

    /** NNTP reply code {@value}. */
    public static let DEBUG_OUTPUT = 199;

    /** NNTP reply code {@value}. */
    public static let SERVER_READY_POSTING_ALLOWED = 200;

    /** NNTP reply code {@value}. */
    public static let SERVER_READY_POSTING_NOT_ALLOWED = 201;

    /** NNTP reply code {@value}. */
    public static let SLAVE_STATUS_NOTED = 202;

    /** NNTP reply code {@value}. */
    public static let CLOSING_CONNECTION = 205;

    /** NNTP reply code {@value}. */
    public static let GROUP_SELECTED = 211;

    /** NNTP reply code {@value}. */
    public static let ARTICLE_RETRIEVED_HEAD_AND_BODY_FOLLOW = 220;

    /** NNTP reply code {@value}. */
    public static let ARTICLE_RETRIEVED_HEAD_FOLLOWS = 221;

    /** NNTP reply code {@value}. */
    public static let ARTICLE_RETRIEVED_BODY_FOLLOWS = 222;

    /** NNTP reply code {@value}. */
    public static let ARTICLE_RETRIEVED_REQUEST_TEXT_SEPARATELY = 223;

    /** NNTP reply code {@value}. */
    public static let ARTICLE_LIST_BY_MESSAGE_ID_FOLLOWS = 230;

    /** NNTP reply code {@value}. */
    public static let NEW_NEWSGROUP_LIST_FOLLOWS = 231;

    /** NNTP reply code {@value}. */
    public static let ARTICLE_TRANSFERRED_OK = 235;

    /** NNTP reply code {@value}. */
    public static let ARTICLE_POSTED_OK = 240;

    /** NNTP reply code {@value}. */
    public static let AUTHENTICATION_ACCEPTED = 281;

    /** NNTP reply code {@value}. */
    public static let SEND_ARTICLE_TO_TRANSFER = 335;

    /** NNTP reply code {@value}. */
    public static let SEND_ARTICLE_TO_POST = 340;

    /** NNTP reply code {@value}. */
    public static let MORE_AUTH_INFO_REQUIRED = 381;

    /** NNTP reply code {@value}. */
    public static let SERVICE_DISCONTINUED = 400;

    /** NNTP reply code {@value}. */
    public static let NO_SUCH_NEWSGROUP = 411;

    /** NNTP reply code {@value}. */
    public static let NO_NEWSGROUP_SELECTED = 412;

    /** NNTP reply code {@value}. */
    public static let NO_CURRENT_ARTICLE_SELECTED = 420;

    /** NNTP reply code {@value}. */
    public static let NO_NEXT_ARTICLE = 421;

    /** NNTP reply code {@value}. */
    public static let NO_PREVIOUS_ARTICLE = 422;

    /** NNTP reply code {@value}. */
    public static let NO_SUCH_ARTICLE_NUMBER = 423;

    /** NNTP reply code {@value}. */
    public static let NO_SUCH_ARTICLE_FOUND = 430;

    /** NNTP reply code {@value}. */
    public static let ARTICLE_NOT_WANTED = 435;

    /** NNTP reply code {@value}. */
    public static let TRANSFER_FAILED = 436;

    /** NNTP reply code {@value}. */
    public static let ARTICLE_REJECTED = 437;

    /** NNTP reply code {@value}. */
    public static let POSTING_NOT_ALLOWED = 440;

    /** NNTP reply code {@value}. */
    public static let POSTING_FAILED = 441;

    /**
     * NNTP reply code {@value}.
     */
    public static let AUTHENTICATION_REQUIRED = 480;

    /** NNTP reply code {@value}. */
    public static let AUTHENTICATION_REJECTED = 482;

    /** NNTP reply code {@value}. */
    public static let COMMAND_NOT_RECOGNIZED = 500;

    /** NNTP reply code {@value}. */
    public static let COMMAND_SYNTAX_ERROR = 501;

    /** NNTP reply code {@value}. */
    public static let PERMISSION_DENIED = 502;

    /** NNTP reply code {@value}. */
    public static let PROGRAM_FAULT = 503;

    /**
     * 测试响应码是否为信息性响应。所有以1开头的代码都是积极的信息响应。信息性响应用于提供人类可读的信息，例如帮助文本。
     *
     * @param reply 要测试的响应码
     * @return 如果响应码是一个信息性响应，则为true，如果不是，则为false。
     */
    public static func isInformational(reply: Int64) {
        return reply >= 100 && reply < 200
    }

    /**
     * 测试响应码是否为否定的永久响应。所有以5开头的代码都是否定的永久响应。当NNTP服务器没有实现命令、命令格式不正确或发生严重的程序错误时，会产生否定的永久响应。
     *
     * @param reply 要测试的响应码
     * @return 如果响应码是一个否定的永久响应，则为true，如果不是，则为false。
     */
    public static func isNegativePermanent(reply: Int64) {
        return reply >= 500 && reply < 600;
    }

    /**
     * 测试响应码是否为否定的瞬态响应。所有以4开头的代码都是否定的瞬态响应。当NNTP服务器由于某种原因无法执行格式正确的命令，将发送否定的瞬态响应。\n
     * 例如，检索不存在的项目将导致否定的瞬态响应。
     *
     * @param reply 要测试的响应码
     * @return 如果响应码是一个否定的瞬态响应，则为true，如果不是，则为false。
     */
    public static func isNegativeTransient(reply: Int64) {
        return reply >= 400 && reply < 500;
    }

    /**
     * 测试响应码是否为肯定的完成响应。所有以2开头的代码都是肯定的完成响应。NNTP服务器将在命令最终成功完成时发送肯定的完成响应。
     *
     * @param reply 要测试的响应码
     * @return 如果响应码是一个肯定的完成响应，则为true，如果不是，则为false。
     */
    public static func isPositiveCompletion(reply: Int64) {
        return reply >= 200 && reply < 300;
    }

    /**
     * 测试响应码是否为肯定的中间响应。所有以3开头的代码都是肯定的中间响应。NNTP服务器将在成功完成多部分命令或命令序列的一部分时发送肯定的中间响应。例如，在成功的POST命令之后，将发送一个肯定的中间响应，以指示服务器已准备好接收要发布的文章。
     *
     * @param reply 要测试的响应码
     * @return 如果响应码是一个肯定的中间响应，则为true，如果不是，则为false。
     */
    public static func isPositiveIntermediate(reply: Int64) {
        return reply >= 300 && reply < 400;
    }

    private NNTPReply() {
    }
}
