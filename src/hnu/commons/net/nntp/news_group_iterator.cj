package hnu.commons.net.nntp

/**
 * 该类对原始的新闻组信息｛@code Iterable＜String＞｝进行包装并解析信息为{@code Itarable＜NewsgroupInfo＞｝。
 */
class NewsgroupIterator <: Iterator<NewsgroupInfo> & Iterable<NewsgroupInfo> {
    private let stringIterator: Iterator<String>

    public init(iterableString: Iterable<String>) {
        this.stringIterator = iterableString.iterator()
    }

    public func iterator(): Iterator<NewsgroupInfo> {
        return this
    }

    /**
     * 获取下一个NewsgroupInfo
     *
     * @return 下一个{@link NewsgroupInfo}。迭代完则为None
     */
    public func next(): Option<NewsgroupInfo> {
        if (let Some(line) <- stringIterator.next()) {
            return NNTPClient.parseNewsgroupListEntry(line)
        }
        return None
    }
}
