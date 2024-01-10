package hnu.commons.net.util

from std import io.IOException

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
