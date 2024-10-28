package commonsNet.io

import std.collection.ArrayList

/**
 * 当调用CopyStreamAdapter的任何一个bytesTransfered（）方法时，CopyStreamAdapter将转发给监听器列表。
 *
 * 其目的是便于将util中的静态copyStream（）方法之一执行的复制操作的进度通知给多个侦听器。
 *
 * @see CopyStreamListener
 */
public class CopyStreamAdapter <: CopyStreamListener {
    private let internalListeners = ArrayList<CopyStreamListener>()

    /**
     * 注册CopyStreamListener以监听事件
     *
     * @param listener 注册的CopyStreamlistener
     */
    public func addCopyStreamListener(listener: CopyStreamListener) {
        internalListeners.append(listener)
    }

    /**
     * 从流中复制字节块后调用此方法。
     *
     * 它在一个字节块之后被调用，以通知侦听器传输。CopyStreamAdapater将根据参数将该事件转发给其所有注册的侦听器。
     *
     * @param totalBytesTransferred 复制操作迄今为止传输的总字节数
     * @param bytesTransferred      最近一次写入所复制的字节数。
     * @param streamSize            正在复制的流中的字节数。如果大小未知，则输入UNKNOWN_STREAM_SIZE。
     */
    public override func bytesTransferred(totalBytesTransferred: Int64, bytesTransferred: Int64, streamSize: Int64) {
        for (listener in internalListeners) {
            listener.bytesTransferred(
                totalBytesTransferred,
                bytesTransferred,
                streamSize
            )
        }
    }

    /**
     * 注销CopyStreamListener。虽然此方法不同步，但它是以线程安全的方式实现的。
     *
     * @param listener 注销CopyStreamlistener 
     */
    public func removeCopyStreamListener(listener: CopyStreamListener) {
        internalListeners.removeIf {
            l => refEq(l, listener)
        }
    }
}
