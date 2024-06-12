package hnu.commons.net.nntp

from std import time.DateTime

/**
 * The NewGroupsOrNewsQuery class. This is used to issue NNTP NEWGROUPS and NEWNEWS queries, implemented by
 * {@link org.apache.commons.net.nntp.NNTPClient#listNewNewsgroups listNewNewsGroups } and {@link org.apache.commons.net.nntp.NNTPClient#listNewNews listNewNews
 * } respectively. It prevents you from having to format date, time, distribution, and newgroup arguments.
 * <p>
 * You might use the class as follows:
 * </p>
 *
 * <pre>
 * query = new NewsGroupsOrNewsQuery(new GregorianCalendar(97, 11, 15), false);
 * query.addDistribution("comp");
 * NewsgroupInfo[] newsgroups = client.listNewgroups(query);
 * </pre>
 *
 * This will retrieve the list of newsgroups starting with the comp. distribution prefix created since midnight 11/15/97.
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
     * Creates a new query using the given time as a reference point.
     *
     * @param date The date since which new groups or news have arrived.
     * @param gmt  True if the date should be considered as GMT, false if not.
     */
    public NewGroupsOrNewsQuery(dateTime: DateTime, gmt: Bool) {
        this.distributions = None
        this.newsgroups = None
        this._isGMT = gmt
        this.date = dateTime.toString("yyMMdd")
        this.time = dateTime.toString("HHmmss")
    }

    /**
     * Add a distribution group to the query. The distribution part of a newsgroup is the segment of the name preceding the first dot (e.g., comp, alt, rec).
     * Only those newsgroups matching one of the distributions or, in the case of NEWNEWS, an article in a newsgroup matching one of the distributions, will be
     * reported as a query result. Adding distributions is purely optional.
     *
     * @param distribution A distribution to add to the query.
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
     * Add a newsgroup to the list of newsgroups being queried. Newsgroups added this way are only meaningful to the NEWNEWS command. Newsgroup names may
     * include the <code> * </code> wildcard, as in <code>comp.lang.* </code> or <code> comp.lang.java.* </code>. Adding at least one newsgroup is mandatory for
     * the NEWNEWS command.
     *
     * @param newsgroup The newsgroup to add to the list of groups to be checked for new news.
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
     * Return the NNTP query formatted date (year, month, day in the form YYMMDD).
     *
     * @return The NNTP query formatted date.
     */
    public func getDate() {
        return date
    }

    /**
     * Return the comma separated list of distributions. This may be null if there are no distributions.
     *
     * @return The list of distributions, which may be null if no distributions have been specified.
     */
    public func getDistributions(): ?String {
        return distributions?.toString()
    }

    /**
     * Return the comma separated list of newsgroups. This may be null if there are no newsgroups
     *
     * @return The list of newsgroups, which may be null if no newsgroups have been specified.
     */
    public func getNewsgroups(): ?String {
        return newsgroups?.toString()
    }

    /**
     * Return the NNTP query formatted time (hour, minutes, seconds in the form HHMMSS).
     *
     * @return The NNTP query formatted time.
     */
    public func getTime() {
        return time
    }

    /**
     * Return whether or not the query date should be treated as GMT.
     *
     * @return True if the query date is to be treated as GMT, false if not.
     */
    public func isGMT() {
        return _isGMT
    }

    /**
     * Add a newsgroup to the list of newsgroups being queried, but indicate that group should not be checked for new news. Newsgroups added this way are only
     * meaningful to the NEWNEWS command. Newsgroup names may include the <code> * </code> wildcard, as in <code>comp.lang.* </code> or
     * <code> comp.lang.java.* </code>.
     * <p>
     * The following would create a query that searched for new news in all comp.lang.java newsgroups except for comp.lang.java.advocacy.
     * </p>
     *
     * <pre>
     * query.addNewsgroup("comp.lang.java.*");
     * query.omitNewsgroup("comp.lang.java.advocacy");
     * </pre>
     *
     * @param newsgroup The newsgroup to add to the list of groups to be checked for new news, but which should be omitted from the search for new news.
     */
    public func omitNewsgroup(newsgroup: String) {
        addNewsgroup("!" + newsgroup)
    }
}
