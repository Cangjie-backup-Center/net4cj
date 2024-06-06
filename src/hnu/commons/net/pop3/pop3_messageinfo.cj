package hnu.commons.net.pop3

/**
 * POP3MessageInfo is used to return information about messages stored on a POP3 server. Its fields are used to mean slightly different things depending on the
 * information being returned.
 * <p>
 * In response to a status command, <code> number </code> contains the number of messages in the mailbox, <code> size </code> contains the size of the mailbox
 * in bytes, and <code> identifier </code> is null.
 * <p>
 * In response to a message listings, <code> number </code> contains the message number, <code> size </code> contains the size of the message in bytes, and
 * <code> identifier </code> is null.
 * <p>
 * In response to unique identifier listings, <code> number </code> contains the message number, <code> size </code> is undefined, and <code> identifier </code>
 * contains the message's unique identifier.
 */

public class POP3MessageInfo {
    public var number: Int64
    public var size: Int64
    public var identifier: String

    /**
     * Creates a POP3MessageInfo instance with <code>number</code> and <code> size </code> set to 0, and <code>identifier</code> set to null.
     */
    public init() {
        this(0, None, 0)
    }

    /**
     * Creates a POP3MessageInfo instance with <code>number</code> set to <code> num </code>, <code> size </code> set to <code> octets </code>, and
     * <code>identifier</code> set to null.
     *
     * @param num    the number
     * @param octets the size
     */
    public init(num: Int64, octets: Int64) {
        this(num, None, octets)
    }

    /**
     * Creates a POP3MessageInfo instance with <code>number</code> set to <code> num </code>, <code> size </code> undefined, and <code>identifier</code> set to
     * <code>uid</code>.
     *
     * @param num the number
     * @param uid the UID
     */
    public init(num: Int64, uid: ?String) {
        this(num, uid, -1)
    }

    private init(num: Int64, uid: ?String, size: Int64) {
        this.number = num
        this.size = size
        this.identifier = uid.getOrThrow()
    }

    /**
     * @since 3.6
     */
    public func toString(): String {
        return "Number: " + number.toString() + ". Size: " + size.toString() + ". Id: " + identifier
    }
}