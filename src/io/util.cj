package commonsNet.io

import std.io.IOException
import std.io.InputStream
import std.io.OutputStream
import std.net.StreamingSocket

/**
 * 关闭对象块。
 *
 * @param res 要关闭的对象
 */
public func closeQuietly<T>(res: ?T) where T <: Resource {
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
     * 使用给定大小的复制缓冲区将InputStream的内容复制到OutputStream，并在每次写入目标后通过调用其bytesTransfered（long，int）方法通知提供的CopyStreamListener复制操作的进度。
     * 如果希望通知多个侦听器，则应使用CopyStreamAdapter作为侦听器，并向CopyStreamAdapter注册其他侦听器。
     * <p>
     * InputStream的内容会被读取，直到到达流的末尾，但源和目标都不会关闭。您必须在方法调用之外自己完成此操作。返回读取/写入的字节数。
     *
     * @param source     源InputStream。
     * @param dest       目标OutputStream。
     * @param bufferSize 复制期间要缓冲的字节数。零值或负值表示使用DEFAULT_COPY_BUFFER_SIZE。
     * @param streamSize 正在复制的流中的字节数。
     * @param listener   CopyStreamListener用于通知进度。如果此参数为空，则不尝试通知。
     * @param flush      是否在每次写入后刷新输出流。这对于依赖缓冲流的交互式会话是必要的。如果不刷新，数据将保留在流缓冲区中。
     * @return 读/写字节数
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
        repeat: 0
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
