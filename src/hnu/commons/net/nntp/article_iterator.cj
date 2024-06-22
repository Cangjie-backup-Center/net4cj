package hnu.commons.net.nntp

/**
 * 该类对原始的文章信息｛@code Iterable＜String＞｝进行包装并解析信息为{@code Itarable＜Article＞｝。
 */
class ArticleIterator <: Iterator<Article> & Iterable<Article> {
    private let stringIterator: Iterator<String>

    public init(iterableString: Iterable<String>) {
        this.stringIterator = iterableString.iterator()
    }

    public override func iterator(): Iterator<Article> {
        return this
    }

    /**
     * 获取下一个Article
     *
     * @return 下一个{@link Article}, 如果不可解析，那么isDummy()将为true，并且主题将包含原始信息。迭代完则为None
     */
    public override func next(): Option<Article> {
        if (let Some(line) <- stringIterator.next()) {
            return NNTPClient.parseArticleEntry(line)
        }
        return None
    }
}
