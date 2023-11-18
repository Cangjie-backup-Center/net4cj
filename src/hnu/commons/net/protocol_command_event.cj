package hnu.commons.net

import hnu.commons.net.util.EventObject

public class ProtocolCommandEvent <: EventObject {
    private let _replyCode: Int64
    private let _isCommand: Bool
    private let _message: ?String
    private let _command: ?String

    public init(source: Object, replyCode: Int64, message: ?String) {
        super(source)
        this._replyCode = replyCode
        this._message = message
        this._isCommand = false
        this._command = None
    }

    public init(source: Object, command: ?String, message: ?String) {
        super(source)
        this._replyCode = 0
        this._message = message
        this._isCommand = true
        this._command = command
    }

    public prop message: String {
        get() {
            _message ?? ""
        }
    }

    public prop command: String {
        get() {
            _command ?? ""
        }
    }

    public prop isCommand: Bool {
        get() {
            _isCommand
        }
    }

    public prop isReply: Bool {
        get() {
            !_isCommand
        }
    }

    public prop replyCode: Int64 {
        get() {
            _replyCode
        }
    }
}
