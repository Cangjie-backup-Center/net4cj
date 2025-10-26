package commonsNet.finger

import std.io.InputStream
import std.io.OutputStream
import std.io.StringWriter
import std.io.StringReader
import std.io.BufferedOutputStream
import std.io.BufferedInputStream
import std.io.ByteBuffer
import std.net.SocketException
import commonsNet.SocketClient


/**
 * finger客户端
 *
 * 用于查询远程系统上的用户信息，
 * 如用户名、全名、电话号码、邮件地址、当前项目和一些其他信息
 */
public open class FingerClient <: SocketClient {
    /** 默认端口 */
    public static let DEFAULT_PORT: UInt16 = 79
    /** 结束标志 */
    private static let LONG_FLAG: String = "/W "
    /** 缓冲 */
    private let buffer = Array<Byte>(1024, repeat: 0)

    /**
     * 无参构造，设置默认端口为 DEFAULT_PORT
     * @todo
     */
    public FingerClient() {
        this._defaultPort_ = DEFAULT_PORT
    }

    /**
     * 查询远程用户信息
     *
     * @param longOutput 是否显示长信息
     * @param username   用户名
     * @return 返回查询到的信息
     * @todo 关闭远程输入流
     */
    public func query(longOutput: Bool, username: String): String {
        let result = ByteBuffer(buffer.size)

        try (socket = this.getInputStream(longOutput, username)) {
            var read = socket.read(this.buffer)
            if (read > 0) {
                result.write(buffer[0..read])
            }
            
            while (read > 0) {
                try {
                    read = socket.read(this.buffer)
                    if (read > 0) {
                        result.write(buffer[0..read])
                    }
                } catch (e: SocketException) {
                    if (e.message.contains("Connection reset")) {
                        break 
                    } else {
                        throw e
                    }
                }
            }
        }

        return String.fromUtf8(result.bytes())
    }

    /**
     * 查询远程用户信息
     *
     * @param longOutput 是否显示长信息
     */
    public func query(longOutput: Bool): String {
        return this.query(longOutput, "");
    }
    /**
     * 获取远程机器输入流
     *
     * @param longOutput 是否显示长信息
     * @param username   用户名
     * @return 返回目标输入流
     */
    public func getInputStream(longOutput: Bool, username: String) {
        return this.getInputStream(longOutput, username, "")
    }

    /**
     * 获取远程机器输入流
     *
     * @param longOutput 是否显示长信息
     * @param username   用户名
     * @param encoding   编码
     * @return 返回目标输入流
     */
    public func getInputStream(longOutput: Bool, username: String, encoding: String) {
        let socket = this._socket_.getOrThrow()

        var sb: StringBuilder = StringBuilder(64)
        if (longOutput) {
            sb.append(LONG_FLAG)
        }

        sb.append(username)
        sb.append(SocketClient.NETASCII_EOL)

        socket.write(sb.toString().toArray())
        return socket
    }

    /**
     * 获取远程机器输入流
     *
     * @param longOutput 是否显示长信息
     * @return 返回目标输入流
     */
    public func getInputStream(longOutput: Bool) {
        return this.getInputStream(longOutput, "")
    }
}
