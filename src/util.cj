package sftp

/**
 * @file 对输入输出流、字符串进行操作的相关工具。
 */
import std.io.InputStream
import std.io.OutputStream
import std.collection.ArrayList

/**
 * 将buffer中的数据写入到输出流。
 * @param buf 指向读取数据放置位置处的指针
 * @param size buffer的容量
 * @param output 需要写入数据的输出流
 * @throws Expection 将数据写入输出流失败或者只写入了部分数据
 */
func writeToStream(buf: CPointer<Byte>, size: Int64, output: OutputStream) {
    var ptr = buf
    let buffer = Array<Byte>(size, item: 0)
    for (i in 0..size) {
        unsafe {
            buffer[i] = ptr.read()
            ptr = ptr + 1
        }
    }
    output.write(buffer)
}

/**
 * 从输入流中读取数据放到buffer处。
 * @param buf 指向读取数据要放置位置处的指针
 * @param maxSize buffer的最大容量
 * @param input 读取数据的输入流
 * @return 如果读取成功，返回读取的字节数。
 * @throws Expection 读取输入流失败
 */
func readFromStream(buf: CPointer<Byte>, maxSize: Int64, input: InputStream) {
    var ptr = buf
    let buffer = Array<Byte>(maxSize, item: 0)

    let len = input.read(buffer)
    for (i in 0..len) {
        unsafe {
            ptr.write(buffer[i])
            ptr = ptr + 1
        }
    }
    return len
}

/**
 * 将c语言中的字符串转换为仓颉语言中的String类型。
 * @param buf 需要转换的c语言字符串的指针
 * @param maxsize 字符串的最大长度
 * @return 转换后的仓颉语言字符串
 * @throws IllegalArgumentException 传入字符串编码不符合 utf-8 序列规则
 */
func getString(buf: CPointer<Byte>, maxSize: Int64) {
    let list = ArrayList<Byte>()
    var ptr = buf
    for (_ in 0..maxSize) {
        let b: Byte
        unsafe {
            b = ptr.read()
            ptr = ptr + 1
        }
        if (b == 0) {
            break
        }
        list.append(b)
    }
    return String.fromUtf8(list.toArray())
}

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
