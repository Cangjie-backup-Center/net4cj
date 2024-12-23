package sftp.libssh2

import sftp.socket.*
import std.net.IPv4Address

@When[os != "Windows" && arch != "x86"]
type UL = UInt64

@When[os == "Windows" || arch == "x86"]
type UL = UInt32

/**
 * libssh2中定义的文件属性结构体
 */
@C
public struct LIBSSH2_SFTP_ATTRIBUTES {
    public var flags: UL = 0
    public var filesize: UInt64 = 0
    public var uid: UL = 0
    public var gid: UL = 0
    public var permissions: UL = 0
    public var atime: UL = 0
    public var mtime: UL = 0
}

/**
 * 全局初始化
 * @return 错误状态码
 */
public func libssh2Init() {
    var rc = startup()
    if (rc != 0) {
        return rc
    }

    unsafe {
        return libssh2_init(0)
    }
}

/**
 * 清理全局资源
 */
public func libssh2Exit() {
    cleanup()
    unsafe { libssh2_exit() }
}

/**
 * 初始化 libssh2 session
 * @return libssh2 session指针
 */
public func libssh2InitSession() {
    let null = CPointer<Unit>()
    unsafe {
        let session = libssh2_session_init_ex(null, null, null, null)
        if (!session.isNull()) {
            libssh2_session_set_blocking(session, 1)
        }
        return session
    }
}

/**
 * session握手
 * @param session libssh2 session指针
 * @param sock 底层使用的socket
 * @return 错误状态码
 */
public func libssh2SessionHandshake(session: CPointer<LIBSSH2_SESSION>, sock: SOCKET) {
    return unsafe { libssh2_session_handshake(session, sock) }
}

/**
 * 使用用户名和密码进行认证
 * @param session libssh2 session指针
 * @param username 用户名
 * @param password 密码
 * @return 错误状态码
 */
public func libssh2UserauthPassword(session: CPointer<LIBSSH2_SESSION>, username: String, password: String) {
    unsafe {
        let usernameC = LibC.mallocCString(username)
        let passwordC = LibC.mallocCString(password)

        let rc = libssh2_userauth_password_ex(session, usernameC, UInt32(usernameC.size()), passwordC,
            UInt32(passwordC.size()), CPointer<Unit>())

        LibC.free(usernameC)
        LibC.free(passwordC)
        return rc
    }
}

/**
 * 初始化sftp会话
 * @param session libssh2会话
 * @return sftp session指针
 */
public func libssh2InitSftpSession(session: CPointer<LIBSSH2_SESSION>) {
    return unsafe { libssh2_sftp_init(session) }
}

/**
 * 关闭连接
 * @param sftp 要关闭的sftp会话
 * @param session 要关闭的libssh2会话
 * @param sock 要关闭的socket
 */
public func libssh2Shutdown(sftp: CPointer<LIBSSH2_SFTP_SESSION>, session: CPointer<LIBSSH2_SESSION>, sock: SOCKET): Unit {
    unsafe {
        if (!sftp.isNull()) {
            libssh2_sftp_shutdown(sftp)
        }

        if (!session.isNull()) {
            let empty = LibC.mallocCString("")
            libssh2_session_disconnect_ex(session, 11, empty, empty)
            LibC.free(empty)
            libssh2_session_free(session)
        }

        if (sock != !0) {
            shutdown(sock)
            closeSocket(sock)
        }
    }
}

/**
 * 打开目录
 * @param sftp sftp会话
 * @param path 路径
 * @return 目录handle
 */
public func libssh2SftpOpenDir(sftp: CPointer<LIBSSH2_SFTP_SESSION>, path: String) {
    unsafe {
        let pathC = LibC.mallocCString(path)
        let handle = libssh2_sftp_open_ex(sftp, pathC, UInt32(pathC.size()), 0, 0, 1)
        LibC.free(pathC)
        return handle
    }
}

/**
 * 打开文件
 * @param sftp sftp会话
 * @param path 路径
 * @param flags 打开方式
 * @param mode 创建新文件的权限
 * @return 文件handle
 */
public func libssh2SftpOpenFile(sftp: CPointer<LIBSSH2_SFTP_SESSION>, path: String, flags: UInt32, mode: UInt32) {
    unsafe {
        let pathC = LibC.mallocCString(path)
        let handle = libssh2_sftp_open_ex(sftp, pathC, UInt32(pathC.size()), flags, mode, 0)
        LibC.free(pathC)
        return handle
    }
}

/**
 * 从目录中读取一个条目信息
 * @param handle 目录句柄
 * @param buffer 接收文件名的buffer
 * @param buffer_maxlen buffer的最大长度
 * @param longentry 接收长文件名的buffer
 * @param longentry_maxlen longentry buffer的最大长度
 * @return 错误状态码
 */
public func libssh2SftpReadDir(
    handle: CPointer<LIBSSH2_SFTP_HANDLE>,
    buffer: CPointer<Byte>,
    buffer_maxlen: UIntNative,
    longentry: CPointer<Byte>,
    longentry_maxlen: UIntNative,
    attrs: CPointer<LIBSSH2_SFTP_ATTRIBUTES>
) {
    return unsafe { libssh2_sftp_readdir_ex(handle, buffer, buffer_maxlen, longentry, longentry_maxlen, attrs) }
}

/**
 * 关闭句柄
 * @param handle 要关闭的handle
 * @return 错误状态码
 */
public func libssh2SftpCloseHandle(handle: CPointer<LIBSSH2_SFTP_HANDLE>) {
    return unsafe { libssh2_sftp_close_handle(handle) }
}

/**
 * 读取数据
 * @param handle 文件句柄
 * @param buffer 接收数据的buffer
 * @param buffer_maxlen buffer的最大长度
 * @return 读取的字节数
 */
public func libssh2SftpRead(handle: CPointer<LIBSSH2_SFTP_HANDLE>, buffer: CPointer<Byte>, buffer_maxlen: UIntNative): IntNative {
    return unsafe { libssh2_sftp_read(handle, buffer, buffer_maxlen) }
}

/**
 * 写入数据
 * @param handle 文件句柄
 * @param buffer 要写入的数据
 * @param count 要写入的字节数
 * @return 写入的字节数
 */
public func libssh2SftpWrite(handle: CPointer<LIBSSH2_SFTP_HANDLE>, buffer: CPointer<Byte>, count: UIntNative): IntNative {
    return unsafe { libssh2_sftp_write(handle, buffer, count) }
}

/**
 * 删除文件
 * @param sftp sftp会话
 * @param filename 要删除的文件
 * @return 错误状态码
 */
public func libssh2SftpDelFile(sftp: CPointer<LIBSSH2_SFTP_SESSION>, filename: String): Int32 {
    unsafe {
        let filenameC = LibC.mallocCString(filename)
        let rc = libssh2_sftp_unlink_ex(sftp, filenameC, UInt32(filenameC.size()))
        LibC.free(filenameC)
        return rc
    }
}

/**
 * 删除目录
 * @param sftp sftp会话
 * @param path 要删除的目录
 * @return 错误状态码
 */
public func libssh2SftpDelDir(sftp: CPointer<LIBSSH2_SFTP_SESSION>, path: String): Int32 {
    unsafe {
        let pathC = LibC.mallocCString(path)
        let rc = libssh2_sftp_rmdir_ex(sftp, pathC, UInt32(pathC.size()))
        LibC.free(pathC)
        return rc
    }
}

/**
 * 创建目录
 * @param sftp sftp会话
 * @param path 要创建的目录
 * @param mode 创建的目录权限
 * @return 错误状态码
 */
public func libssh2SftpMkDir(sftp: CPointer<LIBSSH2_SFTP_SESSION>, path: String, mode: UInt32): Int32 {
    unsafe {
        let pathC = LibC.mallocCString(path)
        let rc = libssh2_sftp_mkdir_ex(sftp, pathC, UInt32(pathC.size()), mode)
        LibC.free(pathC)
        return rc
    }
}

/**
 * 获取文件状态属性
 * @param sftp sftp会话
 * @param path 文件路径
 * @param attrs 用于接收结果
 * @return 错误状态码
 */
public func libssh2SftpSata(sftp: CPointer<LIBSSH2_SFTP_SESSION>, path: String, attrs: CPointer<LIBSSH2_SFTP_ATTRIBUTES>): Int32 {
    unsafe {
        let pathC = LibC.mallocCString(path)
        let rc = libssh2_sftp_stat_ex(sftp, pathC, UInt32(pathC.size()), 0, attrs)
        LibC.free(pathC)
        return rc
    }
}

/**
 * 获取获取sftp错误代码
 * @param sftp sftp会话
 * @return 错误状态码
 */
public func libssh2SftpLastError(sftp: CPointer<LIBSSH2_SFTP_SESSION>): UInt32 {
    return unsafe { libssh2_sftp_last_error(sftp) }
}

/**
 * 获取libssh2错误代码
 * @param session libssh2会话
 * @return 错误状态码
 */
public func libssh2LastError(session: CPointer<LIBSSH2_SESSION>): Int32 {
    return unsafe { libssh2_session_last_errno(session) }
}
