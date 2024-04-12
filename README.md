# 使用
### 导入模块
在`module.json`文件的`requires`中添加`commonsNet`（暂定）模块

```json
  "requires": {
    "commonsNet": {
      "path": "路径"
    }
   }
```
### ftp
导入`FTPClient`：
```
from commonsNet import hnu.commons.net.ftp.FTPClient
```
使用`FTPClient`进行操作
```
let ftp = FTPClient()
ftp.connect("127.0.0.1") // 连接
ftp.login("anonymous", "password") // 登录
ftp.storeFile("/word_upload.txt",File.openRead("D:\\word.txt")) // 上传
ftp.retrieveFile("/word_upload.txt", File("D:\\word_download.txt", OpenOption.CreateOrTruncate(false))) // 下载
let files = ftp.listFiles() // 获取文件列表

ftp.disconnect() // 断开连接
```

# 简单示例
参考example
