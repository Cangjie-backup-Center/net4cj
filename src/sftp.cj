package sftp

/**
 * @file SFTP客户端的定义。
 */
import sftp.libssh2.*
import sftp.socket.connect
import sftp.socket.SOCKET
import std.collection.ArrayList
import std.collection.map
import std.collection.collectArrayList
import std.fs.Directory
import std.fs.File
import std.fs.OpenOption
import std.io.InputStream
import std.io.OutputStream
import std.net.IPAddress
import std.net.IPSocketAddress
import std.net.SocketException

/**
 * SFTP提供了实现SFTP客户端的基本功能。\n
 * 基于c语言中libssh2库实现了与SFTP服务器建立加密连接、文件的上传与下载、文件夹的创建和删除。
 *
 */
public class Sftp {
    /**
     * 初始化SFTP。
     * @throws Libssh2Exception libssh2初始化失败，抛出异常
     */
    static init() {
        let rc = libssh2Init()
        if (rc != 0) {
            throw Libssh2Exception("init libssh2 failed.", rc)
        }
    }

    /**
     * 清理和释放所占的资源。在使用结束后，退出程序前调用一次。
     */
    public static func cleanup() {
        libssh2Exit()
    }

    /**
     * 底层socket文件描述符
     */
    private var sock: SOCKET = !0
    /**
     * libss2会话数据
     */
    private var session = CPointer<LIBSSH2_SESSION>()
    /**
     * libss2 sftp会话数据
     */
    private var sftp = CPointer<LIBSSH2_SFTP_SESSION>()

    /**
     * 传输数据时使用的buffer大小
     */
    private var bufferSize = 1024 * 1024

    /**
     * 列出目录时记录文件名的buffer大小
     */
    private var nameSize = 512

    /**
     * 列出目录时记录长文件名（原始条目信息）的buffer大小
     */
    private var longNameSize = 1024

    /**初始化SFTP。*/
    public init() {
    }
    /**
     * 设置传输数据时使用的buffer大小
     * @param size 字节数
     */
    public func setBufferSize(size: Int64) {
        this.bufferSize = size
    }
    /**
     * 设置列出目录时记录文件名的buffer大小
     * @param size 字节数
     */
    public func setNameSize(size: Int64) {
        this.nameSize = size
    }
    /**
     * 设置列出目录时记录长文件名（原始条目信息）的buffer大小
     * @param size 字节数
     */
    public func setLongNameSize(size: Int64) {
        this.longNameSize = size
    }

    /**
     * 释放系统资源。
     */
    ~init() {
        libssh2Shutdown(sftp, session, sock)
    }

    /**
     * 使用默认端口连接sftp服务器，并进行用户的登陆认证。
     * @param addr 连接的远程主机的主机
     * @param username 用于登陆的用户名
     * @param password 登陆用户的密码
     * @throws Libssh2Exception 在初始化SSH会话 或 在SSH握手过程中 或 在用户认证时发生错误
     */
    public func connect(addr: String, username: String, password: String): Unit {
        connect(addr, 22, username, password)
    }

    /**
     * 连接sftp服务器，并进行用户的登陆认证。
     * @param addr 连接的远程主机的主机
     * @param port 连接的远程主机的端口号
     * @param username 用于登陆的用户名
     * @param password 登陆用户的密码
     * @throws Libssh2Exception 在初始化SSH会话 或 在SSH握手过程中 或 在用户认证时发生错误
     */
    public func connect(addr: String, port: UInt16, username: String, password: String): Unit {
        let ips = IPAddress.resolve(addr)
        if (ips.isEmpty()) {
            throw SocketException("unknow host: ${addr}")
        }
        connect(IPSocketAddress(ips[0], port), username, password)
    }

    /**
     * 连接sftp服务器，并进行用户的登陆认证。
     * @param addr 连接的远程主机的主机
     * @param port 连接的远程主机的端口号
     * @param username 用于登陆的用户名
     * @param password 登陆用户的密码
     * @throws Libssh2Exception 在初始化SSH会话 或 在SSH握手过程中 或 在用户认证时发生错误
     */
    public func connect(addr: IPSocketAddress, username: String, password: String): Unit {
        if (!this.session.isNull()) {
            return
        }

        let (sock, retcode) = connect(addr)
        this.sock = sock
        if (retcode != 0) {
            disconnect()
            throw Libssh2Exception("connect server failed.", retcode)
        }

        this.session = libssh2InitSession()
        if (session.isNull()) {
            disconnect()
            throw Libssh2Exception("init session failed.", -1)
        }

        var rc: Int32

        rc = libssh2SessionHandshake(session, sock)
        if (rc != LIBSSH2_ERROR_NONE) {
            disconnect()
            throw Libssh2Exception("authentication failed.", rc)
        }

        rc = libssh2UserauthPassword(session, username, password)
        if (rc != LIBSSH2_ERROR_NONE) {
            disconnect()
            throw Libssh2Exception("authentication failed.", rc)
        }

        this.sftp = libssh2InitSftpSession(session)
        if (sftp.isNull()) {
            rc = libssh2LastError(session)
            disconnect()
            throw Libssh2Exception("init sftp session failed.", rc)
        }
    }

    /**
     * 将本地输入流中的数据写入到指定的远程文件中。
     *
     * @param local 本地输入流
     * @param remote 远程文件路径字符串
     * @param flags 文件打开方式，LIBSSH2_FXF_XXXX
     * @param mode 创建的文件的权限，SFTP_S_IXXXX
     * @throws Libssh2Exception 打开指定的远程文件时失败或写入文件时发生SFTP协议错误外的错误
     * @throws SftpException 打开指定的远程文件时失败或写入文件时在SFTP协议的通信过程中发生错误
     * @throws Expection 读取输入流失败
     */
    public func put(local: InputStream, remote: String, flags: UInt32, mode: UInt32): Unit {
        let handle = libssh2SftpOpenFile(sftp, remote, flags, mode)

        if (handle.isNull()) {
            let rc = libssh2LastError(session)
            if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
                throw Libssh2Exception("open remote file failed.", rc)
            } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
                let error = libssh2SftpLastError(sftp)
                throw SftpException("open remote file failed.", error)
            }
        }

        let buffer = Array<Byte>(bufferSize, repeat: 0)
        let cBuffer = LibC.malloc<Byte>(count: bufferSize)
        try {
            while (true) {
                var nread = local.read(buffer)
                if (nread <= 0) {
                    break
                }

                for (i in 0..nread) {
                    unsafe {
                        (cBuffer + i).write(buffer[i])
                    }
                }

                var ptr = cBuffer
                do {
                    let nwritten = Int64(libssh2SftpWrite(handle, cBuffer, UIntNative(nread)))
                    if (nwritten < 0) {
                        let rc = libssh2LastError(session)
                        if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
                            throw Libssh2Exception("write data failed.", rc)
                        } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
                            let error = libssh2SftpLastError(sftp)
                            throw SftpException("write data failed.", error)
                        }
                    }
                    nread -= nwritten
                    ptr = unsafe { ptr + nwritten }
                } while (nread > 0)
            }
        } catch (e: Exception) {
            throw e
        } finally {
            libssh2SftpCloseHandle(handle)
            unsafe {
                LibC.free(cBuffer)
            }
        }
    }

    /**
     * 将本地输入流中的数据写入到指定的远程文件中。
     * @param local 本地输入流
     * @param remote 远程文件路径字符串
     * @throws Libssh2Exception 打开指定的远程文件时失败或写入文件时发生SFTP协议错误外的错误
     * @throws SftpException 打开指定的远程文件时失败或写入文件时在SFTP协议的通信过程中发生错误
     * @throws Expection 读取输入流失败
     */
    public func put(local: InputStream, remote: String): Unit {
        let flags = LIBSSH2_FXF_WRITE | LIBSSH2_FXF_CREAT | LIBSSH2_FXF_TRUNC
        let mode = SFTP_S_IRUSR | SFTP_S_IWUSR | SFTP_S_IRGRP | SFTP_S_IROTH
        put(local, remote, flags, mode)
    }

    /**
     * 将本地文件上传到远程文件。
     * @param local 本地文件路径字符串
     * @param remote 远程文件路径字符串
     * @throws Libssh2Exception 打开指定的远程文件时失败或写入文件时发生SFTP协议错误外的错误
     * @throws SftpException 打开指定的远程文件时失败或写入文件时在SFTP协议的通信过程中发生错误
     * @throws Expection 读取输入流失败
     */
    public func put(local: String, remote: String): Unit {
        try (input = File.openRead(local)) {
            put(input, remote)
        }
    }

    /**
     * 获取远程文件到本地输出流。
     * @param remote 远程文件路径字符串
     * @param local 本地输出流
     * @throws Libssh2Exception 打开指定的远程文件时失败或读取文件时发生SFTP协议错误外的错误
     * @throws SftpException 打开指定的远程文件时失败或读取文件时在SFTP协议的通信过程中发生错误
     * @throws Expection 数据写入输出流失败或者只写入了部分数据
     */
    public func get(remote: String, local: OutputStream): Unit {
        let handle = libssh2SftpOpenFile(sftp, remote, LIBSSH2_FXF_READ, 0)

        if (handle.isNull()) {
            let rc = libssh2LastError(session)
            if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
                throw Libssh2Exception("open remote file failed.", rc)
            } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
                let error = libssh2SftpLastError(sftp)
                throw SftpException("open remote file failed.", error)
            }
        }

        let cBuffer = LibC.malloc<Byte>(count: bufferSize)
        let buffer = Array<Byte>(bufferSize, repeat: 0)
        try {
            while (true) {
                let len = Int64(libssh2SftpRead(handle, cBuffer, UIntNative(bufferSize)))
                if (len <= 0) {
                    break
                }
                for (i in 0..len) {
                    buffer[i] = unsafe { (cBuffer + i).read() }
                }
                local.write(buffer[0..len])
            }
        } catch (e: Exception) {
            throw e
        } finally {
            libssh2SftpCloseHandle(handle)
            unsafe {
                LibC.free(cBuffer)
            }
        }
    }

    /**
     * 获取远程文件到本地文件。
     * @param remote 远程文件路径字符串
     * @param local 本地文件路径字符串
     * @throws Libssh2Exception 打开指定的远程文件时失败或读取文件时发生SFTP协议错误外的错误
     * @throws SftpException 打开指定的远程文件时失败或读取文件时在SFTP协议的通信过程中发生错误
     * @throws Expection 数据写入输出流失败或者只写入了部分数据
     * @throws FSException 创建操作时文件已存在、进行操作时文件不存在、文件的父目录不存在，或其他原因导致无法打开文件
     * @throws IllegalArgumentException local是空字符串或者local包含 '\0'
     */
    public func get(remote: String, local: String): Unit {
        try (output = File(local, OpenOption.CreateOrTruncate(false))) {
            get(remote, output)
        }
    }

    /**
     * 递归的下载远程文件夹到本地。
     * @param remoreDir 远程文件夹路径字符串
     * @param localdir 本地文件夹路径字符串
     * @throws Libssh2Exception 打开或读取SFTP目录时发生SFTP协议错误外的错误
     * @throws SftpException 打开或读取SFTP目录时在SFTP协议的通信过程中发生错误。
     * @throws IllegalArgumentException 获取的表示文件名或目录名的字符串编码不符合 utf-8 序列规则
     * @throws FSException 创建目录时目录已存在
     * @throws IllegalArgumentException 在指定路径下创建目录时，目录为空、目录为当前目录、目录为根目录，或目录中存在空字符
     */
    public func recursiveDownloadFolder(remoteDir: String, localDir: String): Unit {
        let entries = lsEntries(remoteDir)
        for (entry in entries) {
            let remote = join(remoteDir, entry.filename)
            let local = join(localDir, entry.filename)
            if (entry.attrs.isDir()) {
                recursiveDownloadFolder(remote, local)
            } else {
                if (!Directory.exists(localDir)) {
                    Directory.create(localDir, recursive: true)
                }
                let file = File(local, OpenOption.CreateOrTruncate(false))
                get(remote, file)
                file.close()
            }
        }
    }

    /**
     * 列出指定目录下的所有文件和子目录。
     * @param path 读取目录的路径字符串
     * @return 关于目录下所有文件或目录名的ArrayList
     * @throws Libssh2Exception 打开或读取SFTP目录时发生SFTP协议错误外的错误
     * @throws SftpException 打开或读取SFTP目录时在SFTP协议的通信过程中发生错误
     * @throws IllegalArgumentException 获取的表示文件名或目录名的字符串编码不符合 utf-8 序列规则
     */
    public func ls(path: String): ArrayList<String> {
        return lsEntries(path) |> map {entry: LsEntry => entry.filename} |> collectArrayList
    }

    /**
     * 列出指定目录下的所有文件和子目录。
     * @param path 目录的路径字符串
     * @return 关于所给目录下的所有条目的ArrayList
     * @throws Libssh2Exception 打开或读取SFTP目录时发生SFTP协议错误外的错误
     * @throws SftpException 打开或读取SFTP目录时在SFTP协议的通信过程中发生错误
     * @throws IllegalArgumentException 获取的表示文件名或目录名的字符串编码不符合 utf-8 序列规则
     */
    public func lsEntries(path: String): ArrayList<LsEntry> {
        return lsEntries(path, None)
    }

    /**
     * 列出指定目录下的符合要求的所有文件和子目录。
     * @param path 目录的路径字符串
     * @param filter Option类型，有值时为一个返回bool类型的函数，用于过滤。函数参数为entry，表示一个列表条目。
     * @return 关于目录下所有条目的ArrayList
     * @throws Libssh2Exception 打开或读取SFTP目录时发生SFTP协议错误外的错误
     * @throws SftpException 打开或读取SFTP目录时在SFTP协议的通信过程中发生错误
     * @throws IllegalArgumentException 获取的表示文件名或目录名的字符串编码不符合 utf-8 序列规则
     */
    public func lsEntries(path: String, filter: Option<(entry: LsEntry) -> Bool>): ArrayList<LsEntry> {
        let entries = ArrayList<LsEntry>()
        let handle = libssh2SftpOpenDir(sftp, path)
        if (handle.isNull()) {
            let rc = libssh2LastError(session)
            if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
                throw Libssh2Exception("open remote dir failed.", rc)
            } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
                let error = libssh2SftpLastError(sftp)
                if (error == LIBSSH2_FX_NO_SUCH_FILE) {
                    return entries
                }
                throw SftpException("open remote dir failed.", error)
            }
        }
        let buffer = LibC.malloc<Byte>(count: nameSize)
        let longEntry = LibC.malloc<Byte>(count: longNameSize)
        let attrs = LibC.malloc<LIBSSH2_SFTP_ATTRIBUTES>()
        try {
            while (true) {
                let rc = libssh2SftpReadDir(
                    handle,
                    buffer,
                    UIntNative(nameSize),
                    longEntry,
                    UIntNative(longNameSize),
                    attrs
                )
                if (rc > 0) {
                    unsafe {
                        (buffer + nameSize - 1).write(0)
                    }
                    let filename = CString(buffer).toString()
                    if (filename == "." || filename == "..") {
                        continue
                    }
                    unsafe {
                        (longEntry + nameSize - 1).write(0)
                    }
                    let longname = CString(longEntry).toString()
                    let sftpAttrs = SftpAttrs.of(attrs)
                    let entry = LsEntry(filename, longname, sftpAttrs)
                    if (filter.isNone() || (filter.getOrThrow())(entry)) {
                        entries.append(entry)
                    }
                } else {
                    break
                }
            }
        } catch (e: Exception) {
            throw e
        } finally {
            unsafe {
                LibC.free(buffer)
                LibC.free(longEntry)
                LibC.free(attrs)
            }
            libssh2SftpCloseHandle(handle)
        }
        return entries
    }

    /**
     * 列出指定目录下的子目录。
     * @param path 目录的路径字符串
     * @return 关于目录下所有子目录名的ArrayList
     * @throws Libssh2Exception 打开或读取SFTP目录时发生SFTP协议错误外的错误
     * @throws SftpException 打开或读取SFTP目录时在SFTP协议的通信过程中发生错误
     * @throws IllegalArgumentException 获取的表示文件名或目录名的字符串编码不符合 utf-8 序列规则
     */
    public func lsDirs(path: String) {
        return lsEntries(
            path,
            {
                entry => return entry.attrs.isDir()
            }
        ) |> map {entry: LsEntry => entry.filename} |> collectArrayList
    }

    /**
     * 列出指定目录下的所有文件。
     * @param path 目录的路径字符串
     * @return 关于目录下所有文件名的ArrayList
     * @throws Libssh2Exception 打开或读取SFTP目录时发生SFTP协议错误外的错误时
     * @throws SftpException 打开或读取SFTP目录时在SFTP协议的通信过程中发生错误
     * @throws IllegalArgumentException 获取的表示文件名或目录名的字符串编码不符合 utf-8 序列规则
     */
    public func lsFiles(path: String) {
        return lsEntries(
            path,
            {
                entry => return !entry.attrs.isDir()
            }
        ) |> map {entry: LsEntry => entry.filename} |> collectArrayList
    }

    /**
     * 删除指定文件。
     * @param filename 要删除的文件名
     * @return 如果删除文件成功，返回true;否则，根据错误代码抛出异常
     * @throws Libssh2Exception 删除SFTP文件时发生SFTP协议错误外的错误
     * @throws SftpException  删除SFTP文件时在SFTP协议的通信过程中发生错误
     */
    public func delFile(filename: String): Bool {
        let rc = libssh2SftpDelFile(sftp, filename)
        if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
            throw Libssh2Exception("delete failed.", rc)
        } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
            let error = libssh2SftpLastError(sftp)
            throw SftpException("delete failed.", error)
        }
        return true
    }

    /**
     * 递归删除指定路径的目录。
     * @param path 删除目录的路径字符串
     * @return 如果删除目录成功，返回true;否则，根据错误代码抛出异常
     * @throws Libssh2Exception 删除SFTP文件或目录时发生SFTP协议错误外的错误
     * @throws SftpException  删除SFTP文件或目录时在SFTP协议的通信过程中发生错误
     */
    public func delDir(path: String): Bool {
        let list = lsEntries(path)
        for (item in list) {
            let name = join(path, item.filename)
            if (item.attrs.isDir()) {
                delDir(name)
            } else {
                delFile(name)
            }
        }

        let rc = libssh2SftpDelDir(sftp, path)
        if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
            throw Libssh2Exception("delete failed.", rc)
        } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
            let error = libssh2SftpLastError(sftp)
            throw SftpException("delete failed.", error)
        }
        return true
    }

    /**
     * 在指定路径下创建文件夹。
     * @param path 需要创建文件夹的路径字符串
     * @param mode 创建的目录权限，SFTP_S_IXXXX
     * @return 如果创建文件夹成功，则返回true；否则返回false
     * @throws Libssh2Exception 创建SFTP目录时发生SFTP协议错误外的错误
     * @throws SftpException  创建SFTP目录时在SFTP协议的通信过程中发生错误
     */
    public func mkDir(path: String, mode: UInt32): Bool {
        if (isDir(path)) {
            return true
        }

        let rc = libssh2SftpMkDir(sftp, path, mode)
        if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
            throw Libssh2Exception("make dir failed.", rc)
        } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
            let error = libssh2SftpLastError(sftp)
            throw SftpException("make dir failed.", error)
        }

        return true
    }
    /**
     * 在指定路径下创建文件夹。
     * @param path 需要创建文件夹的路径字符串
     * @return 如果创建文件夹成功，则返回true；否则返回false
     * @throws Libssh2Exception 创建SFTP目录时发生SFTP协议错误外的错误
     * @throws SftpException  创建SFTP目录时在SFTP协议的通信过程中发生错误
     */
    public func mkDir(path: String): Bool {
        return mkDir(path, SFTP_S_IRWXU | SFTP_S_IRGRP | SFTP_S_IXGRP | SFTP_S_IROTH | SFTP_S_IXOTH)
    }

    /**
     * 判断给定路径表示的是否为一个目录。
     * @param path 需要进行判断的路径字符串
     * @return 如果给定路径表示的是一个目录，则返回true；否则返回false
     * @throws Libssh2Exception 获取SFTP服务器上指定路径的文件或目录的属性信息时发生SFTP协议错误外的错误
     * @throws SftpException  获取SFTP服务器上指定路径的文件或目录的属性信息时在SFTP协议的通信过程中发生错误
     */
    public func isDir(path: String): Bool {
        let attrs = LibC.malloc<LIBSSH2_SFTP_ATTRIBUTES>()
        try {
            let rc = libssh2SftpSata(sftp, path, attrs)
            if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
                throw Libssh2Exception("get stat failed.", rc)
            } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
                let error = libssh2SftpLastError(sftp)
                if (error == LIBSSH2_FX_NO_SUCH_FILE) {
                    return false
                }
                throw SftpException("get stat failed.", error)
            }
            return SftpAttrs.of(attrs).isDir()
        } finally {
            unsafe { LibC.free(attrs) }
        }
    }

    /**关闭SFTP会话，断开SSH连接。*/
    public func disconnect(): Unit {
        libssh2Shutdown(sftp, session, sock)
        this.sftp = CPointer<LIBSSH2_SFTP_SESSION>()
        this.session = CPointer<LIBSSH2_SFTP_SESSION>()
        this.sock = !0
    }
}

/**
 * 目录中文件和子目录的条目
 */
public class LsEntry <: ToString {
    /**
     * 主构造函数
     * @param filename 文件或子目录文件名
     * @param longname 文件或子目录长文件名
     * @param attrs 相关的文件属性
     */
    public LsEntry(public let filename: String, public let longname: String, public let attrs: SftpAttrs) {}

    /**
     * 返回本条条目的文件名
     * @return 本条条目的长文件名字符串
     */
    public override func toString() {
        return longname
    }
}
