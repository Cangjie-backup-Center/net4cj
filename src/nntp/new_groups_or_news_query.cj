package commonsNet.nntp

import std.time.DateTime

/**
 * 用于NNTP NEWGROUPS和NEWNEWS查询的类，分别对应于listNewNewsGroups和listNewNews。避免手动格式化date、time、distribution、newgroup参数。
 *
 * 可以像下面这样使用：
 * <pre>
 * query = NewsGroupsOrNewsQuery(DateTime.of(year: 97,month: 11,dayOfMonth: 15), false);
 * query.addDistribution("comp")
 * let newsgroups = client.listNewgroups(query)
 * </pre>
 * 这将检索自1997年11月15日起创建的以comp前缀开头的新闻组列表。
 *
 * @see NNTPClient
 */
public class NewGroupsOrNewsQuery {
    private let date: String
    private let time: String
    private let _isGMT: Bool

    private var distributions: ?StringBuilder
    private var newsgroups: ?StringBuilder

    /**
     * 使用给定时间作为参考点创建新查询。
     *
     * @param date The 新群组或消息到达的日期。
     * @param gmt  如果日期应被视为GMT，则为True，否则为false。
     */
    public NewGroupsOrNewsQuery(dateTime: DateTime, gmt: Bool) {
        this.distributions = None
        this.newsgroups = None
        this._isGMT = gmt
        this.date = dateTime.toString("yyMMdd")
        this.time = dateTime.toString("HHmmss")
    }

    /**
     * 向查询中添加一个distribution。新闻组的distribution部分时是名称第一个点前面的片段（例如comp，alt，rec）。
     *
     * 只有匹配distributions中的一个的新闻组，或者在NEWNEWS的情况下，只有匹配的新闻组文章，才会作为查询结果。\n
     * 添加的distributions是可选的。
     *
     * @param distribution 要添加到查询中的distribution。
     */
    public func addDistribution(distribution: String) {
        if (distributions.isSome()) {
            distributions.getOrThrow().append(',')
        } else {
            distributions = StringBuilder()
        }
        distributions.getOrThrow().append(distribution)
    }

    /**
     * 添加要查询的新闻组。以这种方式添加的新闻组仅对NEWNEWS命令有意义。
     *
     * 新闻组名称可以包括<code>*</code>通配符，如<code>comp.lang.*</code>。\n
     * 对于NEWNEWS命令必须至少添加一个新闻组。
     *
     * @param newsgroup 要添加的新闻组。
     */
    public func addNewsgroup(newsgroup: String) {
        if (newsgroups.isSome()) {
            newsgroups.getOrThrow().append(',')
        } else {
            newsgroups = StringBuilder()
        }
        newsgroups.getOrThrow().append(newsgroup)
    }

    /**
     * 返回NNTP query格式化的日期（年、月、日，格式为yyMMdd）。
     *
     * @return NNTP query格式化的日期。
     */
    public func getDate() {
        return date
    }

    /**
     * 返回以逗号分隔的distribution列表。如果没有distribution，可能为None。
     *
     * @return distribution列表，如果未指定distribution，则该列表可能为None。
     */
    public func getDistributions(): ?String {
        return distributions?.toString()
    }

    /**
     * 返回以逗号分隔的新闻组列表。如果没有新闻组，可能为None。
     *
     * @return 以逗号分隔的新闻组列表。如果没有新闻组，可能为None。
     */
    public func getNewsgroups(): ?String {
        return newsgroups?.toString()
    }

    /**
     * 返回NNTP query格式化的时间（小时、分钟、秒，格式为HHmmss）。
     *
     * @return NNTP query格式化的时间
     */
    public func getTime() {
        return time
    }

    /**
     * 返回查询日期是否应视为GMT。
     *
     * @return 如果查询日期被视为GMT，则为True，否则为false。
     */
    public func isGMT() {
        return _isGMT
    }

    /**
     * 添加查询中要忽略的新闻组。以这种方式添加的新闻组仅对NEWNEWS命令有意义。
     *
     * 新闻组名称可以包括<code>*</code>通配符，如<code>comp.lang.*</code>。\n
     * 下面创建一个查询，用于搜索所有comp.lang新闻组中除了comp.lang.test组中的新新闻：
     * <pre>
     * query.addNewsgroup("comp.lang.*")
     * query.omitNewsgroup("comp.lang.test")
     * </pre>
     *
     * @param newsgroup 查询中要忽略的新闻组。
     */
    public func omitNewsgroup(newsgroup: String) {
        addNewsgroup("!" + newsgroup)
    }
}
