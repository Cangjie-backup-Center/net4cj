package hnu.commons.net.nntp

from std import io.InputStream

class ReplyIterator<T> <: Iterable<String> & Iterator<String> where T <: InputStream {
    private let input: DotTerminatedMessageReader<T>

    init(input: DotTerminatedMessageReader<T>) {
        this.input = input
    }

    public func iterator(): Iterator<String> {
        return this
    }

    public func next(): Option<String> {
        return input.readln()
    }
}
