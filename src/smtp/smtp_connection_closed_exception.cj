package commonsNet.smtp

public class SMTPConnectionClosedException <: Exception {
    
    public init() {
    }

    public SMTPConnectionClosedException(message: String) {
        super(message)
    }
}
