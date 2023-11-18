package hnu.commons.net.util

from std import collection.ArrayList

public interface EventListener{
}

public open class EventObject {
    private let _source: Object

    public init(source: Object) {
        this._source = source
    }

    public prop source: Object {
        get() {
            return this._source
        }
    }
}

public class ListenerList <: Iterable<EventListener> {
    private let listeners: ArrayList<EventListener>

    public init() {
        this.listeners = ArrayList()
    }

    public prop listenerCount: Int64 {
        get() {
            return this.listeners.size
        }
    }

    public override func iterator() {
        return this.listeners.iterator()
    }

    public func addListener(listener: EventListener) {
        this.listeners.append(listener)
    }

    public func removeListener(listener: EventListener) {
        // TODO remove listener
        this.listeners.removeIf({l => false})
    }
}
