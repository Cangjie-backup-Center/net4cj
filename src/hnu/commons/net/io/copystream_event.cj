package hnu.commons.net.io

import hnu.commons.net.util.EventObject

//在流复制操作执行的每次写入之后，都会触发CopyStreamEvent。
//存储写入传输的字节数、触发事件以及到目前为止由复制操作传输的字节总数。
public class CopyStreamEvent <: EventObject {

    // private static let serialVersionUID  : Int64= -964927635655051867;

    /**
     * Constant used to indicate the stream size is unknown.
     */
    public static let UNKNOWN_STREAM_SIZE: Int64 = -1;

    private let bytesTransferred: Int64
    private let totalBytesTransferred: Int64
    private let streamSize: Int64

    /**
     * Creates a new CopyStreamEvent instance.
     *
     * @param source                The source of the event.
     * @param totalBytesTransferred The total number of bytes transferred so far during a copy operation.
     * @param bytesTransferred      The number of bytes transferred during the write that triggered the CopyStreamEvent.
     * @param streamSize            The number of bytes in the stream being copied. This may be set to <code>UNKNOWN_STREAM_SIZE</code> if the size is unknown.
     */
    public CopyStreamEvent(source: Object, totalBytesTransferred: Int64, bytesTransferred: Int64, streamSize: Int64) {
        super(source);
        this.bytesTransferred = bytesTransferred
        this.totalBytesTransferred = totalBytesTransferred
        this.streamSize = streamSize
    }

    /**
     * Returns the number of bytes transferred by the write that triggered the event.
     *
     * @return The number of bytes transferred by the write that triggered the vent.
     */
    public func getBytesTransferred(): Int64 {
        return bytesTransferred;
    }

    /**
     * Returns the size of the stream being copied. This may be set to <code>UNKNOWN_STREAM_SIZE</code> if the size is unknown.
     *
     * @return The size of the stream being copied.
     */
    public func getStreamSize(): Int64 {
        return streamSize;
    }

    /**
     * Returns the total number of bytes transferred so far by the copy operation.
     *
     * @return The total number of bytes transferred so far by the copy operation.
     */
    public func getTotalBytesTransferred(): Int64 {
        return totalBytesTransferred;
    }

    //源代码为getClass().getName() + "[source=" + source + ", total=" + totalBytesTransferred + ", bytes=" + bytesTransferred + ", size=" + streamSize + "]";
    //继承需要覆盖 getClass().getName() 为子类的名字
    public func toString(): String {
        let s = match (source) {
            case source: ToString => source.toString()
            case _ => "[Object]"
        }
        return "CopyStreamEvent" + "[source=" + s + ", total=" + totalBytesTransferred.toString() + ", bytes=" +
            bytesTransferred.toString() + ", size=" + streamSize.toString() + "]";
    }
}
