package hnu.commons.net

import hnu.commons.net.util.EventListener

public abstract class ProtocolCommandListener <: EventListener {
    /**
     * This method is invoked by a ProtocolCommandEvent source after sending a protocol command to a server.
     *
     * @param event The ProtocolCommandEvent fired.
     */
    public func protocolCommandSent(event: ProtocolCommandEvent): Unit

    /**
     * This method is invoked by a ProtocolCommandEvent source after receiving a reply from a server.
     *
     * @param event The ProtocolCommandEvent fired.
     */
    public func protocolReplyReceived(event: ProtocolCommandEvent): Unit
}
