package hnu.commons.net.ftp;

//接口 ： 被动NAT解决方案，用于更新从FTP服务器接收的主机名的策略接口
public interface HostnameResolver {
        func resolve(hostname : String) : String;
}