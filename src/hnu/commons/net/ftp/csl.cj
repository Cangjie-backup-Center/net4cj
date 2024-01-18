package hnu.commons.net.ftp;

from std import time.Duration;
from std import time.*;
from std import socket.SocketTimeoutException;
from std import io.IOException;
import hnu.commons.net.io.CopyStreamListener;
import hnu.commons.net.io.CopyStreamEvent;

public class CSL <: CopyStreamListener {

    private let parent : FTPClient;
    private let idleMillis: Int64;
    private let current_read_TimeoutMillis : Int64;
    private let current_write_TimeoutMillis : Int64;

    //当前时间与 1970 年 1 月 1 日午夜 UTC（协调世界时）之间的差异，以毫秒为单位
    private var lastIdleTimeMillis : Int64= Duration.since(DateTime.UnixEpoch).toMilliseconds(); 
    private var notAcked :Int32;
    private var acksAcked :Int32;
    private var ioErrors : Int32;


    //主构造函数
    CSL(parent : FTPClient, idleDuration : Duration, maxWaitDuration : Duration){
        this.idleMillis = idleDuration.toMilliseconds();
        this.parent = parent;
        this.current_write_TimeoutMillis = parent.writeTimeout.getOrThrow().toMilliseconds();
        this.current_read_TimeoutMillis = parent.readTimeout.getOrThrow().toMilliseconds();
        parent.writeTimeout=maxWaitDuration;
        parent.readTimeout=maxWaitDuration;

        notAcked=0;
        acksAcked=0;
        ioErrors=0;
    }


    public override func bytesTransferred(event : CopyStreamEvent) : Unit {
        bytesTransferred(event.getTotalBytesTransferred(), event.getBytesTransferred(), event.getStreamSize());
    }

   
    public override func bytesTransferred(totalBytesTransferred : Int64, bytesTransferred : Int64, streamSize : Int64) : Unit {
        
        let nowMillis : Int64= Duration.since(DateTime.UnixEpoch).toMilliseconds();

        if (nowMillis - lastIdleTimeMillis > idleMillis) {
            try {
                parent.__noop();
                acksAcked++;
            } catch (e : SocketTimeoutException) {
                notAcked++;
            } catch (e : IOException) {
                ioErrors++;
                // Ignored
            }
            lastIdleTimeMillis = nowMillis;
        }
    }

    func cleanUp() : Array<Int32>{
        let remain : Int32 = notAcked;
        try {
            while (notAcked > 0) {
                parent.getReply(); // we do want to see these
                notAcked--; // only decrement if actually received
            }
        } catch (e : SocketTimeoutException) { // NET-584
            // ignored
        } finally {
            parent.writeTimeout=Duration.millisecond * current_write_TimeoutMillis;
            parent.readTimeout=Duration.millisecond * current_read_TimeoutMillis;
        }

        var debug_counts : Array<Int32> =[acksAcked, remain, notAcked, ioErrors];
        return debug_counts ;// debug counts
    }
}