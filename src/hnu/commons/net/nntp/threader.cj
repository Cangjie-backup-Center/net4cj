package hnu.commons.net.nntp

from std import collection.HashMap

/**
 * This is an implementation of a message threading algorithm, as originally devised by Zamie Zawinski.
 * See <a href="http://www.jwz.org/doc/threading.html">http://www.jwz.org/doc/threading.html</a> for details.
 * For his Java implementation, see
 * <a href="http://lxr.mozilla.org/mozilla/source/grendel/sources/grendel/view/Threader.java">
 * http://lxr.mozilla.org/mozilla/source/grendel/sources/grendel/view/Threader.java</a>
 */
public class Threader {
    /**
     *
     * @param threadable
     * @param idTable
     */
    private func buildContainer(threadable: Threadable, idTable: HashMap<String, NntpThreadContainer>): Unit {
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
     * Find the root set of all existing ThreadContainers
     *
     * @param idTable
     * @return root the NntpThreadContainer representing the root node
     */
    private func findRootSet(idTable: HashMap<String, NntpThreadContainer>): NntpThreadContainer {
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
     * If any two members of the root set have the same subject, merge them. This is to attempt to accomodate messages without References: headers.
     *
     * @param root
     */
    private func gatherSubjects(root: NntpThreadContainer): Unit {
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
     * Delete any empty or dummy ThreadContainers
     *
     * @param parent
     */
    private func pruneEmptyContainers(parent: NntpThreadContainer): Unit {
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
     * The client passes in a list of Threadable objects, and the Threader constructs a connected 'graph' of messages
     *
     * @param messages list of messages to thread, must not be empty
     * @return result or None if messages list is empty or root.child is None
     */
    public func thread<E>(messages: Iterable<E>): ?E where E <: Threadable {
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

        return result.getOrThrow() as E
    }
}

/**
 * A placeholder utility class, used for constructing a tree of Threadables Original implementation by Jamie Zawinski. See the Grendel source for more details
 * <a href="http://lxr.mozilla.org/mozilla/source/grendel/sources/grendel/view/Threader.java#511">here</a> Threadable objects
 */
class NntpThreadContainer <: ToString {
    var threadable: ?Threadable = None
    var parent: ?NntpThreadContainer = None
    var next: ?NntpThreadContainer = None
    var child: ?NntpThreadContainer = None

    /**
     *
     * @param target
     * @return true if child is under self's tree. Detects circular references
     */
    func findChild(target: NntpThreadContainer): Bool {
        if (let Some(child) <- child) {
            if (refEq(child, target)) {
                return true
            }
            return child.findChild(target)
        }

        return false
    }

    // Copy the NntpThreadContainer tree structure down into the underlying Threadable objects
    // (Make the Threadable tree look like the NntpThreadContainer tree)
    func flush(): Unit {
        if (parent.isSome() && threadable.isNone()) {
            throw IllegalStateException("no threadable in container")
        }

        parent = None

        if (let Some(t) <- threadable) {
            t.setChild(child?.threadable ?? None)
        }

        if (let Some(c) <- child) {
            c.flush()
            child = None
        }

        if (let Some(t) <- threadable) {
            t.setNext(next?.threadable ?? None)
        }

        if (let Some(n) <- next) {
            n.flush()
            next = None
        }

        threadable = None
    }

    /**
     * Reverse the entire set of children
     *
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
