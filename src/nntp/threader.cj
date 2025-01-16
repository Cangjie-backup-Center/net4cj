package commonsNet.nntp

import std.collection.HashMap

/**
 * 一个消息线程算法的实现。
 */
public class Threader {
    /**
     * 构建消息容器
     *
     * @param threadable 可线程化的消息对象
     * @param idTable ID表
     */
    private static func buildContainer(threadable: Threadable, idTable: HashMap<String, NntpThreadContainer>): Unit {
        var id = threadable.messageThreadId()
        var bogusIdCount = 0
        var container: NntpThreadContainer

        if (let Some(c) <- idTable.get(id)) {
            // A NntpThreadContainer exists for this id already. This should be a forward reference, but may
            // be a duplicate id, in which case we will need to generate a bogus placeholder id
            if (c.threadable.isSome()) { // duplicate ids...
                bogusIdCount++ // Avoid dead local store warning
                id = "<Bogus-id:${bogusIdCount}>"
                container = NntpThreadContainer()
                idTable.put(id, container)
            } else {
                // The container just contained a forward reference to this message, so let's
                // fill in the threadable field of the container with this message
                container = c
            }
        } else {
            // No container exists for that message Id. Create one and insert it into the hash table.
            container = NntpThreadContainer()
            idTable.put(id, container)
        }
        container.threadable = threadable

        // Iterate through all the references and create ThreadContainers for any references that
        // don't have them.
        var parentRef = None<NntpThreadContainer>

        let references = threadable.messageThreadReferences()
        for (refString in references) {
            var ref: NntpThreadContainer
            if (let Some(r) <- idTable.get(refString)) {
                ref = r
            } else { // if this id doesn't have a container, create one
                ref = NntpThreadContainer()
                idTable.put(refString, ref)
            }

            // Link references together in the order they appear in the References: header,
            // IF they don't have a parent already &&
            // IF it will not cause a circular reference
            if (let Some(p) <- parentRef) {
                if (ref.parent.isNone() && !refEq(p, ref) && !ref.findChild(p)) {
                    ref.parent = p
                    ref.next = p.child
                    p.child = ref
                }
            }

            parentRef = ref
        }

        // parentRef is now set to the container of the last element in the references field. make that
        // be the parent of this container, unless doing so causes a circular reference
        if (let Some(p) <- parentRef) {
            if (refEq(p, container) || container.findChild(p)) {
                parentRef = None
            }
        }

        // if it has a parent already, it's because we saw this message in a References: field, and presumed
        // a parent based on the other entries in that field. Now that we have the actual message, we can
        // throw away the old parent and use this new one

        if (container.parent.isSome()) {
            var rest: ?NntpThreadContainer = container.parent.getOrThrow().child
            var prev: ?NntpThreadContainer = None
            while (let Some(r) <- rest) {
                if (refEq(r, container)) {
                    break
                }
                prev = r
                rest = r.next
            }

            if (rest.isNone()) {
                throw IllegalStateException("Didnt find ${container} in parent ${container.parent}")
            }

            // Unlink this container from the parent's child list
            if (let Some(prev) <- prev) {
                prev.next = container.next
            } else {
                container.parent.getOrThrow().child = container.next
            }

            container.next = None
            container.parent = None
        }

        // If we have a parent, link container into the parents child list
        if (let Some(pr) <- parentRef) {
            container.parent = pr
            container.next = pr.child
            pr.child = container
        }
    }

    /**
     * 查找所有现有ThreadContainer的根集合
     *
     * @param idTable ID表
     * @return root 表示根节点的NntpThreadContainer
     */
    private static func findRootSet(idTable: HashMap<String, NntpThreadContainer>): NntpThreadContainer {
        let root = NntpThreadContainer()

        for ((_, container) in idTable) {
            if (container.parent.isNone()) {
                if (container.next.isSome()) {
                    throw IllegalStateException("container.next is ${container.next}")
                }
                container.next = root.child
                root.child = container
            }
        }

        return root
    }

    /**
     * 如果根集合中的任何两个成员具有相同的主题，则将它们合并。这是为了尝试处理没有References头的消息。
     *
     * @param root 根节点
     */
    private static func gatherSubjects(root: NntpThreadContainer): Unit {
        let subjectTable = HashMap<String, NntpThreadContainer>()

        var container = root.child
        while (let Some(c) <- container) {
            var threadable = c.threadable

            // No threadable? If so, it is a dummy node in the root set.
            // Only root set members may be dummies, and they always have at least 2 kids
            // Take the first kid as representative of the subject
            if (threadable.isNone()) {
                threadable = c.child.getOrThrow().threadable
            }

            let subj = threadable.getOrThrow().simplifiedSubject()

            if (subj.isEmpty()) {
                container = c.next
                continue
            }

            let old = subjectTable.get(subj)

            // Add this container to the table iff:
            // - There exists no container with this subject
            // - or this is a dummy container and the old one is not - the dummy one is
            // more interesting as a root, so put it in the table instead
            // - The container in the table has a "Re:" version of this subject, and
            // this container has a non-"Re:" version of this subject. The non-"Re:" version
            // is the more interesting of the two.
            if (old.isNone() || c.threadable.isNone() && old.getOrThrow().threadable.isSome() ||
                old.getOrThrow().threadable.isSome() && old.getOrThrow().threadable.getOrThrow().subjectIsReply() &&
                c.threadable.isSome() && !c.threadable.getOrThrow().subjectIsReply()) {
                subjectTable.put(subj, c)
            }

            container = c.next
        }

        // If the table is empty, we're done
        if (subjectTable.isEmpty()) {
            return
        }

        // subjectTable is now populated with one entry for each subject which occurs in the
        // root set. Iterate over the root set, and gather together the difference.
        var prev: ?NntpThreadContainer = None
        container = root.child
        var rest: ?NntpThreadContainer = container.getOrThrow().next

        while (let Some(c) <- container) {
            var threadable = c.threadable
            // is it a dummy node?
            if (threadable.isNone()) {
                threadable = c.child.getOrThrow().threadable
            }

            let subj = threadable.getOrThrow().simplifiedSubject()

            // Don't thread together all subjectless messages
            if (subj.isEmpty()) {
                prev = container
                container = rest
                rest = rest?.next ?? None
                continue
            }

            let old = subjectTable.get(subj)

            if (old.isSome() && refEq(old.getOrThrow(), c)) { // That's us
                prev = container
                container = rest
                rest = rest?.next ?? None
                continue
            }

            // We have now found another container in the root set with the same subject
            // Remove the "second" message from the root set
            if (let Some(p) <- prev) {
                p.next = c.next
            } else {
                root.child = c.next
            }
            c.next = None

            if (old.getOrThrow().threadable.isNone() && c.threadable.isNone()) {
                // both dummies - merge them
                var tail: ?NntpThreadContainer = old.getOrThrow().child
                while (tail.isSome() && tail.getOrThrow().next.isSome()) {
                    tail = tail.getOrThrow().next
                }

                if (tail.isSome()) {
                    tail.getOrThrow().next = c.child
                }

                tail = c.child
                while (tail.isSome()) {
                    tail.getOrThrow().parent = old
                    tail = tail.getOrThrow().next
                }

                c.child = None
            } else if (old.getOrThrow().threadable.isNone() ||
                c.threadable.isSome() && c.threadable.getOrThrow().subjectIsReply() &&
                !old.getOrThrow().threadable.getOrThrow().subjectIsReply()) {
                // Else if old is empty, or c has "Re:" and old does not ==> make this message a child of old
                c.parent = old
                c.next = old.getOrThrow().child
                old.getOrThrow().child = c
            } else {
                // else make the old and new messages be children of a new dummy container.
                // We create a new container object for old.msg and empty the old container
                let newc = NntpThreadContainer()
                newc.threadable = old.getOrThrow().threadable
                newc.child = old.getOrThrow().child

                var tail = newc.child
                while (tail.isSome()) {
                    tail.getOrThrow().parent = newc
                    tail = tail.getOrThrow().next
                }

                old.getOrThrow().threadable = None
                old.getOrThrow().child = None

                c.parent = old
                newc.parent = old

                // Old is now a dummy- give it 2 kids , c and newc
                old.getOrThrow().child = c
                c.next = newc
            }
            // We've done a merge, so keep the same prev
            container = prev

            prev = container
            container = rest
            rest = rest?.next ?? None
        }

        subjectTable.clear()
    }

    /**
     * 删除任何空的或虚拟的ThreadContainer
     *
     * @param parent 父节点
     */
    private static func pruneEmptyContainers(parent: NntpThreadContainer): Unit {
        var prev: ?NntpThreadContainer = None
        var container: ?NntpThreadContainer = parent.child
        var next: ?NntpThreadContainer = container.getOrThrow().next

        while (let Some(c) <- container) {

            // Is it empty and without any children? If so,delete it
            if (c.threadable.isNone() && c.child.isNone()) {
                if (let Some(p) <- prev) {
                    p.next = c.next
                } else {
                    parent.child = c.next
                }

                // Set container to prev so that prev keeps its same value the next time through the loop
                container = prev
            }
                // Else if empty, with kids, and (not at root or only one kid)
                else if (c.threadable.isNone() && (c.parent.isSome() || c.child.getOrThrow().next.isNone())) {
                // We have an invalid/expired message with kids. Promote the kids to this level.
                let kids = c.child

                // Remove this container and replace with 'kids'.
                if (let Some(p) <- prev) {
                    p.next = kids
                } else {
                    parent.child = kids
                }

                // Make each child's parent be this level's parent -> i.e. promote the children.
                // Make the last child's next point to this container's next
                // i.e. splice kids into the list in place of container
                var tail: NntpThreadContainer = kids.getOrThrow()
                while (tail.next.isSome()) {
                    tail.parent = c.parent
                    tail = tail.next.getOrThrow()
                }

                tail.parent = c.parent
                tail.next = c.next

                // next currently points to the item after the inserted items in the chain - reset that, so we process the newly
                // promoted items next time round
                next = kids

                // Set container to prev so that prev keeps its same value the next time through the loop
                container = prev
            } else if (c.child.isSome()) {
                // A real message , with kids
                // Iterate over the children
                pruneEmptyContainers(c)
            }

            prev = container
            container = next
            next = container?.next ?? None
        }
    }

    /**
     * 客户端传入一个Threadable对象的列表，Threader构建一个连接的消息“图”
     *
     * @param messages 要线程化的消息列表，不能为空
     * @return result 如果消息列表为空或root.child为空，则返回None
     */
    public static func thread<E>(messages: Iterable<E>): ?E where E <: Threadable {
        var idTable = HashMap<String, NntpThreadContainer>()

        // walk through each Threadable element
        for (t in messages) {
            if (!t.isDummy()) {
                buildContainer(t, idTable)
            }
        }

        if (idTable.isEmpty()) {
            return None
        }

        let root = findRootSet(idTable)
        idTable.clear()

        pruneEmptyContainers(root)
        root.reverseChildren()
        gatherSubjects(root)
        if (root.next.isSome()) {
            throw IllegalStateException("root node has a next: ${root}")
        }

        var r = root.child
        while (r.isSome()) {
            if (r.getOrThrow().threadable.isNone()) {
                r.getOrThrow().threadable = r.getOrThrow().child.getOrThrow().threadable.getOrThrow().makeDummy()
            }
            r = r.getOrThrow().next
        }

        let result = root.child?.threadable ?? None
        root.flush()

        return match (result) {
            case Some(r) => r as E
            case None => None<E>
        }
    }
}

/**
 * 一个占位符实用类，用于构建Threadable的树结构。
 * Threadable对象
 */
class NntpThreadContainer <: ToString {
    var threadable: ?Threadable = None
    var parent: ?NntpThreadContainer = None
    var next: ?NntpThreadContainer = None
    var child: ?NntpThreadContainer = None

    /**
     * 查找目标是否在子节点中
     *
     * @param target 目标节点
     * @return 如果child在self的树下，则返回true。检测循环引用
     */
    func findChild(target: NntpThreadContainer): Bool {
        if (child.isSome()) {
            if (refEq(child.getOrThrow(), target)) {
                return true
            }
            return child.getOrThrow().findChild(target)
        }
        return false
    }

    /**
     * 将NntpThreadContainer树结构复制到底层的Threadable对象中
     * （使Threadable树看起来像NntpThreadContainer树）
     */
    func flush(): Unit {
        if (parent.isSome() && threadable.isNone()) {
            throw IllegalStateException("no threadable in container")
        }

        parent = None
        threadable?.setChild(child?.threadable ?? None)

        child?.flush()
        child = None

        threadable?.setNext(next?.threadable ?? None)

        next?.flush()
        next = None

        threadable = None
    }

    /**
     * 反转整个子集
     */
    func reverseChildren(): Unit {
        if (child.isSome()) {
            var kid: ?NntpThreadContainer = child
            var prev: ?NntpThreadContainer = None
            var rest: ?NntpThreadContainer = kid.getOrThrow().next

            while (kid.isSome()) {
                kid.getOrThrow().next = prev

                prev = kid
                kid = rest
                rest = rest?.next ?? None
            }

            child = prev

            // Do it for the kids
            kid = child
            while (kid.isSome()) {
                kid.getOrThrow().reverseChildren()

                kid = kid.getOrThrow().next
            }
        }
    }

    public override func toString() {
        return "NntpThreadContainer={messageThreadId=${threadable?.messageThreadId()}}"
    }
}
