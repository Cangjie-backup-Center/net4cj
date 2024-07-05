package hnu.commons.net.pop3

/**
 * POP3MessageInfo用于返回有关存储在POP3服务器上的邮件的信息。根据返回的信息，它的字段用于表示略有不同的内容。
 * 
 * 作为对状态命令的响应，number 包含邮箱中的邮件数，size 以字节为单位包含邮箱大小，且identifier为None
 * 
 * 对于消息列表的响应，number 包含消息编号，size 以字节为单位包含消息大小，且identifier为None
 * 
 * 在响应唯一标识符列表时，number 包含消息编号，size 未定义，而identifier则包含消息的唯一标识符
 */

public class POP3MessageInfo {
    public var number: Int64
    public var size: Int64
    public var identifier: ?String

    /**
     * 创建一个POP3MessageInfo实例，其中number和size设置为0，identifier设为None
     */
    public init() {
        this(0, None, 0)
    }

    /**
     * 创建一个POP3MessageInfo实例，其中number和size设置为传入的num、octets
     * identifier设为None
     *
     * @param num    数量
     * @param octets 大小
     */
    public init(num: Int64, octets: Int64) {
        this(num, None, octets)
    }

    /**
     * 创建一个POP3MessageInfo实例，其中number和 identifier设置为传入的num、uid，而size为-1
     *
     * @param num  数量
     * @param uid  为UID
     */
    public init(num: Int64, uid: ?String) {
        this(num, uid, -1)
    }

    private init(num: Int64, uid: ?String, size: Int64) {
        this.number = num
        this.size = size
        this.identifier = uid
    }

    public func toString(): String {
        return "Number: " + number.toString() + ". Size: " + size.toString() + ". Id: " + identifier.getOrThrow()
    }
}