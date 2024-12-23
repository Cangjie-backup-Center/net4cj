<div align="center">
<h1>SFTP</h1>
</div>
<p align="center">

<img alt="" src="https://img.shields.io/badge/cjc-v0.55.3-brightgreen" style="display: inline-block;" />

## <img alt="" src="./docs/readme-image/readme-icon-introduction.png" style="display: inline-block;" width=3%/> 介绍

基于libssh2的仓颉sftp工具库，提供连接登录/上传/下载等功能

### 特性
- 实现了sftp连接登录/上传/下载等功能

## <img alt="" src="./docs/readme-image/readme-icon-framework.png" style="display: inline-block;" width=3%/> 软件架构

通过跨语言调用，基于c库libssh2，提供仓颉的sftp客户端。

### 源码结构

```text
├── doc
├───src
    ├──constants.cj
    ├──exceptions.cj
    ├──sftp.cj
    ├──sftp_attrs.cj
    ├──sftp_test.cj
    ├──sftp_test.cj.macrocall
    ├──util.cj
    │
    ├───libssh2
    │   ├──foreign.cj
    │   └──libssh2.cj
    │ 
    └───socket
        └──socket.cj

```

主要文件夹说明：

- doc：文档
- src/：主要源代码 
- src/libssh2：调用libssh2的相关代码
- src/socket：调用底层socket的相关代码

### 接口说明

主要类和函数接口说明，详见 [API 文档](./docs/html/index.html)。

## <img alt="" src="./docs/readme-image/readme-icon-compile.png" style="display: inline-block;" width=3%/> 使用说明
### 编译构建(Win/Linux)

添加依赖

1. 下载安装libssh2，如果已有，可以跳过该步骤。

```shell
# 下载解压libssh2
wget https://libssh2.org/download/libssh2-1.11.0.tar.gz
tar -zxf libssh2-1.11.0.tar.gz

# 使用cmake进行编译
cmake -S libssh2-1.11.0 -B libssh2-1.11.0/build
cmake --build libssh2-1.11.0/build --target libssh2_shared
```

2. 选择下面一种方式配置依赖：

- 配置文件中添加c库依赖
```toml
[ffi.c]
    "ssh2" = {path="libssh2的路径"}
```
- 在链接选项中添加 `-L libssh2的路径 -lssh2`


Windows编译
```shell
cjpm build
```

Linux 编译
```shell
cjpm build
```

### 功能示例


```cangjie
import sftp.Sftp // 导入

main(): Int64 { 
    // 创建实例
    let sftp = Sftp()

    // connect 连接服务器(主机，端口，用户名，密码)
    sftp.connect("host", 22, "user", "pass")

    // put 上传文件(本地文件路径，远端文件路径)
    sftp.put("word.txt", "桌面/word_upload.txt")

    // get 下载文件(远端文件路径，本地文件路径)
    sftp.get("桌面/word_upload.txt", "word_download.txt")

    // 获取路径下的文件和目录列表
    let entries = sftp.lsEntries("桌面/")
    println(entries)

    // 断开连接
    sftp.disconnect()

    // 静态方法，清理libssh2的全局资源
    Sftp.cleanup()
    return 0
}
```

## 开源协议


## <img alt="" src="./docs/readme-image/readme-icon-contribute.png" style="display: inline-block;" width=3%/> 参与贡献

欢迎给我们提交PR，欢迎给我们提交Issue，欢迎参与任何形式的贡献。
