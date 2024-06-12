package hnu.commons.net.nntp

/**
 * Class contains details about an article. Create an instance of the class and pass it to the appropriate NNTP method. The values will be populated on return.
 */
public class ArticleInfo {
    public var articleId: String = ""
    public var articleNumber: Int64 = -1
}
