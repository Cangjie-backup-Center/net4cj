#include "ssh2adpt.h"

// 创建 SFTP_CONTEXT
void *malloc_sftp_ctx() {
    SFTP_CONTEXT *ctx = malloc(sizeof(SFTP_CONTEXT));
    ctx->session = NULL;
    ctx->sftp_session = NULL;
    ctx->socket = LIBSSH2_INVALID_SOCKET;
    return ctx;
}

// 释放 SFTP_CONTEXT
void free_sftp_ctx(SFTP_CONTEXT *ctx) {
    free(ctx);
}

// libssh2 的全局初始化
int32_t init_libssh2() {

    int rc;

#ifdef WIN32
    WSADATA wsadata;
    rc = WSAStartup(MAKEWORD(2, 0), &wsadata);
    if (rc) {
        return rc;
    }
#endif

    rc = libssh2_init(0);
    if (rc) {
        return rc;
    }

    return 0;
}

// 清理 libssh2 的全局资源
void exit_libssh2() {
#ifdef WIN32
    WSACleanup();
#endif
    libssh2_exit();
}

// 连接 sftp 服务器
int32_t sftp_connect(SFTP_CONTEXT *ctx, const char *hostname, uint16_t port) {
    if(ctx == NULL) {
        return LIBSSH2_ERROR_SOCKET_NONE;
    }

    struct sockaddr_in sin;
    ctx->socket = socket(AF_INET, SOCK_STREAM, 0);
    if (ctx->socket == LIBSSH2_INVALID_SOCKET) {
        return LIBSSH2_ERROR_SOCKET_NONE;
    }

    sin.sin_family = AF_INET;
    sin.sin_port = htons(port);
    sin.sin_addr.s_addr = inet_addr(hostname);
    if (connect(ctx->socket, (struct sockaddr *) (&sin), sizeof(struct sockaddr_in)) != 0) {
        return LIBSSH2_ERROR_SOCKET_NONE;
    }

    ctx->session = libssh2_session_init();
    if (!ctx->session) {
        return LIBSSH2_ERROR_SOCKET_NONE;
    }

    libssh2_session_set_blocking(ctx->session, 1);

    return libssh2_session_handshake(ctx->session, ctx->socket);
}

// 使用密码进行认证
int32_t sftp_auth_pass(SFTP_CONTEXT *ctx, const char *username, const char *password) {
    if(ctx == NULL) {
        return LIBSSH2_ERROR_SOCKET_NONE;
    }

    return libssh2_userauth_password(ctx->session, username, password);
}

// 初始化sftp session
int32_t sftp_session_init(SFTP_CONTEXT *ctx) {
    if(ctx == NULL) {
        return LIBSSH2_ERROR_SOCKET_NONE;
    }
    ctx->sftp_session = libssh2_sftp_init(ctx->session);
    if (!ctx->sftp_session) {
        return libssh2_last_error(ctx);
    }
    return LIBSSH2_ERROR_NONE;
}

// 关闭连接
void sftp_disconnect(SFTP_CONTEXT *ctx) {
    if(ctx == NULL) {
        return ;
    }
    if (ctx->sftp_session) {
        libssh2_sftp_shutdown(ctx->sftp_session);
    }
    if (ctx->session) {
        libssh2_session_disconnect(ctx->session, "Normal Shutdown");
        libssh2_session_free(ctx->session);
    }
    if (ctx->socket != LIBSSH2_INVALID_SOCKET) {
        shutdown(ctx->socket, 2);
        closesocket(ctx->socket);
    }
}

// 打开目录
LIBSSH2_SFTP_HANDLE *sftp_open_dir(SFTP_CONTEXT *ctx, const char *path) {
    if(ctx == NULL) {
        return NULL;
    }
    return libssh2_sftp_opendir(ctx->sftp_session, path);
}

// 创建 LIBSSH2_SFTP_ATTRIBUTES
LIBSSH2_SFTP_ATTRIBUTES *sftp_malloc_attr() {
    return malloc(sizeof(LIBSSH2_SFTP_ATTRIBUTES));
}

// 释放 LIBSSH2_SFTP_ATTRIBUTES
void sftp_free_attr(LIBSSH2_SFTP_ATTRIBUTES *attr) {
    free(attr);
}

// 从目录中读取一条内容
int32_t sftp_read_dir(SFTP_CONTEXT *ctx,
                      LIBSSH2_SFTP_HANDLE *hnd,
                      char *buffer, uint64_t buffer_maxlen,
                      char *longentry, uint64_t longentry_maxlen,
                      LIBSSH2_SFTP_ATTRIBUTES *attrs) {
    if(ctx == NULL) {
        return LIBSSH2_ERROR_SOCKET_NONE;
    }
    return libssh2_sftp_readdir_ex(hnd, buffer, buffer_maxlen, longentry, longentry_maxlen, attrs);
}

// 打开文件
LIBSSH2_SFTP_HANDLE *sftp_open_file(SFTP_CONTEXT *ctx, const char *path, uint32_t flag, uint32_t mode) {
    if(ctx == NULL) {
        return NULL;
    }
    return libssh2_sftp_open(ctx->sftp_session, path, flag, mode);
}

// 关闭handle
int32_t sftp_close_handle(LIBSSH2_SFTP_HANDLE *handle) {
    return libssh2_sftp_close_handle(handle);
}

// 从handle读取数据到buffer中
int64_t sftp_read(LIBSSH2_SFTP_HANDLE *handle, char *buffer, uint64_t buffer_maxlen) {
    return (int64_t) libssh2_sftp_read(handle, buffer, buffer_maxlen);
}

// 将buffer数据写入handle
int64_t sftp_write(LIBSSH2_SFTP_HANDLE *handle, char *buffer, uint64_t count) {
    return (int64_t) libssh2_sftp_write(handle, buffer, count);
}

// 删除文件
int32_t sftp_del_file(SFTP_CONTEXT *ctx, const char *filename) {
    if(ctx == NULL) {
        return LIBSSH2_ERROR_SOCKET_NONE;
    }
    return libssh2_sftp_unlink(ctx->sftp_session, filename);
}

// 删除目录
int32_t sftp_del_dir(SFTP_CONTEXT *ctx, const char *path) {
    if(ctx == NULL) {
        return LIBSSH2_ERROR_SOCKET_NONE;
    }
    return libssh2_sftp_rmdir(ctx->sftp_session, path);
}

// 创建目录
int32_t sftp_mkdir(SFTP_CONTEXT *ctx, const char *path, uint32_t mode) {
    if(ctx == NULL) {
        return LIBSSH2_ERROR_SOCKET_NONE;
    }
    return libssh2_sftp_mkdir(ctx->sftp_session, path, mode);
}

// 获取文件信息
int32_t sftp_stat(SFTP_CONTEXT *ctx, const char *path, LIBSSH2_SFTP_ATTRIBUTES *attrs) {
    if(ctx == NULL) {
        return LIBSSH2_ERROR_SOCKET_NONE;
    }
    return libssh2_sftp_stat(ctx->sftp_session, path, attrs);
}

// 获取sftp错误代码
uint32_t sftp_last_error(SFTP_CONTEXT *ctx) {
    if(ctx == NULL) {
        return LIBSSH2_FX_OK;
    }
    return libssh2_sftp_last_error(ctx->sftp_session);
}

// 获取libssh2错误代码
int32_t libssh2_last_error(SFTP_CONTEXT *ctx) {
    if(ctx == NULL) {
        return LIBSSH2_ERROR_SOCKET_NONE;
    }
    return libssh2_session_last_errno(ctx->session);
}


// 将 flags 返回为 uint32
uint32_t sftp_attrs_flags(LIBSSH2_SFTP_ATTRIBUTES *attrs) {
    return (uint32_t) attrs->flags;
}

// 将 permissions 返回为 uint32
uint32_t sftp_attrs_permissions(LIBSSH2_SFTP_ATTRIBUTES *attrs) {
    return (uint32_t) attrs->permissions;
}

// 将 uid 返回为 uint32
uint32_t sftp_attrs_uid(LIBSSH2_SFTP_ATTRIBUTES *attrs) {
    return (uint32_t) attrs->uid;
}

// 将 gid 返回为 uint32
uint32_t sftp_attrs_gid(LIBSSH2_SFTP_ATTRIBUTES *attrs) {
    return (uint32_t) attrs->gid;
}

// 将 atime 返回为 uint32
uint32_t sftp_attrs_atime(LIBSSH2_SFTP_ATTRIBUTES *attrs) {
    return (uint32_t) attrs->atime;
}

// 将 mtime 返回为 uint32
uint32_t sftp_attrs_mtime(LIBSSH2_SFTP_ATTRIBUTES *attrs) {
    return (uint32_t) attrs->mtime;
}

// 将 filesize 返回为 int64
int64_t sftp_attrs_filesize(LIBSSH2_SFTP_ATTRIBUTES *attrs) {
    return (int64_t) attrs->filesize;
}
