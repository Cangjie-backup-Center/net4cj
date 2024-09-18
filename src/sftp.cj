package sftp

/**
 * @file SFTP客户端的定义。
 */
import std.collection.ArrayList
import std.collection.map
import std.collection.collectArrayList
import std.fs.Directory
import std.fs.File
import std.fs.OpenOption
import std.io.InputStream
import std.io.OutputStream
import std.socket.SocketAddress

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
        let rc = unsafe { init_libssh2() }
        if (rc != 0) {
            throw Libssh2Exception("init libssh2 failed.", rc)
        }
    }

    /**
     * 清理和释放所占的资源。
     */
    public static func cleanup() {
        unsafe {
            exit_libssh2()
        }
    }

    /**
     *
     * 指向与远程服务器建立的会话上下文的指针
     */
    private var sftpCtx: CPointer<SFTP_CONTEXT> = CPointer<SFTP_CONTEXT>()

    /**初始化SFTP。*/
    public init() {}

    /**
     * @brief sftp类终结器，在sftp类实例回收时自动调用，释放系统资源。
     *
     * sftp类终结器会断开与sftp服务器的连接，释放会话上下文SFTP_CONTXT，并将指向SFTP_CONTXT的指针sftpCtx置为NULL。
     *
     */
    ~init() {
        if (!sftpCtx.isNull()) {
            unsafe {
                sftp_disconnect(sftpCtx)
                free_sftp_ctx(sftpCtx)
                sftpCtx = CPointer<SFTP_CONTEXT>()
            }
        }
    }

    /**
     * 连接sftp服务器，并进行用户的登陆认证。
     * @param host 连接的远程主机的主机
     * @param port 连接的远程主机的端口号
     * @param username 用于登陆的用户名
     * @param password 登陆用户的密码
     * @throws Libssh2Exception 在初始化SSH会话 或 在SSH握手过程中 或 在用户认证时发生错误
     */
    public func connect(host: String, port: UInt16, username: String, password: String): Unit {
        if (!sftpCtx.isNull()) {
            return
        }
        let addr = SocketAddress.resolve(host, port).getOrThrow()

        unsafe {
            sftpCtx = malloc_sftp_ctx()

            let hostC = LibC.mallocCString(addr.hostAddress)
            var rc = sftp_connect(sftpCtx, hostC, port)
            LibC.free(hostC)

            if (rc != LIBSSH2_ERROR_NONE) {
                disconnect()
                throw Libssh2Exception("connect server failed.", rc)
            }

            let usernameC = LibC.mallocCString(username)
            let passwordC = LibC.mallocCString(password)
            rc = sftp_auth_pass(sftpCtx, usernameC, passwordC)
            LibC.free(usernameC)
            LibC.free(passwordC)

            if (rc != LIBSSH2_ERROR_NONE) {
                disconnect()
                throw Libssh2Exception("authentication failed.", rc)
            }

            rc = sftp_session_init(sftpCtx)
            if (rc != LIBSSH2_ERROR_NONE) {
                disconnect()
                throw Libssh2Exception("init sftp session failed.", rc)
            }
        }
    }

    /**
     *
     * 将本地输入流中的数据写入到指定的远程文件中。\n
     * 当文件存在时，会先将文件清空再进行写入。\n
     * 当文件不存在时，会创建这个文件，并且文件权限设置为用户可读可写，组可读，其他用户可读。
     *
     * @param local 本地输入流
     * @param remote 远程文件路径字符串
     * @throws Libssh2Exception 打开指定的远程文件时失败或写入文件时发生SFTP协议错误外的错误
     * @throws SftpException 打开指定的远程文件时失败或写入文件时在SFTP协议的通信过程中发生错误
     * @throws Expection 读取输入流失败
     */
    public func put(local: InputStream, remote: String): Unit {
        unsafe {
            let remoteC = LibC.mallocCString(remote)
            let handle = sftp_open_file(
                sftpCtx,
                remoteC,
                LIBSSH2_FXF_WRITE | LIBSSH2_FXF_CREAT | LIBSSH2_FXF_TRUNC,
                SFTP_S_IRUSR | SFTP_S_IWUSR | SFTP_S_IRGRP | SFTP_S_IROTH
            )
            LibC.free(remoteC)

            if (handle.isNull()) {
                let rc = libssh2_last_error(sftpCtx)
                if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
                    throw Libssh2Exception("open remote file failed.", rc)
                } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
                    let error = sftp_last_error(sftpCtx)
                    throw SftpException("open remote file failed.", error)
                }
            }

            let bufferSize = 1024
            let buffer = LibC.malloc<Byte>(count: bufferSize)
            try {
                while (true) {
                    var nread = readFromStream(buffer, bufferSize, local)
                    if (nread <= 0) {
                        break
                    }

                    var ptr = buffer
                    do {
                        let nwritten = sftp_write(handle, buffer, UInt64(nread))
                        if (nwritten < 0) {
                            let rc = libssh2_last_error(sftpCtx)
                            if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
                                throw Libssh2Exception("write data failed.", rc)
                            } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
                                let error = sftp_last_error(sftpCtx)
                                throw SftpException("write data failed.", error)
                            }
                        }
                        nread -= nwritten
                        ptr += nwritten
                    } while (nread > 0)
                }
            } catch (e: Exception) {
                throw e
            } finally {
                sftp_close_handle(handle)
                LibC.free(buffer)
            }
        }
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
     * @throws  Expection 数据写入输出流失败或者只写入了部分数据
     */
    public func get(remote: String, local: OutputStream): Unit {
        unsafe {
            let remoteC = LibC.mallocCString(remote)
            let handle = sftp_open_file(sftpCtx, remoteC, LIBSSH2_FXF_READ, 0)
            LibC.free(remoteC)
            if (handle.isNull()) {
                let rc = libssh2_last_error(sftpCtx)
                if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
                    throw Libssh2Exception("open remote file failed.", rc)
                } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
                    let error = sftp_last_error(sftpCtx)
                    throw SftpException("open remote file failed.", error)
                }
            }

            let bufferSize = 1024
            let buffer = LibC.malloc<Byte>(count: bufferSize)
            try {
                while (true) {
                    let len = sftp_read(handle, buffer, UInt64(bufferSize))
                    if (len <= 0) {
                        break
                    }
                    writeToStream(buffer, len, local)
                }
            } catch (e: Exception) {
                throw e
            } finally {
                sftp_close_handle(handle)
                LibC.free(buffer)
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

        unsafe {
            let pathC = LibC.mallocCString(path)
            let handle = sftp_open_dir(sftpCtx, pathC)
            LibC.free(pathC)

            if (handle.isNull()) {
                let rc = libssh2_last_error(sftpCtx)
                if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
                    throw Libssh2Exception("open remote dir failed.", rc)
                } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
                    let error = sftp_last_error(sftpCtx)
                    if (error == LIBSSH2_FX_NO_SUCH_FILE) {
                        return entries
                    }
                    throw SftpException("open remote dir failed.", error)
                }
            }

            let bufferSize = 512
            let buffer = LibC.malloc<Byte>(count: bufferSize)
            let longEntry = LibC.malloc<Byte>(count: bufferSize * 2)

            let attrs = sftp_malloc_attr()
            try {
                while (true) {
                    let rc = sftp_read_dir(
                        sftpCtx,
                        handle,
                        buffer,
                        UInt64(bufferSize),
                        longEntry,
                        UInt64(bufferSize),
                        attrs
                    )
                    if (rc > 0) {
                        let filename = getString(buffer, bufferSize)
                        if (filename == "." || filename == "..") {
                            continue
                        }

                        let longname = getString(longEntry, bufferSize)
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
                LibC.free(buffer)
                LibC.free(longEntry)
                sftp_free_attr(attrs)
                sftp_close_handle(handle)
            }

            return entries
        }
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
        unsafe {
            let f = LibC.mallocCString(filename)
            let rc = sftp_del_file(sftpCtx, f)
            LibC.free(f)

            if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
                throw Libssh2Exception("delete failed.", rc)
            } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
                let error = sftp_last_error(sftpCtx)
                throw SftpException("delete failed.", error)
            }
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

        unsafe {
            let f = LibC.mallocCString(path)
            let rc = sftp_del_dir(sftpCtx, f)
            LibC.free(f)
            if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
                throw Libssh2Exception("delete failed.", rc)
            } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
                let error = sftp_last_error(sftpCtx)
                throw SftpException("delete failed.", error)
            }
        }
        return true
    }

    /**
     * 在指定路径下创建文件夹。对于该文件夹，持有者具有读、写、执行权限。组和其他用户具有读、执行权限。
     * @param path 需要创建文件夹的路径字符串
     * @return 如果创建文件夹成功，则返回true；否则返回false
     * @throws Libssh2Exception 创建SFTP目录时发生SFTP协议错误外的错误
     * @throws SftpException  创建SFTP目录时在SFTP协议的通信过程中发生错误
     */
    public func mkDir(path: String): Bool {
        if (isDir(path)) {
            return true
        }
        unsafe {
            let f = LibC.mallocCString(path)
            let rc = sftp_mkdir(sftpCtx, f, SFTP_S_IRWXU | SFTP_S_IRGRP | SFTP_S_IXGRP | SFTP_S_IROTH | SFTP_S_IXOTH)
            LibC.free(f)

            if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
                throw Libssh2Exception("make dir failed.", rc)
            } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
                let error = sftp_last_error(sftpCtx)
                throw SftpException("make dir failed.", error)
            }
        }
        return true
    }

    /**
     * 判断给定路径表示的是否为一个目录。
     * @param path 需要进行判断的路径字符串
     * @return 如果给定路径表示的是一个目录，则返回true；否则返回false
     * @throws Libssh2Exception 获取SFTP服务器上指定路径的文件或目录的属性信息时发生SFTP协议错误外的错误
     * @throws SftpException  获取SFTP服务器上指定路径的文件或目录的属性信息时在SFTP协议的通信过程中发生错误
     */
    public func isDir(path: String): Bool {
        unsafe {
            let pathC = LibC.mallocCString(path)
            let attrs = sftp_malloc_attr()
            let rc = sftp_stat(sftpCtx, pathC, attrs)
            LibC.free(pathC)

            if (rc != LIBSSH2_ERROR_NONE && rc != LIBSSH2_ERROR_SFTP_PROTOCOL) {
                sftp_free_attr(attrs)
                throw Libssh2Exception("get stat failed.", rc)
            } else if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
                sftp_free_attr(attrs)
                let error = sftp_last_error(sftpCtx)
                if (error == LIBSSH2_FX_NO_SUCH_FILE) {
                    return false
                }
                throw SftpException("get stat failed.", error)
            }

            let sftpAttrs = SftpAttrs.of(attrs)
            sftp_free_attr(attrs)
            return sftpAttrs.isDir()
        }
    }

    /**关闭SFTP会话，断开SSH连接。*/
    public func disconnect(): Unit {
        if (sftpCtx.isNull()) {
            return
        }
        unsafe {
            sftp_disconnect(sftpCtx)
            free_sftp_ctx(sftpCtx)
            sftpCtx = CPointer<SFTP_CONTEXT>()
        }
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
