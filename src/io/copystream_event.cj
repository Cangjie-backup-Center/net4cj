package commonsNet.io


//在流复制操作执行的每次写入之后，都会触发CopyStreamEvent。
//存储写入传输的字节数、触发事件以及到目前为止由复制操作传输的字节总数。
public class CopyStreamEvent  {
    /**
     * 用于指示流大小的常数未知。
     */
    public static let UNKNOWN_STREAM_SIZE: Int64 = -1;

    private let bytesTransferred: Int64
    private let totalBytesTransferred: Int64
    private let streamSize: Int64

    /**
     * 创建新的CopyStreamEvent实例。
     *
     * @param totalBytesTransferred 在复制操作期间到目前为止传输的字节总数。
     * @param bytesTransferred      在触发CopyStreamEvent的写入过程中传输的字节数。
     * @param streamSize            正在复制的流中的字节数。如果大小未知，则可以将其设置为UNKNOWN_STREAM_SIZE。
     */
    public CopyStreamEvent( totalBytesTransferred: Int64, bytesTransferred: Int64, streamSize: Int64) {

        this.bytesTransferred = bytesTransferred
        this.totalBytesTransferred = totalBytesTransferred
        this.streamSize = streamSize
    }

    /**
     * 返回触发事件的写入所传输的字节数。
     *
     * @return 触发事件的写入所传输的字节数。
     */
    public func getBytesTransferred(): Int64 {
        return bytesTransferred;
    }

    /**
     * 返回正在复制的流的大小。如果大小未知，则可以将其设置为UNKNOWN_STREAM_SIZE。
     *
     * @return 正在复制的流的大小。
     */
    public func getStreamSize(): Int64 {
        return streamSize;
    }

    /**
     * 返回复制操作迄今为止传输的字节总数。
     *
     * @return 复制操作传输的字节总数。
     */
    public func getTotalBytesTransferred(): Int64 {
        return totalBytesTransferred;
    }

    //源代码为getClass().getName() + "[source=" + source + ", total=" + totalBytesTransferred + ", bytes=" + bytesTransferred + ", size=" + streamSize + "]";
    //继承需要覆盖 getClass().getName() 为子类的名字
    public func toString(): String {

        return "CopyStreamEvent[total=" + totalBytesTransferred.toString() + ", bytes=" +
            bytesTransferred.toString() + ", size=" + streamSize.toString() + "]";
    }
}
