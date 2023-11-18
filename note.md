# commons-net

## net

公共socket类和协议命令工具类

### SocketClient
提供客户端对象访问套接字所需的基本操作。打开套接字、关闭套接字、设置超时等。
特别注意的是`setSocketFactory`方法，它允许控制`SocketClient`为启动网络连接创建的套接字类型。
从`SocketClient`派生的所有类都应该使用`_socketFactory_`成员变量来创建Socket和ServerSocket实例，而不是通过直接调用构造函数来实例化它们，以此保证用户始终能够通过替换自己的SocketFactory来提供自己的Socket实现。

### DefaultSocketFactory
`SocketFactory`的默认实现，用于创建套接字

### 协议命令监听
有很多IETF协议，其工作方式是向服务器发送ASCII文本命令和参数，然后接收ASCII文本回复。对于调试和其他目的，记录或跟踪协议消息的内容非常有用。
`ProtocolCommandEvent`类与`ProtocolCommandListener`接口相结合，便于实现此过程
`ProtocolCommandSupport` 用于管理`ProtocolCommandListener`的注册/注销和事件的激发

## ftp
FTP and FTPS support classes
FTP和FTPS

## telnet
Telnet implementation

## ntp
NTP - network time protocol

## tftp
TFTP cliemt implementation

## nntp
NNTP - network news transfer protocol

## imap
Basic IMAP and IMAPS support classes

## pop3
POP3 and POP3S mail

## smtp
SMTP and SMTPS mail

## io
Utility classes for IO support.
IO操作的工具类

## time
Time protocol (RFC 868) over TCP and UDP

## util
Utility classes
工具类

## whois
Whois client

## bsd
Classes for rcommand, rexec, rlogin

## chargen
Chargen over TCP and UDP

## daytime
Daytime over TCP and UDP

## discard
Discard over TCP and UDP

## echo
Echo over TCP and UDP

## finger
Finger implementation

## examples
示例代码