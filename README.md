<div align="center">
<h1>Commons-Net</h1>
</div>
<p align="center">
<img alt="" src="https://img.shields.io/badge/release-v0.0.1-brightgreen" style="display: inline-block;" />
<img alt="" src="https://img.shields.io/badge/cjc-v0.55.3-brightgreen" style="display: inline-block;" />
<img alt="" src="https://img.shields.io/badge/cjcov-1.0.0-brightgreen" style="display: inline-block;" />
<img alt="" src="https://img.shields.io/badge/state-孵化-brightgreen" style="display: inline-block;" />
<img alt="" src="https://img.shields.io/badge/domain-HOS-brightgreen" style="display: inline-block;" />
</p>

## <img alt="" src="./doc/readme-image/readme-icon-introduction.png" style="display: inline-block;" width=3%/> 介绍

Commons-Net库参考Apache Commons Net，基于仓颉语言实现了许多基本Internet协议的客户端，提供基本的协议访问。
### 特性
- 实现了对多种网络协议的支持，提供了高层次API，开发者可以快速上手。
- 库中包含了很多底层实现，开发者可以通过这些自定义实现自己的客户端。
- 支持通过HTTP和SOCKS代理进行网络连接。
- 支持安全传输选项，如SSL/TLS，确保数据在传输过程中的安全。

## <img alt="" src="./doc/readme-image/readme-icon-framework.png" style="display: inline-block;" width=3%/> 软件架构

Commons-Net主要包含两部分，其中之一是对网络协议客户端的实现，
另一部分是一些网络相关工具的实现。它的核心是实现了各种网络协议的Client类。其中两个核心抽象类：

- SocketClient 是所有TCP实现的基类
- DatagramSocketClient 是所有UDP实现的基类

提供的各类Internet协议的客户端派生自以上实现。


### 源码结构

```text
.
├── doc
├── example
├── src
│  ├── bsd
│  ├── chargen
│  ├── daytime
│  ├── echo 
│  ├── finger
│  ├── imap
│  ├── io
│  ├── nntp
│  ├── ntp
│  ├── pop3
│  ├── smtp
│  ├── telnet
│  ├── tftp
│  ├── time
│  ├── whois
│  ├── datagramsocket_client.cj
│  ├── ......cj
│  └── socket_factory.cj
├── cov.sh
├── Doxyfile
└── README.md
```

主要文件夹说明：

- doc：本库所使用的图片和相关内容
- example：部分使用示例
- src：主要源代码 

### 接口说明

主要类和函数接口说明，详见 [API 文档](./doc/html/index.html)。

## <img alt="" src="./doc/readme-image/readme-icon-compile.png" style="display: inline-block;" width=3%/> 使用说明
### 编译构建(Win/Linux)
Windows编译
```shell
cjpm build
```

Linux 编译
```shell
cjpm build
```

### 功能示例

主要功能使用示例，详见 [用户手册](./doc/user_manual.md)。

## 开源协议

本项目基于 [Apache License 2.0](./LICENSE) ，请自由的享受和参与开源。


## <img alt="" src="./doc/readme-image/readme-icon-contribute.png" style="display: inline-block;" width=3%/> 参与贡献

欢迎给我们提交PR，欢迎给我们提交Issue，欢迎参与任何形式的贡献。
