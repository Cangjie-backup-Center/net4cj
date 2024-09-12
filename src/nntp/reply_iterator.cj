package commonsNet.nntp

import std.io.InputStream
import commonsNet.io.DotTerminatedMessageReader

class ReplyIterator<T> <: Iterator<String> where T <: InputStream {
    private let input: DotTerminatedMessageReader<T>

    init(input: DotTerminatedMessageReader<T>) {
        this.input = input
    }

    public func next(): Option<String> {
        return input.readln()
    }
}
