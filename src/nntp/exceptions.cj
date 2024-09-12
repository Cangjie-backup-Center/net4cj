package commonsNet.nntp


public class NNTPConnectionClosedException <: Exception {
    public init() {}

    public init(message: String) {
        super(message)
    }
}