package hnu.commons.net.daytime

from std import socket.* 

import hnu.commons.net.DatagramSocketClient

public class DaytimeUDPClient <: DatagramSocketClient {
    /** 默认端口 */
    public static var DEFAULT_PORT: UInt16 = 13

    private let dummyData = Array<Byte>(1, item: 0)

    /** 接收日期不多于256个字节 */
    private let timeData = Array<Byte>(256, item: 0)

    private let timeData_char = Array<Char>(256, item:' ')

    public func getTime(host: String): String{
        return getTime(host, DEFAULT_PORT)       
    }

    /** 
    从指定的服务器和端口检索时间字符串并返回；
    host：服务器的地址；
    port：服务的端口；
    return：时间字符串。
    */
    public func getTime(host: String, port: UInt16): String{
        /** 向指定地址和端口发送请求，并接受数据 */
        checkOpen().getOrThrow().sendTo(SocketAddress(host,port),dummyData)
        checkOpen().getOrThrow().receiveFrom(timeData)

        let len: Int64 = timeData.size
        for(i in 0..len){
            timeData_char[len] = Char(timeData[len])
        }
        return String(timeData_char)
    }
}


