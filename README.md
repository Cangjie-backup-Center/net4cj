# SFTP

基于libssh2的仓颉sftp工具库，提供连接登录/上传/下载等功能

### 依赖
1. 下载编译libssh2
```
wget https://libssh2.org/download/libssh2-1.11.0.tar.gz
tar -zxf libssh2-1.11.0.tar.gz
cmake -S libssh2-1.11.0 -B libssh2-1.11.0/build
cmake --build libssh2-1.11.0/build --target libssh2_shared
```
2. 编译libssh2_adapter
```
cmake -Slibssh2_adapter -Bbuild
cmake --build build --target libssh2_adapter
```

### 使用
1. 配置模块路径
- module.json
```json
  "requires": {
    "sftp": {
      "path": "sftp的路径"
    }
   }
```
- cjpm.toml
```toml
[dependencies]
  sftp = {path = "sftp的路径"}
```

2. 代码中使用
```
from sftp import sftp.Sftp // 导入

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

### libssh2_adapter
因为通过跨语言调用的方式直接使用libssh2不好调用，所以使用c语言对其进行了封装，提供更简便的调用方式。

