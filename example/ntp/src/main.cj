package ntp

import commonsNet.ntp.*
import std.time.*

main(): Int64 {
    var ntpclient: NTPUDPClient = NTPUDPClient()
    var time: TimeInfo = ntpclient.getTime("ntp.aliyun.com")
    var returntime:DateTime=DateTime.fromUnixTimeStamp(Duration.millisecond * time.getReturnTime())
    println(returntime)

    //计算偏移和延迟的时间
    time.computeDetails()
    //获取调整本地时钟以匹配远程时钟所需的时钟偏移量
    var offset_time: Int64 = time.getOffset()
    println("offset_time="+offset_time.toString())
    //获取往返时间延迟
    var delay_time: Int64 = time.getDelay()
    println("delay_time="+delay_time.toString())
    //断开连接
    ntpclient.close()
    return 0
}