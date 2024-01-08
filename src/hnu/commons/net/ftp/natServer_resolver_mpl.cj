package hnu.commons.net.ftp; 

//被动NAT解决方案的默认策略（替换站点本地回复）
public class NatServerResolverImpl <: HostnameResolver {
    private let client : FTPClient;

    NatServerResolverImpl(client : FTPClient) {
        this.client = client;
    }

    public func resolve(hostname : String) : String {
        var newHostname : String = hostname;

        //需要InetAddress 和 getByName(newHostname) 和 isSiteLocalAddress()函数
        let  host  : InetAddress = InetAddress.getByName(newHostname);

        if (host.isSiteLocalAddress()) {
            let  remote : InetAddress = this.client.getRemoteAddress();
            if (!remote.isSiteLocalAddress()) {
                newHostname = remote.getHostAddress();
            }
        }
        return newHostname;
    }
}