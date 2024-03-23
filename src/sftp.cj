from std import collection.ArrayList
from std import collection.map
from std import collection.collectArrayList
from std import fs.Directory

type SFTP_CONTEXT = Unit
type LIBSSH2_SFTP_HANDLE = Unit
type LIBSSH2_SFTP_ATTRIBUTES = Unit

foreign {
    // 创建 SFTP_CONTEXT
    func malloc_sftp_ctx(): CPointer<SFTP_CONTEXT>
    // 释放 SFTP_CONTEXT
    func free_sftp_ctx(ctx: CPointer<SFTP_CONTEXT>): Unit

    // libssh2 的全局初始化
    func init_libssh2(): Int32

    // 清理 libssh2 的全局资源
    func exit_libssh2(): Unit

    // 连接 sftp 服务器
    func sftp_connect(ctx: CPointer<SFTP_CONTEXT>, hostname: CString, port: UInt16): Int32

    // 使用密码进行认证
    func sftp_auth_pass(ctx: CPointer<SFTP_CONTEXT>, username: CString, password: CString): Int32

    // 初始化sftp session
    func sftp_session_init(ctx: CPointer<SFTP_CONTEXT>): Int32

    // 关闭连接
    func sftp_disconnect(ctx: CPointer<SFTP_CONTEXT>): Unit

    // 上传文件
    func sftp_upload(ctx: CPointer<SFTP_CONTEXT>, local_path: CString, remote_path: CString): Int32

    // 下载文件
    func sftp_download(ctx: CPointer<SFTP_CONTEXT>, remote_path: CString, local_path: CString): Int32

    // 打开目录
    func sftp_open_dir(ctx: CPointer<SFTP_CONTEXT>, path: CString): CPointer<LIBSSH2_SFTP_HANDLE>

    // 关闭目录
    func sftp_close_dir(handle: CPointer<LIBSSH2_SFTP_HANDLE>): Int32

    // 创建 LIBSSH2_SFTP_ATTRIBUTES
    func sftp_malloc_attr(): CPointer<LIBSSH2_SFTP_ATTRIBUTES>

    // 释放 LIBSSH2_SFTP_ATTRIBUTES
    func sftp_free_attr(attr: CPointer<LIBSSH2_SFTP_ATTRIBUTES>): Unit

    // 从目录中读取一条内容
    func sftp_read_dir(
        ctx: CPointer<SFTP_CONTEXT>,
        hnd: CPointer<LIBSSH2_SFTP_HANDLE>,
        buffer: CPointer<Byte>,
        buffer_maxlen: UInt64,
        longentry: CPointer<Byte>,
        longentry_maxlen: UInt64,
        attrs: CPointer<LIBSSH2_SFTP_ATTRIBUTES>
    ): Int32
}

public class Sftp {
    static init() {
        let rc = unsafe { init_libssh2() }
        if (rc != 0) {
            throw SftpException("init libssh2 failed")
        }
    }

    public static func cleanup() {
        unsafe {
            exit_libssh2()
        }
    }

    private var sftpCtx: CPointer<SFTP_CONTEXT> = CPointer<SFTP_CONTEXT>()

    public init() {}

    ~init() {
        unsafe {
            sftp_disconnect(sftpCtx)
            free_sftp_ctx(sftpCtx)
            sftpCtx = CPointer<SFTP_CONTEXT>()
        }
    }

    public func connect(host: String, port: UInt16): Unit {
        if (!sftpCtx.isNull()) {
            return
        }

        unsafe {
            sftpCtx = malloc_sftp_ctx()

            let hostC = LibC.mallocCString(host)
            let rc = sftp_connect(sftpCtx, hostC, port)
            LibC.free(hostC)
            if (rc != 0) {
                throw SftpException("connect to ${host}:${port} failed")
            }
        }
    }

    public func login(username: String, password: String): Unit {
        unsafe {
            let usernameC = LibC.mallocCString(username)
            let passwordC = LibC.mallocCString(password)
            let rc = sftp_auth_pass(sftpCtx, usernameC, passwordC)
            LibC.free(usernameC)
            LibC.free(passwordC)
            if (sftp_session_init(sftpCtx) != 0) {
                throw SftpException("init sftp session failed")
            }
        }
    }

    public func upload(local: String, remote: String): Unit {
        unsafe {
            let localC = LibC.mallocCString(local)
            let remoteC = LibC.mallocCString(remote)
            let rc = sftp_upload(sftpCtx, localC, remoteC)
            LibC.free(localC)
            LibC.free(remoteC)
            if (rc != 0) {
                throw SftpException("upload failed")
            }
        }
    }

    public func download(remote: String, local: String): Unit {
        unsafe {
            let remoteC = LibC.mallocCString(remote)
            let localC = LibC.mallocCString(local)
            let rc = sftp_download(sftpCtx, remoteC, localC)
            LibC.free(remoteC)
            LibC.free(localC)
            if (rc != 0) {
                throw SftpException("download failed")
            }
        }
    }

    public func recursiveDownloadFolder(remoteDir: String, localDir: String): Unit {
        let entries = lsEntries(remoteDir)
        let join = {
            parent: String, name: String => if (parent.endsWith("/")) {
                return parent + name
            } else {
                return parent + "/" + name
            }
        }
        for (entry in entries) {
            let remote = join(remoteDir, entry.filename)
            let local = join(localDir, entry.filename)

            if (entry.attrs.isDir()) {
                recursiveDownloadFolder(remote, local)
            } else {
                
                if (!Directory.exists(localDir)) {
                    Directory.create(localDir, recursive: true)
                }

                download(remote, local)
            }
        }
    }

    public func ls(path: String): ArrayList<String> {
        return lsEntries(path) |> map {entry: LsEntry => entry.filename} |> collectArrayList
    }

    public func lsEntries(path: String): ArrayList<LsEntry> {
        return lsEntries(path, None)
    }

    public func lsEntries(path: String, filter: Option<(entry: LsEntry) -> Bool>): ArrayList<LsEntry> {
        let entries = ArrayList<LsEntry>()

        unsafe {
            let pathC = LibC.mallocCString(path)
            let handle = sftp_open_dir(sftpCtx, pathC)
            LibC.free(pathC)

            if (handle.isNull()) {
                return entries
                // throw SftpException("open dir failed")
            }

            var buffer = VArray<Byte, $512>(item: 0)
            var longEntry = VArray<Byte, $512>(item: 0)
            let attrs = sftp_malloc_attr()

            while (true) {
                let rc = sftp_read_dir(sftpCtx, handle, inout buffer, UInt64(buffer.size), inout longEntry,
                    UInt64(longEntry.size), attrs)
                if (rc > 0) {
                    let list = ArrayList<Byte>()
                    for (i in 0..buffer.size) {
                        if (buffer[i] == 0) {
                            break
                        }
                        list.append(buffer[i])
                    }
                    let filename = String.fromUtf8(list.toArray())
                    if (filename == "." || filename == "..") {
                        continue
                    }

                    list.clear()
                    for (i in 0..longEntry.size) {
                        if (longEntry[i] == 0) {
                            break
                        }
                        list.append(longEntry[i])
                    }
                    let longname = String.fromUtf8(list.toArray())

                    let sftpAttrs = getSftpAttrs(attrs)
                    let entry = LsEntry(filename, longname, sftpAttrs)
                    if (filter.isNone() || (filter.getOrThrow())(entry)) {
                        entries.append(entry)
                    }
                } else {
                    break
                }
            }

            sftp_free_attr(attrs)
            sftp_close_dir(handle)

            return entries
        }
    }

    public func lsDirs(path: String) {
        return lsEntries(path, {
            entry => return entry.attrs.isDir()
        }) |> map {entry: LsEntry => entry.filename} |> collectArrayList
    }

    public func lsFiles(path: String) {
        return lsEntries(path, {
            entry => return !entry.attrs.isDir()
        }) |> map {entry: LsEntry => entry.filename} |> collectArrayList
    }

    public func disconnect() {
        unsafe {
            sftp_disconnect(sftpCtx)
            free_sftp_ctx(sftpCtx)
            sftpCtx = CPointer<SFTP_CONTEXT>()
        }
    }
}

public class LsEntry {
    public LsEntry(public let filename: String, public let longname: String, public let attrs: SftpAttrs) {}
}

public class SftpException <: Exception {
    public init() {}
    public init(message: String) {
        super(message)
    }
}
