package hnu.commons.net.ftp; 

from std import socket.SocketAddress;
from std import convert.Parsable;
//被动NAT解决方案的默认策略（替换站点本地回复）
public class NatServerResolverImpl <: HostnameResolver {
    private let client : FTPClient;

    NatServerResolverImpl(client : FTPClient) {
        this.client = client;
    }

    public func resolve(hostname : String) : String {
       
        var newHostname : String= hostname;
        let host : SocketAddress = SocketAddress.resolve(newHostname,0).getOrThrow();

        if (isSiteLocalAddress(host)) {
        let  remote :  SocketAddress = this.client.remoteAddress;
            if (!isSiteLocalAddress(remote)) {
                newHostname = remote.hostAddress;
            }
        }
        return newHostname;
    }

    public func isSiteLocalAddress( host : SocketAddress) : Bool {
        var host_address : String =host.hostAddress;
        if(host.kind==SocketAddressKind.IPv4){
            var host_address_number : Int32=Int32.parse(host_address);
            return ((((host_address_number >> 24) & 0x08) & 0xFF) == 10) || (((((host_address_number >> 24)& 0x08) & 0xFF) == 172) && ((((host_address_number>> 16) & 0x10) & 0xF0) == 16)) || (((((host_address_number >> 24) & 0x08) & 0xFF) == 192) && ((((host_address_number >> 16) & 0x10) & 0xFF) == 168));
            //源程序中为无符号右移
            //(((address >>> 24) & 0xFF) == 10) || ((((address >>> 24) & 0xFF) == 172) && (((address >>> 16) & 0xF0) == 16)) || ((((address >>> 24) & 0xFF) == 192) && (((address >>> 16) & 0xFF) == 168));
        }

        if(host.kind==SocketAddressKind.IPv6){
            return ((host_address[0] & 0xff) == 0xfe && (host_address[1] & 0xc0) == 0xc0);
        }

       return false;
    }
}