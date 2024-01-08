package hnu.commons.net.time

from std import socket.* 

import hnu.commons.net.DatagramSocketClient

public class TimeUDPClient <: DatagramSocketClient {
    /** 默认端口 */
    public static var DEFAULT_PORT: UInt16 = 37
    
    /** 1900年1月1日00:00到1970年1月31日00:00之间的秒数 */
    public static let SECONDS_1900_TO_1970: UInt64 = 2208988800

    private let dummyData = Array<Byte>(1, item: 0)
    
    private let timeData = Array<Byte>(4, item: 0)

    /** 服务器检索时间，并返回包含转换为本地时间 */
    public func getDate(host: String): UInt64{
        return (getTime(host, DEFAULT_PORT) - SECONDS_1900_TO_1970) * 1000      
    }

    public func getDate(host: String, port: UInt16): UInt64{
        return (getTime(host, port) - SECONDS_1900_TO_1970) * 1000      
    }

    public func getTime(host: String): UInt64{
        return getTime(host, DEFAULT_PORT)       
    }

    /** 从服务器检索时间并返回自1900年1月1日00:00以来的秒数 */
    public func getTime(host: String, port: UInt16): UInt64{
        /** 向指定地址和端口发送请求，并接受数据 */
        checkOpen().getOrThrow().sendTo(SocketAddress(host, port), dummyData)
        checkOpen().getOrThrow().receiveFrom(timeData)
        
        /** 将Array<Byte>中存储的时间转换成无符号整数 */
        var time: UInt64 = 0
        time |= (UInt64(timeData[0])) << 24
        time |= (UInt64(timeData[1])) << 16
        time |= (UInt64(timeData[2])) << 8
        time |= UInt64(timeData[3])
        return time
    }
}


