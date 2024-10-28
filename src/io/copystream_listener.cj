package commonsNet.io

/**
 * CopyStreamListener类可以监听流复制操作的进度。
 *
 * @see CopyStreamAdapter
 */
public abstract class CopyStreamListener {
    /**
     * 用于指示流大小的常数未知。
     */
    public static let UNKNOWN_STREAM_SIZE: Int64 = -1;

    /**
     * 在从流中复制字节块后调用此方法。它在一个字节块之后被调用，通知监听器传输。
     *
     * @param totalBytesTransferred 到目前为止，复制操作传输的字节总数。
     * @param bytesTransferred      最近一次写入所复制的字节数。
     * @param streamSize            正在复制的流中的字节数。如果大小未知，则输入UNKNOWN_STREAM_SIZE。
     */
    public func bytesTransferred(totalBytesTransferred: Int64, bytesTransferred: Int64, streamSize: Int64): Unit
}
