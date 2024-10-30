package nntp

import commonsNet.nntp.*
import std.time.DateTime
main(): Int64 {
    let nntpServer = "news.eternal-september.org"
    let client = NNTPClient()
    client.connect(nntpServer)

    //获取新闻组的列表
    let newgroups = client.listNewsgroups()
    if (newgroups.isSome()) {
        println("----------newgroups list------------")
        for (i in newgroups.getOrThrow()) {
            println(i.toString())
        }
    }
    println("----------------------------")

    //选定指定的新闻组
    let newgroup = NewsgroupInfo() // 用于保存返回的新闻组的信息
    client.selectNewsgroup(newgroups.getOrThrow()[0].getNewsgroup(), newgroup)

    //读取指定文章并输出内容
    client.selectArticle(1115)

    let articleReader = client.retrieveArticle().getOrThrow()
    println("\n-------get article content---------")
    while (let Some(line) <- articleReader.readln()) {
        println(line)
    }
    articleReader.close()
    println("------content end----------\n")

    // //上传文章
    let allowpost: Bool = client.isAllowedToPost()
    if (allowpost) {
        println("The server allows post!")
        let writer = client.postArticle().getOrThrow()
        let header =SimpleNNTPHeader("test@example.com","test nntp post")
        header.addNewsgroup("eternal-september.test")
        writer.write(header.toString()+"post body ${DateTime.now()}")
        writer.close()
        client.completePendingCommand()
        if (NNTPReply.isPositiveCompletion(client.getReplyCode())) {
            println("Article posted successfully!");
        } else {
            println("Failed to post article. Reply code: " + client.getReplyCode().toString())
        }
    } else {
        println("The server does not allow post!")
    }

    //发送quit命令，主动断开连接诶
    client.logout()
    client.disconnect()
    return 0
}
