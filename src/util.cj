package sftp

/**
 * 将父路径和子文件名或子目录名连接起来。
 * @param parent 父路径字符串
 * @param name 表示需要添加的子文件名或子目录名
 * @return 子文件或子目录的完整路径字符串
 */
func join(parent: String, name: String) {
    if (parent.endsWith("/") || parent.endsWith("\\")) {
        return parent + name
    } else {
        return parent + "/" + name
    }
}
