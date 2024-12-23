package sftp.libssh2

import sftp.socket.SOCKET

public type LIBSSH2_SESSION = Unit

public type LIBSSH2_SFTP_SESSION = Unit

public type LIBSSH2_SFTP_HANDLE = Unit

// libssh2 的函数定义
foreign {

    // libssh2 的全局初始化
    func libssh2_init(flags: Int32): Int32

    // 清理 libssh2 的全局资源
    func libssh2_exit(): Unit

    // 初始化 libssh2 session
    func libssh2_session_init_ex(
        my_alloc: CPointer<Unit>,
        my_free: CPointer<Unit>,
        my_realloc: CPointer<Unit>,
        abstra: CPointer<Unit>
    ): CPointer<LIBSSH2_SESSION>

    // 设置session是否为阻塞式
    func libssh2_session_set_blocking(session: CPointer<LIBSSH2_SESSION>, blocking: Int32): Unit

    // session握手
    func libssh2_session_handshake(session: CPointer<LIBSSH2_SESSION>, sock: SOCKET): Int32

    // 使用用户名和密码进行认证
    func libssh2_userauth_password_ex(
        session: CPointer<LIBSSH2_SESSION>,
        username: CString,
        username_len: UInt32,
        password: CString,
        password_len: UInt32,
        passwd_change_cb: CPointer<Unit>
    ): Int32

    // 初始化sftp会话
    func libssh2_sftp_init(session: CPointer<LIBSSH2_SESSION>): CPointer<LIBSSH2_SFTP_SESSION>

    // 关闭sftp会话
    func libssh2_sftp_shutdown(sftp: CPointer<LIBSSH2_SFTP_SESSION>): Int32

    // 断开libssh2会话
    func libssh2_session_disconnect_ex(
        session: CPointer<LIBSSH2_SESSION>,
        reason: Int32,
        description: CString,
        lang: CString
    ): Int32

    // 释放session
    func libssh2_session_free(session: CPointer<LIBSSH2_SESSION>): Int32

    // 打开一个文件或目录句柄
    func libssh2_sftp_open_ex(
        sftp: CPointer<LIBSSH2_SFTP_SESSION>,
        filename: CString,
        filename_len: UInt32,
        flags: UInt32,
        mode: UInt32,
        open_type: UInt32
    ): CPointer<Unit>

    // 从目录句柄中读取一个条目信息
    func libssh2_sftp_readdir_ex(
        handle: CPointer<LIBSSH2_SFTP_HANDLE>,
        buffer: CPointer<Byte>,
        buffer_maxlen: UIntNative,
        longentry: CPointer<Byte>,
        longentry_maxlen: UIntNative,
        attrs: CPointer<LIBSSH2_SFTP_ATTRIBUTES>
    ): Int32

    // 关闭句柄
    func libssh2_sftp_close_handle(handle: CPointer<LIBSSH2_SFTP_HANDLE>): Int32

    // 读取数据
    func libssh2_sftp_read(
        handle: CPointer<LIBSSH2_SFTP_HANDLE>,
        buffer: CPointer<Byte>,
        buffer_maxlen: UIntNative
    ): IntNative

    // 写入数据
    func libssh2_sftp_write(
        handle: CPointer<LIBSSH2_SFTP_HANDLE>,
        buffer: CPointer<Byte>,
        count: UIntNative
    ): IntNative

    // 删除文件
    func libssh2_sftp_unlink_ex(
        sftp: CPointer<LIBSSH2_SFTP_SESSION>,
        filename: CString,
        filename_len: UInt32
    ): Int32

    // 删除目录
    func libssh2_sftp_rmdir_ex(
        sftp: CPointer<LIBSSH2_SFTP_SESSION>,
        path: CString,
        path_len: UInt32
    ): Int32

    // 创建目录
    func libssh2_sftp_mkdir_ex(
        sftp: CPointer<LIBSSH2_SFTP_SESSION>,
        path: CString,
        path_len: UInt32,
        mode: UInt32
    ): Int32

    // 获取文件属性
    func libssh2_sftp_stat_ex(
        sftp: CPointer<LIBSSH2_SFTP_SESSION>,
        path: CString,
        path_len: UInt32,
        stat_type: Int32,
        attrs: CPointer<LIBSSH2_SFTP_ATTRIBUTES>
    ): Int32

    // 获取sftp错误代码
    func libssh2_sftp_last_error(sftp: CPointer<LIBSSH2_SFTP_SESSION>): UInt32

    // 获取libssh2错误代码
    func libssh2_session_last_errno(session: CPointer<LIBSSH2_SESSION>): Int32
}
