package hnu.commons.net.time

from std import io.BufferedInputStream

import hnu.commons.net.SocketClient

public class DaytimeTCPClient <: SocketClient {
    /** 默认端口 */
    public static var DEFAULT_PORT: UInt16 = 37

    /** 1900年1月1日00:00到1970年1月31日00:00之间的秒数 */
    public static let SECONDS_1900_TO_1970: UInt64 = 2208988800

    private let buffer_byte = Array<Byte>(4, item: 0x00)

    public DaytimeTCPClient(port: UInt16){
        DaytimeTCPClient.DEFAULT_PORT = port
    }

    /** 服务器检索时间，并返回包含转换为本地时间 */
    public func getDate(): UInt64{
        return (getTime() - SECONDS_1900_TO_1970) * 1000     
    }

    /** 从服务器检索时间并返回自1900年1月1日00:00以来的秒数 */
    public func getTime(): UInt64{
        let input = BufferedInputStream(_socket_.getOrThrow())
        input.read(buffer_byte)  

        /** 将Array<Byte>中存储的时间转换成无符号整数 */
        var time: UInt64 = 0
        time |= (UInt64(buffer_byte[0])) << 24
        time |= (UInt64(buffer_byte[1])) << 16
        time |= (UInt64(buffer_byte[2])) << 8
        time |= UInt64(buffer_byte[3])
        return time
    }
}



