package hnu.commons.net.nntp

/**
 * NewsgroupInfo stores information pertaining to a newsgroup returned by the NNTP GROUP, LIST, and NEWGROUPS commands, implemented by
 * {@link org.apache.commons.net.nntp.NNTPClient#selectNewsgroup selectNewsgroup } , {@link org.apache.commons.net.nntp.NNTPClient#listNewsgroups listNewsgroups
 * } , and {@link org.apache.commons.net.nntp.NNTPClient#listNewNewsgroups listNewNewsgroups } respectively.
 *
 * @see NNTPClient
 */
public class NewsgroupInfo {
    /**
     * A constant indicating that the posting permission of a newsgroup is unknown. For example, the NNTP GROUP command does not return posting information, so
     * NewsgroupInfo instances obtained from that command will have an UNKNOWN_POSTING_PERMISSION.
     */
    public static let UNKNOWN_POSTING_PERMISSION = 0

    /** A constant indicating that a newsgroup is moderated. */
    public static let MODERATED_POSTING_PERMISSION = 1

    /** A constant indicating that a newsgroup is public and unmoderated. */
    public static let PERMITTED_POSTING_PERMISSION = 2

    /**
     * A constant indicating that a newsgroup is closed for general posting.
     */
    public static let PROHIBITED_POSTING_PERMISSION = 3

    private var newsgroup = ""
    private var estimatedArticleCount = 0
    private var firstArticle = 0
    private var lastArticle = 0
    private var postingPermission = 0

    /**
     * Get the estimated number of articles in the newsgroup. The accuracy of this value will depend on the server implementation.
     *
     * @return The estimated number of articles in the newsgroup.
     */
    public func getArticleCount() {
        return estimatedArticleCount
    }

    /**
     * Get the number of the first article in the newsgroup.
     *
     * @return The number of the first article in the newsgroup.
     */
    public func getFirstArticle() {
        return firstArticle
    }

    /**
     * Get the number of the last article in the newsgroup.
     *
     * @return The number of the last article in the newsgroup.
     */
    public func getLastArticle() {
        return lastArticle
    }

    /**
     * Get the newsgroup name.
     *
     * @return The name of the newsgroup.
     */
    public func getNewsgroup() {
        return newsgroup
    }

    /**
     * Get the posting permission of the newsgroup. This will be one of the <code> POSTING_PERMISSION </code> constants.
     *
     * @return The posting permission status of the newsgroup.
     */
    public func getPostingPermission() {
        return postingPermission
    }

    func setArticleCount(count: Int64) {
        estimatedArticleCount = count
    }

    func setFirstArticle(first: Int64) {
        firstArticle = first
    }

    func setLastArticle(last: Int64) {
        lastArticle = last
    }

    func setNewsgroup(newsgroup: String) {
        this.newsgroup = newsgroup
    }

    func setPostingPermission(permission: Int64) {
        postingPermission = permission
    }
}
