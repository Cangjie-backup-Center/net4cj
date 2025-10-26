package commonsNet.nntp

import commonsNet.ProtocolCommandListener
import commonsNet.PrintCommandListener
import std.net.IPSocketAddress
import std.unittest.*
import std.unittest.testmacro.*
import std.time.DateTime


@Test
class NNTPClientTest {
    let nntpServer = "news.eternal-september.org"

    @TestCase
    public func test() {
        let client = NNTPClient()
        // client.createCommandSupport()
        // client.addProtocolCommandListener(MyListener())
        client.connect(nntpServer)
        let help = client.listHelp()
        @Assert(help.isSome())
        client.isAllowedToPost()

        let newgroups = client.listNewsgroups()
        @Assert(newgroups.isSome())

        let newgroup = NewsgroupInfo()
        client.selectNewsgroup(newgroups.getOrThrow()[0].getNewsgroup(), newgroup)

        let article = client.retrieveArticle()
        @Assert(article.isSome())
        article?.close()

        let header = client.retrieveArticleHeader()
        @Assert(header.isSome())
        header?.close()

        let body = client.retrieveArticleBody()
        @Assert(body.isSome())
        body?.close()

        let newgroupsIterator = client.iterateNewsgroups()
        for (g in newgroupsIterator) {
            // println(g.getNewsgroup())
        }

        let articlesIterator = client.iterateArticleInfo(newgroup.getFirstArticle(), newgroup.getFirstArticle() + 20)
        for (a in articlesIterator) {
            // println(a)
        }

        let articleIntfo = ArticleInfo()

        if (client.selectNextArticle(articleIntfo)) {
            @Assert(articleIntfo.articleNumber != -1)
        }

        client.selectNextArticle()
        client.selectPreviousArticle()
        client.selectArticle(newgroup.getFirstArticle())

        client.retrieveHeader("Subject", newgroup.getFirstArticle())?.close()
        client.retrieveHeader("Subject", newgroup.getFirstArticle(), newgroup.getFirstArticle() + 20)?.close()

        let fmt = client.listOverviewFmt()

        client.logout()
        client.disconnect()
    }

    @TestCase
    public func testQuery() {
        let client = NNTPClient()
        // client.createCommandSupport()
        // client.addProtocolCommandListener(MyListener())
        client.connect(nntpServer)

        let newgroups = client.listNewsgroups()
        @Assert(newgroups.isSome())

        let newgroup = NewsgroupInfo()
        client.selectNewsgroup(newgroups.getOrThrow()[0].getNewsgroup(), newgroup)
        let query = NewGroupsOrNewsQuery(DateTime.now().addYears(-1), true)
        query.addNewsgroup(newgroup.getNewsgroup())

        let newnews = client.listNewNews(query)
        // println(newnews)

        let newsgroups = client.listNewNewsgroups(query)
        // println(newgroups)

        try {
            for (_ in client.iterateNewNews(query)) {}
        } catch (_) {
            //IOException: NEWNEWS command failed: 480 NEWNEWS command disabled by administrator
        }

        for (_ in client.iterateNewNewsgroups(query)) {}

        query.addDistribution("comp")
        @Assert(query.getDistributions(), "comp")
        client.logout()
        client.disconnect()
    }

    @TestCase
    public func testArticleNumber() {
        let client = NNTPClient()
        // client.createCommandSupport()
        // client.addProtocolCommandListener(MyListener())
        client.connect(nntpServer)

        let newgroups = client.listNewsgroups()
        @Assert(newgroups.isSome())

        let articleIntfo = ArticleInfo()
        client.selectArticle(articleIntfo)
        var reader = client.retrieveArticle(articleIntfo.articleNumber)
        reader?.close()
        reader = client.retrieveArticleHeader(articleIntfo.articleNumber)
        reader?.close()
        reader = client.retrieveArticleBody(articleIntfo.articleNumber)
        reader?.close()

        client.retrieveArticleInfo(articleIntfo.articleNumber)?.close()

        client.selectArticle(articleIntfo.articleNumber)
        client.logout()
        client.disconnect()
    }

    @TestCase
    public func testArticleId() {
        let client = NNTPClient()
        // client.createCommandSupport()
        // client.addProtocolCommandListener(MyListener())
        client.connect(nntpServer)

        let newgroups = client.listNewsgroups()
        @Assert(newgroups.isSome())

        let articleIntfo = ArticleInfo()
        client.selectArticle(articleIntfo)
        var reader = client.retrieveArticle(articleIntfo.articleId)
        reader?.close()
        reader = client.retrieveArticleHeader(articleIntfo.articleId)
        reader?.close()
        reader = client.retrieveArticleBody(articleIntfo.articleId)
        reader?.close()

        client.selectArticle(articleIntfo.articleId)
        client.logout()

        client.disconnect()
    }

    @TestCase
    public func testWildmat() {
        let client = NNTPClient()
        // client.createCommandSupport()
        // client.addProtocolCommandListener(MyListener())
        client.connect(nntpServer)

        var newsgroups = client.listNewsgroups("*g")
        @Assert(newsgroups.isSome())

        for (g in newsgroups.getOrThrow()) {
            @Assert(g.getNewsgroup().endsWith("g"))
        }

        for (g in client.iterateNewsgroups("*g")) {
            @Assert(g.getNewsgroup().endsWith("g"))
        }
        client.logout()
        client.disconnect()
    }

    @TestCase
    public func testPost() {
        let client = NNTPClient()
        client.addProtocolCommandListener(PrintCommandListener())
        client.connect(nntpServer)
        
        let writer = client.postArticle().getOrThrow()
        let header = SimpleNNTPHeader("test@example.com", "test nntp post")
        header.addNewsgroup("eternal-september.test")
        writer.write(header.toString() + "post body ${DateTime.now()}")
        writer.close()
        @Assert(client.completePendingCommand())

        @Assert(client.authenticate("user", "pass"),false)

        client.logout()
        client.disconnect()
    }
}
