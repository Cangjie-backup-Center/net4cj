package hnu.commons.net.finger

from std import io.InputStream
from std import io.OutputStream
from std import io.StringWriter
from std import io.StringReader
from std import io.BufferedOutputStream
from std import io.BufferedInputStream

import hnu.commons.net.SocketClient

/**
 * finger客户端
 * 用于查询远程系统上的用户信息，
 * 如用户名、全名、电话号码、邮件地址、当前项目和一些其他信息
 */
public open class FingerClient <: SocketClient {
    /** 默认端口 */
    public static let DEFAULT_PORT: Int64 = 79
    /** 结束标志 */
    private static let LONG_FLAG: String = "/W "
    /** 缓冲 */
    private let buffer = Array<Byte>(1024, item: 0)

    /**
     * 无参构造，设置默认端口为79
     * @todo
     */
    public FingerClient() {
        this._defaultPort_ = 79
    }

    /**
     * 查询远程用户信息
     * @param longOutput 是否显示长信息
     * @param username   用户名
     * @return 返回查询到的信息
     * @todo 关闭远程输入流
     */
    public func query(longOutput: Bool, username: String) :String{
        var result: StringBuilder  = StringBuilder(this.buffer.size);
        var input = BufferedInputStream(this.getInputStream(longOutput, username))
        var var6 :Exception

        try {
            while(true) {
                var read: Int64 = input.read(this.buffer)
                if (read <= 0) {
                    return result.toString()
                }

                result.append(this.buffer, 0, read);
            }
            return result.toString()
        } catch (var15: Exception) {
            var6 = var15;
            throw var15;
        } finally {
            // input.close();
        }
    }

    /**
     * 查询远程用户信息
     * @param longOutput 是否显示长信息
     */
    public func query(longOutput: Bool): String{
        return this.query(longOutput, "");
    }
    /**
     * 获取远程机器输入流
     * @param longOutput 是否显示长信息
     * @param username   用户名
     * @return 返回目标输入流
     */
    public func getInputStream(longOutput: Bool, username: String): InputStream{
        return this.getInputStream(longOutput, username, "");
    }

    /**
     * 获取远程机器输入流
     * @param longOutput 是否显示长信息
     * @param username   用户名
     * @param encoding   编码
     * @return 返回目标输入流
     */
    public func getInputStream(longOutput: Bool, username: String, encoding: String): InputStream{
        var buffer: StringBuilder = StringBuilder(64)
        if (longOutput) {
            buffer.append("/W ")
        }

        buffer.append(username)
        buffer.append("\r\n")
        var encodedQuery = buffer.toString().toArray()
        var output = BufferedOutputStream(this._output_, 1024)
        output.write(encodedQuery);
        output.flush();
        return this._input_
    }

    /**
     * 获取远程机器输入流
     * @param longOutput 是否显示长信息
     * @return 返回目标输入流
     */
    public func getInputStream(longOutput: Bool): InputStream{
        return this.getInputStream(longOutput, "");
    }

}