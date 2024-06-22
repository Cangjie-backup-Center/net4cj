package hnu.commons.net.nntp

/**
 * A placeholder interface for threadable message objects Author: Rory Winston (rwinston@checkfree.com)
 */
public interface Threadable {
    func isDummy(): Bool

    func makeDummy(): Threadable

    func messageThreadId(): String

    func messageThreadReferences(): Array<String>

    func setChild(child: ?Threadable): Unit

    func setNext(next: ?Threadable): Unit

    func simplifiedSubject(): String

    func subjectIsReply(): Bool
}
