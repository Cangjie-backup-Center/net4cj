#include "libssh2_adapter.h"

// 创建 SFTP_CONTEXT
void *malloc_sftp_ctx() {
    return malloc(sizeof(SFTP_CONTEXT));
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

    struct sockaddr_in sin;
    ctx->socket = socket(AF_INET, SOCK_STREAM, 0);
    if (ctx->socket == LIBSSH2_INVALID_SOCKET) {
        return -1;
    }

    sin.sin_family = AF_INET;
    sin.sin_port = htons(port);
    sin.sin_addr.s_addr = inet_addr(hostname);
    if (connect(ctx->socket, (struct sockaddr *) (&sin), sizeof(struct sockaddr_in)) != 0) {
        return -1;
    }

    ctx->session = libssh2_session_init();
    if (!ctx->session) {
        return -1;
    }

    libssh2_session_set_blocking(ctx->session, 1);

    return libssh2_session_handshake(ctx->session, ctx->socket);
}

// 使用密码进行认证
int32_t sftp_auth_pass(SFTP_CONTEXT *ctx, const char *username, const char *password) {
    return libssh2_userauth_password(ctx->session, username, password);
}

// 初始化sftp session
int32_t sftp_session_init(SFTP_CONTEXT *ctx) {
    ctx->sftp_session = libssh2_sftp_init(ctx->session);
    if (!ctx->session) {
        return -1;
    }
    return 0;
}

// 关闭连接
void sftp_disconnect(SFTP_CONTEXT *ctx) {
    if (ctx->sftp_session) {
        libssh2_sftp_shutdown(ctx->sftp_session);
    }
    if (ctx->session) {
        libssh2_session_disconnect(ctx->session, "Normal Shutdown");
        libssh2_session_free(ctx->session);
    }

    if (ctx->socket != LIBSSH2_INVALID_SOCKET) {
        shutdown(ctx->socket, 2);
#ifdef WIN32
        closesocket(ctx->socket);
#else
        close(sock);
#endif
    }
}

// 上传文件
int32_t sftp_upload(SFTP_CONTEXT *ctx, const char *local_path, const char *remote_path) {
    FILE *local = fopen(local_path, "rb");
    if (!local) {
        return -1;
    }

    LIBSSH2_SFTP_HANDLE *sftp_handle = libssh2_sftp_open(ctx->sftp_session, remote_path,
                                                         LIBSSH2_FXF_WRITE | LIBSSH2_FXF_CREAT | LIBSSH2_FXF_TRUNC,
                                                         LIBSSH2_SFTP_S_IRUSR | LIBSSH2_SFTP_S_IWUSR |
                                                         LIBSSH2_SFTP_S_IRGRP | LIBSSH2_SFTP_S_IROTH);
    if (!sftp_handle) {
        fclose(local);
        return -1;
    }

    char buffer[1024];
    size_t nread;
    while ((nread = fread(buffer, 1, sizeof(buffer), local)) > 0) {
        char *ptr = buffer;
        do {
            ssize_t nwritten = libssh2_sftp_write(sftp_handle, ptr, nread);
            if (nwritten < 0) {
                libssh2_sftp_close(sftp_handle);
                fclose(local);
                return -1;
            }
            nread -= nwritten;
            ptr += nwritten;
        } while (nread);
    }

    libssh2_sftp_close(sftp_handle);
    fclose(local);
    return 0;
}

// 下载文件
int32_t sftp_download(SFTP_CONTEXT *ctx, const char *remote_path, const char *local_path) {

    LIBSSH2_SFTP_HANDLE *sftp_handle = libssh2_sftp_open(ctx->sftp_session, remote_path,
                                                         LIBSSH2_FXF_READ, 0);

    if (!sftp_handle) {
        return -1;
    }
    FILE *local = fopen(local_path, "wb");
    if (!local) {
        libssh2_sftp_close(sftp_handle);
        return -1;
    }

    char buffer[1024];
    ssize_t nread;
    while ((nread = libssh2_sftp_read(sftp_handle, buffer, sizeof(buffer))) > 0) {
        if (fwrite(buffer, 1, nread, local) != nread) {
            libssh2_sftp_close(sftp_handle);
            fclose(local);
            return -1;
        }
    }

    libssh2_sftp_close(sftp_handle);
    fclose(local);
    return 0;
}

// 打开目录
LIBSSH2_SFTP_HANDLE *sftp_open_dir(SFTP_CONTEXT *ctx, const char *path) {
    return libssh2_sftp_opendir(ctx->sftp_session, path);
}

// 关闭目录
int32_t sftp_close_dir(LIBSSH2_SFTP_HANDLE *handle) {
    return libssh2_sftp_close_handle(handle);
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
    return libssh2_sftp_readdir_ex(hnd, buffer, buffer_maxlen, longentry, longentry_maxlen, attrs);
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
