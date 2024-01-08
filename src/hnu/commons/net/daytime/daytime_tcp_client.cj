package hnu.commons.net.daytime

from std import core.StringBuilder
from std import io.InputStream
from std import io.BufferedInputStream
from std import io.StringReader

import hnu.commons.net.SocketClient

public class DaytimeTCPClient <: SocketClient {
    /** 默认端口 */
    public static var DEFAULT_PORT: UInt16 = 13

    /** 接收日期不多于64个字符，接收数据时使用的临时缓冲区 */
    private let buffer_byte = Array<Byte>(64, item: 0x00)

    private let buffer_char = Array<Char>(64, item: ' ')

    /** 
    * 默认的DaytimeTCPClient构造函数
    */
    public DaytimeTCPClient(port: UInt16){
        DaytimeTCPClient.DEFAULT_PORT = port
    }

    /** 
    * 从服务器检索时间字符串并返回
    */
    public func getTime(): String{
        var read: Int64

        /** 通过 Array<Char> 创建一个 StringBuilder 对象 */
        let result = StringBuilder(buffer_char)
        
        let reader = BufferedInputStream(_socket_.getOrThrow())   

        while (true) {
            /** 从绑定的输入流读出数据到 Array<Byte> 中，返回读取字节数 */
            read = reader.read(buffer_byte)
            if (read <= 0) {
                break
            }

            /**  Array<Byte> 转换成 Array<Char> */
            for(i in 0..read){
                buffer_char[i] = Char(buffer_byte[i])
            }  
            result.append(buffer_char)
        }

        return result.toString()       

    }
}



