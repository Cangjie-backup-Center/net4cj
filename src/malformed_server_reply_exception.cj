package commonsNet


/**
 * 表示无法正确解析服务器响应内容的异常类。
 */
public class MalformedServerReplyException <: Exception {
    public init() {
    }

    public init(message: String) {
        super(message)
    }
}
