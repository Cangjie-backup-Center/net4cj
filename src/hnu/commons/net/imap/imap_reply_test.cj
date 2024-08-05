package hnu.commons.net.imap

from std import unittest.*
from std import unittest.testmacro.*

@Test
class IMAPgetreplyTest {
    @TestCase
    public func testgetreply() {
        let contLine = "+ Ready for additional command text"
        @Assert(IMAPReply.CONT, IMAPReply.getReplyCode(contLine))

        let noLine = "A223 NO COPY failed: disk is full"
        @Assert(IMAPReply.NO, IMAPReply.getReplyCode(noLine))

        let okLine = "A001 OK LOGIN completed"
        @Assert(IMAPReply.OK, IMAPReply.getReplyCode(okLine))
    }

    @TestCase
    public func testgetUntaggedreply() {
        let badLine = "* BAD Empty command line";
        @Assert(IMAPReply.BAD, IMAPReply.getUntaggedReplyCode(badLine));

        let continuationLine = "+ Ready for additional command text";
        @Assert(IMAPReply.CONT, IMAPReply.getUntaggedReplyCode(continuationLine));
    }

    @TestCase
    public func testisContinuation() {
        let replyCode = 3;
        @Assert(IMAPReply.isContinuation(replyCode));
        let invalidContinuationReplyCode = 1;
        @Assert(!IMAPReply.isContinuation(invalidContinuationReplyCode))
    }

    @TestCase
    public func testisSuccess() {
        let successfulReplyCode = 0;
        @Assert(IMAPReply.isSuccess(successfulReplyCode));
        let unsuccessfulReplyCode = 2;
        @Assert(!IMAPReply.isSuccess(unsuccessfulReplyCode));
    }

    @TestCase
    public func testisUntagged() {
        let replyLine = "* 18 EXISTS";
        @Assert(IMAPReply.isUntagged(replyLine));
        let taggedLine = "a001 OK LOGOUT completed";
        @Assert(!IMAPReply.isUntagged(taggedLine));
    }

    @TestCase
    public func testliteralCount() {
        let count1 = 342
        let s1 = "* 12 FETCH (BODY[HEADER] {342}"
        @Assert(count1, IMAPReply.literalCount(s1))
        let count2 = 0
        let s2 = "X999 LOGIN {0}"
        @Assert(count2, IMAPReply.literalCount(s2));
    }
}
