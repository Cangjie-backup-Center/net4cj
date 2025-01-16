package commonsNet.nntp

/**
 * 一个用于线程化消息对象的占位符接口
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
