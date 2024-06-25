package hnu.commons.net.nntp

from std import io.ByteArrayStream
from std import unittest.*
from std import unittest.testmacro.*

@Test
class ThreaderTest {
    @TestCase
    public func testThreader() {
        func article(number: Int64, subject: String, id: String, refs: String) {
            let a = Article()
            a.setArticleNumber(number)
            a.setSubject(subject)
            a.setArticleId(id)
            a.addReference(refs)
            return a
        }

        let arr = [
            article(1, "1", "<1>", ""),
            article(11, "11", "<11>", "<1>"),
            article(111, "111", "<111>", "<1> <11>"),
            article(2, "2", "<2>", "<5> <4> <3>"),
            article(3, "3", "<3>", "<5> <4>"),
            article(4, "4", "<4>", "<5>"),
            article(5, "5", "<5>", ""),
            article(1001, "1001", "<xxx>", ""),
            article(1002, "1002", "<xxx>", ""),
            article(12345, "aaa", "<12345>", ""),
            article(12346, "aaa", "<12346>", ""),
            article(201, "201", "<201>", "<200>"),
            article(202, "202", "<202>", "<200>"),
            article(400, "", "<400>", "<nnn> <eeee> <xxxxxx>"),
            article(401, "", "<401>", ""),
            article(402, "", "<402>", ""),
            article(4011, "", "<4011>", "<401>")
        ]

        let root = Threader.thread(arr)

        let output = ByteArrayStream()
        Article.printThread(root.getOrThrow(), output)
    }

    @TestCase
    public func testEmpty() {
        let arr: Array<String> = []
        let iterator = ArticleIterator(arr)
        let root = Threader.thread(iterator)
        @Assert(root.isNone())
    }
}
