package hnu.commons.net.nntp

/**
 * NewsgroupInfo记录与NNTP GROUP、LIST和NEWGROUPS命令返回的新闻组有关的信息，这些命令分别由selectNewsgroup、listNewsgroups和listNewNewsgroups实现。
 *
 * @see NNTPClient
 */
public class NewsgroupInfo <: ToString {
    /**
     * 一个常数，表示新闻组的发布权限未知。例如，NNTP GROUP命令不返回发布信息，因此从该命令获得的NewsgroupInfo实例将具有UNKNOWN_POSTING_PERMISSION。
     */
    public static let UNKNOWN_POSTING_PERMISSION = 0

    /** 一个常数，表示新闻组moderated。 */
    public static let MODERATED_POSTING_PERMISSION = 1

    /** 一个常数，表示一个新闻组是公开的并且unmoderated. */
    public static let PERMITTED_POSTING_PERMISSION = 2

    /**
     * 一个常数，表示新闻组已关闭一般发布。
     */
    public static let PROHIBITED_POSTING_PERMISSION = 3

    private var newsgroup = ""
    private var estimatedArticleCount = 0
    private var firstArticle = 0
    private var lastArticle = 0
    private var postingPermission = 0

    /**
     * 获取新闻组中估计的文章数。此值的准确性将取决于服务器实现。
     *
     * @return 新闻组中估计的文章数。
     */
    public func getArticleCount() {
        return estimatedArticleCount
    }

    /**
     * 获取新闻组中第一篇文章的编号。
     *
     * @return 新闻组中第一篇文章的编号。
     */
    public func getFirstArticle() {
        return firstArticle
    }

    /**
     * 获取新闻组中最后一篇文章的编号。
     *
     * @return 新闻组中最后一篇文章的编号。
     */
    public func getLastArticle() {
        return lastArticle
    }

    /**
     * 获取新闻组名称。
     *
     * @return 新闻组名称。
     */
    public func getNewsgroup() {
        return newsgroup
    }

    /**
     * 获取新闻组的发布权限。将是<code>POSTING_PERMISSION</code>常量之一。
     *
     * @return 新闻组的发布权限状态。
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

    public override func toString() {
        return "NewsgroupInfo={newsgroup=\"${getNewsgroup()}\", firstArticle=${getFirstArticle()}, lastArticle=${getLastArticle()}}"
    }
}
