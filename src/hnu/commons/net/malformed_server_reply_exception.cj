package hnu.commons.net

public class MalformedServerReplyException <: Exception {
    public init() {
    }

    public init(message: String) {
        super(message)
    }
}
