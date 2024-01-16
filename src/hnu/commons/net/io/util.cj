package hnu.commons.net.io

from std import io.IOException
from std import io.InputStream
from std import io.OutputStream
from std import socket.StreamingSocket

/**
 * Closes the socket quietly, catching rather than throwing IOException. Intended for use from finally blocks.
 *
 * @param socket the socket to close, may be {@code None}
 */
public func closeQuietly(socket: ?StreamingSocket) {
    if (let Some(s) <- socket) {
        try {
            s.close()
        } catch (e: IOException) {
            // Ignored
        }
    }
}

/**
 * Closes the object quietly, catching rather than throwing IOException. Intended for use from finally blocks.
 *
 * @param res the object to close, may be {@code None}
 */
public func closeQuietly(res: ?Resource) {
    if (let Some(r) <- res) {
        try {
            r.close()
        } catch (e: IOException) {
            // Ignored
        }
    }
}

public let DEFAULT_COPY_BUFFER_SIZE = 1024

/**
     * Copies the contents of an InputStream to an OutputStream using a copy buffer of a given size and notifies the provided CopyStreamListener of the progress
     * of the copy operation by calling its bytesTransferred(long, int) method after each write to the destination. If you wish to notify more than one listener
     * you should use a CopyStreamAdapter as the listener and register the additional listeners with the CopyStreamAdapter.
     * <p>
     * The contents of the InputStream are read until the end of the stream is reached, but neither the source nor the destination are closed. You must do this
     * yourself outside the method call. The number of bytes read/written is returned.
     *
     * @param source     The source InputStream.
     * @param dest       The destination OutputStream.
     * @param bufferSize The number of bytes to buffer during the copy. A zero or negative value means to use {@link #DEFAULT_COPY_BUFFER_SIZE}.
     * @param streamSize The number of bytes in the stream being copied. Should be set to CopyStreamEvent.UNKNOWN_STREAM_SIZE if unknown. Not currently used
     *                   (though it is passed to {@link CopyStreamListener#bytesTransferred(long, int, long)}
     * @param listener   The CopyStreamListener to notify of progress. If this parameter is null, notification is not attempted.
     * @param flush      Whether to flush the output stream after every write. This is necessary for interactive sessions that rely on buffered streams. If you
     *                   don't flush, the data will stay in the stream buffer.
     * @return number of bytes read/written
     */
public func copyStream(
    source: InputStream,
    dest: OutputStream,
    bufferSize: Int64,
    streamSize: Int64,
    listener: ?CopyStreamListener,
    flush: Bool
): Int64 {
    var total: Int64 = 0

    let buffer = Array<Byte>(
        if (bufferSize > 0) {
            bufferSize
        } else {
            DEFAULT_COPY_BUFFER_SIZE
        },
        item: 0
    )
    var len = source.read(buffer)
    while (len > 0) {
        dest.write(buffer[0..len])
        if (flush) {
            dest.flush()
        }
        total += len
        if (let Some(listener) <- listener) {
            listener.bytesTransferred(total, len, streamSize)
        }

        len = source.read(buffer)
    }
    return total
}
