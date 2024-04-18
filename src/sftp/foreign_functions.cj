package sftp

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

    // 打开目录
    func sftp_open_dir(ctx: CPointer<SFTP_CONTEXT>, path: CString): CPointer<LIBSSH2_SFTP_HANDLE>

    // 打开文件
    func sftp_open_file(ctx: CPointer<SFTP_CONTEXT>, path: CString, flag: UInt32, mode: UInt32): CPointer<LIBSSH2_SFTP_HANDLE>

    // 关闭handle
    func sftp_close_handle(handle: CPointer<LIBSSH2_SFTP_HANDLE>): Int32

    // 从handle读取数据到buffer中
    func sftp_read(handle: CPointer<LIBSSH2_SFTP_HANDLE>, buffer: CPointer<Byte>, buffer_maxlen: UInt64): Int64

    // 将buffer数据写入handle
    func sftp_write(handle: CPointer<LIBSSH2_SFTP_HANDLE>, buffer: CPointer<Byte>, count: UInt64): Int64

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

    // 删除文件
    func sftp_del_file(ctx: CPointer<SFTP_CONTEXT>, filename: CString): Int32

    // 删除目录
    func sftp_del_dir(ctx: CPointer<SFTP_CONTEXT>, path: CString): Int32

    // 创建目录
    func sftp_mkdir(ctx: CPointer<SFTP_CONTEXT>, path: CString, mode: UInt32): Int32

    // 获取文件信息
    func sftp_stat(ctx: CPointer<SFTP_CONTEXT>, path: CString, attrs: CPointer<LIBSSH2_SFTP_ATTRIBUTES>): Int32

    // 获取sftp错误代码
    func sftp_last_error(ctx: CPointer<SFTP_CONTEXT>): UInt32

    // 获取libssh2错误代码
    func libssh2_last_error(ctx: CPointer<SFTP_CONTEXT>): Int32

    // 将 flags 返回为 uint32
    func sftp_attrs_flags(attrs: CPointer<LIBSSH2_SFTP_ATTRIBUTES>): UInt32

    // 将 permissions 返回为 uint32
    func sftp_attrs_permissions(attrs: CPointer<LIBSSH2_SFTP_ATTRIBUTES>): UInt32

    // 将 uid 返回为 uint32
    func sftp_attrs_uid(attrs: CPointer<LIBSSH2_SFTP_ATTRIBUTES>): UInt32

    // 将 gid 返回为 uint32
    func sftp_attrs_gid(attrs: CPointer<LIBSSH2_SFTP_ATTRIBUTES>): UInt32

    // 将 atime 返回为 uint32
    func sftp_attrs_atime(attrs: CPointer<LIBSSH2_SFTP_ATTRIBUTES>): UInt32

    // 将 mtime 返回为 uint32
    func sftp_attrs_mtime(attrs: CPointer<LIBSSH2_SFTP_ATTRIBUTES>): UInt32

    // 将 filesize 返回为 int64
    func sftp_attrs_filesize(attrs: CPointer<LIBSSH2_SFTP_ATTRIBUTES>): Int64
}
