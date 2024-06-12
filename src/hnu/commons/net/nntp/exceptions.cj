package hnu.commons.net.nntp


public class NNTPConnectionClosedException <: Exception {
    public init() {}

    public init(message: String) {
        super(message)
    }
}