package hnu.commons.net

import hnu.commons.net.util.ListenerList

public class ProtocolCommandSupport {
    private let listeners: ListenerList
    private let source: Object

    public init(source: Object) {
        this.source = source
        this.listeners = ListenerList()
    }

    public prop listenerCount: Int64 {
        get() {
            return this.listeners.listenerCount
        }
    }

    public func addProtocolCommandListener(listener: ProtocolCommandListener) {
        this.listeners.addListener(listener)
    }

    public func removeProtocolCommandListener(listener: ProtocolCommandListener) {
        this.listeners.removeListener(listener)
    }

    public func fireCommandSent(command: String, message: String) {
        let event = ProtocolCommandEvent(source, command, message)

        for (listener in this.listeners) {
            let l = listener as ProtocolCommandListener
            l.getOrThrow().protocolCommandSent(event)
        }
    }

    public func fireReplyReceived(replyCode: Int64, message: String) {
        let event = ProtocolCommandEvent(source, replyCode, message)

        for (listener in this.listeners) {
            let l = listener as ProtocolCommandListener
            l.getOrThrow().protocolReplyReceived(event)
        }
    }
}
