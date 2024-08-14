package hnu.commons.net.tftp

/**
 * 用于表示在创建TFTP数据包时发生错误的异常类。
 */
public class TFTPPacketException <: Exception {
    /**用于版本控制序列化。*/
    private static let serialVersionUID: Int64 = -8114699256840851439;

    /**
     * 构造一个默认的 TFTPPacketException 实例，默认异常信息为空。
     */
    public init() {}

    /**
     * 根据异常信息构造一个 TFTPPacketException 实例。
     * @param message 异常信息
     */
    public init(message: String) {
        super(message)
    }
}
