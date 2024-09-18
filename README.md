# SFTP

基于libssh2的仓颉sftp工具库，提供连接登录/上传/下载等功能

### 依赖

#### libssh2

libssh2是一个c语言的ssh库，其中提供了sftp的功能。本库通过仓颉的跨语言调用基于其实现sftp功能。
如果已经存在libssh2，并且可以被cmake找到，可以跳过该步骤。

```shell
# 下载解压libssh2
wget https://libssh2.org/download/libssh2-1.11.0.tar.gz
tar -zxf libssh2-1.11.0.tar.gz

# 使用cmake进行编译
cmake -S libssh2-1.11.0 -B libssh2-1.11.0/build
cmake --build libssh2-1.11.0/build --target libssh2_shared
```
这将在`libssh2-1.11.0/build`目录下生成libssh2的编译产物。

#### ssh2adpt

由于使用跨语言调用很难直接使用libssh2中的函数，因此使用c语言对其进行了简单的封装，提供更便捷的调用形式。

```shell
cmake -S ssh2adpt -B ssh2adpt/build
cmake --build ssh2adpt/build --target ssh2adpt
#如果存在多个libssh2，或者cmake找不到正确的路径，可以通过 -DLibssh2_DIR="libssh2路径" 进行指定。
```
这将在`ssh2adpt/build`目录下生成ssh2adpt的编译产物。

### 使用示例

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
