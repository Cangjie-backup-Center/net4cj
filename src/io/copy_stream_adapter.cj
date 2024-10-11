package commonsNet.io

import std.collection.ArrayList

/**
 * 当调用CopyStreamAdapter的任何一个bytesTransfered（）方法时，CopyStreamAdapter将把CopyStreamEvents中继到侦听器列表。
 * 其目的是便于将communs.io.Util中的静态copyStream（）方法之一执行的复制操作的进度通知给多个侦听器。
 * 出于性能原因，静态copyStream（）方法调用CopyStreamListener的bytesTransfered（long，int），也因为这些方法是静态的，无法注册多个监听器。
 *
 *
 * @see CopyStreamEvent
 * @see CopyStreamListener
 * @see Util
 */
public class CopyStreamAdapter <: CopyStreamListener {
    private let internalListeners = ArrayList<CopyStreamListener>()

    /**
     * 注册CopyStreamListener以接收CopyStreamEvents。虽然此方法未声明为同步，但它是在线程安全的环境中实现的方式。
     *
     * @param listener 注册的CopyStreamlistener
     */
    public func addCopyStreamListener(listener: CopyStreamListener) {
        internalListeners.append(listener)
    }

    /**
     * CopyStreamEvent源在从流中复制字节块后调用此方法。
     * CopyStreamEvent将包含到目前为止传输的总字节数和上次写入时传输的字节数。CopyStreamAdapater将把事件转发给所有注册的侦听器，并将自己列为偶数的来源
     *
     * @param event 复制字节块时引发的CopyStreamEvent
     */
    public override func bytesTransferred(event: CopyStreamEvent) {
        for (listener in internalListeners) {
            listener.bytesTransferred(event)
        }
    }

    /**
     * 此方法不是JavaBeans模型的一部分，由communs.io.Util类中的静态方法使用，以提高效率。
     * 它在一个字节块之后被调用，以通知侦听器传输。CopyStreamAdapater将根据参数创建一个CopyStreamEvent，并将该事件转发给其所有注册的侦听器，将其自身列为事件的源。
     *
     * @param totalBytesTransferred 复制操作迄今为止传输的总字节数
     * @param bytesTransferred      最近一次写入所复制的字节数。
     * @param streamSize            正在复制的流中的字节数。这可能等于CopyStreamEvent。如果大小未知，则输入UNKNOWN_STREAM_SIZE。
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
