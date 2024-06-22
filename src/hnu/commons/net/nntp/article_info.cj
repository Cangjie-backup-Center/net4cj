package hnu.commons.net.nntp

/**
 * 文章信息类。将该类实例传递给响应的NNTP方法，将会在返回时填充其值。
 */
public class ArticleInfo {
    public var articleId: String = ""
    public var articleNumber: Int64 = -1
}
