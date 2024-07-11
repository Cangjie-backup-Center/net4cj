package hnu.commons.net.bsd

/**
 * RLoginClient与RCommandClient非常相似，它是从RCommandClient派生而来的，并使用RCommandClient中实现的rcmd()功能来实现在4.2BSD Unix中的rlogin命令的功能。
 * rlogin是一个用于从受信任的主机登录到远程计算机的命令，有时不需要发出密码。信任关系与RCommandClient文档中描述的相同。\n
 *
 * 与net中其他几乎所有的client类一样，这个类派生自SocketClient。但它依赖于RcommandClient中定义的连接方法，这些方法确保本地套接字源自可接受的rshell端口。
 * 使用RLoginClient的方法是首先连接到服务器，调用rlogin()方法，然后获取连接的输入和输出流。与远程命令的交互完全通过I/O流来控制。
 * 一旦处理完流，就应该调用disconnect（）来正确清理。 \n
 *
 * 远程进程的标准输出和标准错误流通过同一连接传输，可从getInputStream()返回的输入流中读取
 * 与RExecClient和RCommandClient不同，不能通过单独的连接返回标准错误流。getErrorStream()将始终返回None。
 * 远程进程的标准输入可以通过getOutputSream()返回的输出流写入
 */
public class RLoginClient <: RCommandClient {
    /**
     * 默认的rlogin端口。根据RFC 1282，在BSD Unix中设置为513。
     */
    public static let RL_DEFAULT_PORT = 513

    /**
     * RCommandClient的默认构造器. 初始化默认端口为 <code> RL_DEFAULT_PORT </code>.
     */
    public init() {
        _defaultPort_ = RC_DEFAULT_PORT
    }

    /**
     * 与其他rlogin方法相同，但没有定义终端速度。
     *
     * @param localUsername  本地用户
     * @param remoteUsername 远端用户
     * @param terminalType   终端类型
     */
    public func rlogin(localUsername: String, remoteUsername: String, terminalType: String) {
        rexec(localUsername, remoteUsername, terminalType, false)
    }

    /**
     *
     * 通过与RLoginClient连接的服务器上的rlogind守护进程登录到远程计算机。
     * 调用此方法后，您可以通过远程登录shell的标准输入和输出流与之交互。
     * 标准错误通过与标准输出相同的流发送。您通常能够在远程登录shell的标准输出（可通过getInputStream()访问）到达文件末尾后检测到其终止。
     * 在大多数情况下，在到达文件末尾之前断开与服务器的连接或关闭进程流将终止远程登录shell。\n
     * 如果用户身份验证失败，rlogind守护进程将请求以交互方式输入密码。您将能够从RLoginClient的输出流中读取提示，并将密码写入RLoginClient的输入流。
     *
     * @param localUsername 尝试登录到远程主机的本地计算机上的用户帐户。
     * @param remoteUsername 正在登录的服务器上的帐户名。
     * @param terminalType   用户终端的名称(例如 "vt100", "network"等)
     * @param terminalSpeed  用户终端的速度，表示为波特率或bps（例如9600或38400）
     */
    public func rlogin(localUsername: String, remoteUsername: String, terminalType: String, terminalSpeed: Int64) {
        rexec(localUsername, remoteUsername, "${terminalType}/${terminalSpeed}", false)
    }
}
