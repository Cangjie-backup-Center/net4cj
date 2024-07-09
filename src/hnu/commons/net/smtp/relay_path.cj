package  hnu.commons.net.smtp

public class RelayPath {
    private let path = ArrayList<String>()
    private let emailAddress: String

    public RelayPath(emailAddress: String) {
        this.emailAddress = emailAddress
    }

    public func addRelay(hostname: String) {
        this.path.append(hostname)
    }

    public func toString(): String {
        var buffer = StringBuilder()
        buffer.append('<')
        var hosts = this.path.iterator()
        match (hosts.next()) {
            case Some(val) => 
                buffer.append('@')
                buffer.append(val)
                while (true) {
                    match (hosts.next()) {
                        case Some(val) => 
                            buffer.append(",@")
                            buffer.append(val)
                        case None => break
                    }
                }
            buffer.append(':')
            case None => 0 // do nothing
        }

        buffer.append(this.emailAddress)
        buffer.append('>')
        return buffer.toString()
    }
}
