# Commons-Net

## 介绍

Commons-Net库参考Apache Commons Net，基于仓颉语言实现了许多基本Internet协议的客户端，提供基本的协议访问。

## 软件架构

Commons-Net的核心是实现了各种网络协议的Client类。其中两个核心抽象类：

- SocketClient 是所有TCP实现的基类
- DatagramSocketClient 是所有UDP实现的基类

提供的各类Internet协议的客户端派生自以上实现。

### 源码目录

```shell
.
├─example                   # 部分使用示例
└─src/hnu/commons/net       # 主要源代码
    ├─ftp                   # ftp包，FTP客户端的主要实现
    ├─imap                  # imap包，IMAP客户端的主要实现
    ├─io                    # io包，处理一些通用的io操作
    ├─nntp                  # nntp包，NNTP客户端的主要实现
    ├─pop3                  # pop3包，POP3客户端的主要实现
    ├─smtp                  # smtp包，SMTP客户端的主要实现
    ├─telnet                # telnet包，TELNET客户端的主要实现
    └─util                  # util包，提供一些通用的工具
```

### 接口说明

主要类和函数接口说明，详见 API

## 使用说明
### 编译构建

描述具体的编译过程：

```shell
cjpm build
```

### 功能示例

#### FTP 功能示例

通过FTPClient实现连接ftp服务器、登录、上传、下载等功能。

示例代码如下：

```cangjie
from commonsNet import hnu.commons.net.ftp.FTPClient

// 使用FTPClient进行操作
let ftp = FTPClient()

// 连接
ftp.connect("127.0.0.1") 

// 登录
ftp.login("anonymous", "password") 

// 上传
ftp.storeFile("/word_upload.txt",File.openRead("D:\\word.txt")) 

// 下载
ftp.retrieveFile("/word_upload.txt", File("D:\\word_download.txt", OpenOption.CreateOrTruncate(false))) 

// 获取文件列表
let files = ftp.listFiles() 

// 断开连接
ftp.disconnect() 
```
