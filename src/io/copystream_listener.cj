package commonsNet.io

/**
 * CopyStreamListener类可以接受CopyStreamEvents来跟踪流复制操作的进度。
 * 然而，出于性能原因，目前NetComponents中没有这样使用它。而是直接调用bytesTransfered（long，int）方法，而不是将事件传递给bytesTransferred（CopyStreamEvent），从而节省了CopyStreamEvent实例的创建。
 *
 *
 * @see CopyStreamEvent
 * @see CopyStreamAdapter
 */
public abstract class CopyStreamListener {
    /**
     * CopyStreamEvent源在从流中复制字节块后调用此方法。CopyStreamEvent将包含到目前为止传输的总字节数和上次写入时传输的字节数。
     *
     * @param event 复制字节块时引发的CopyStreamEvent。
     */
    public func bytesTransferred(event: CopyStreamEvent): Unit

    /**
     * 此方法不是JavaBeans模型的一部分，由communs.io.Util类中的静态方法使用，以提高效率。它被调用在一个字节块之后，通知监听器传输。
     *
     * @param totalBytesTransferred 到目前为止，复制操作传输的字节总数。
     * @param bytesTransferred      最近一次写入所复制的字节数。
     * @param streamSize            正在复制的流中的字节数。这可能等于CopyStreamEvent。如果大小未知，则输入UNKNOWN_STREAM_SIZE。
     */
    public func bytesTransferred(totalBytesTransferred: Int64, bytesTransferred: Int64, streamSize: Int64): Unit
}
