#ifndef LIBSSH2_ADAPTER_H
#define LIBSSH2_ADAPTER_H

#include <libssh2.h>
#include <libssh2_sftp.h>

#ifdef WIN32
#include <winsock2.h>
#else
#include <netinet/in.h>
#include <arpa/inet.h>
#include <sys/socket.h>
#define closesocket close
#endif

#include <stdlib.h>

typedef struct
{
    libssh2_socket_t socket;
    LIBSSH2_SESSION *session;
    LIBSSH2_SFTP *sftp_session;
} SFTP_CONTEXT;

// 创建 SFTP_CONTEXT
void *malloc_sftp_ctx();

// 释放 SFTP_CONTEXT
void free_sftp_ctx(SFTP_CONTEXT *ctx);

// libssh2 的全局初始化
int32_t init_libssh2();

// 清理 libssh2 的全局资源
void exit_libssh2();

// 连接 sftp 服务器
int32_t sftp_connect(SFTP_CONTEXT *ctx, const char *hostname, uint16_t port);

// 使用密码进行认证
int32_t sftp_auth_pass(SFTP_CONTEXT *ctx, const char *username, const char *password);

// 初始化sftp session
int32_t sftp_session_init(SFTP_CONTEXT *ctx);

// 关闭连接
void sftp_disconnect(SFTP_CONTEXT *ctx);

// 打开目录
LIBSSH2_SFTP_HANDLE *sftp_open_dir(SFTP_CONTEXT *ctx, const char *path);

// 创建 LIBSSH2_SFTP_ATTRIBUTES
LIBSSH2_SFTP_ATTRIBUTES *sftp_malloc_attr();

// 释放 LIBSSH2_SFTP_ATTRIBUTES
void sftp_free_attr(LIBSSH2_SFTP_ATTRIBUTES *attr);

// 从目录中读取一条内容
int32_t sftp_read_dir(SFTP_CONTEXT *ctx,
                      LIBSSH2_SFTP_HANDLE *hnd,
                      char *buffer, uint64_t buffer_maxlen,
                      char *longentry, uint64_t longentry_maxlen,
                      LIBSSH2_SFTP_ATTRIBUTES *attrs);

// 打开文件
LIBSSH2_SFTP_HANDLE *sftp_open_file(SFTP_CONTEXT *ctx, const char *path, uint32_t flag, uint32_t mode);

// 关闭handle
int32_t sftp_close_handle(LIBSSH2_SFTP_HANDLE *handle);

// 从handle读取数据到buffer中
int64_t sftp_read(LIBSSH2_SFTP_HANDLE *handle, char *buffer, uint64_t buffer_maxlen);

// 将buffer数据写入handle
int64_t sftp_write(LIBSSH2_SFTP_HANDLE *handle, char *buffer, uint64_t count);

// 删除文件
int32_t sftp_del_file(SFTP_CONTEXT *ctx, const char *filename);

// 删除目录
int32_t sftp_del_dir(SFTP_CONTEXT *ctx, const char *path);

// 创建目录
int32_t sftp_mkdir(SFTP_CONTEXT *ctx, const char *path, uint32_t mode);

// 获取文件信息
int32_t sftp_stat(SFTP_CONTEXT *ctx, const char *path, LIBSSH2_SFTP_ATTRIBUTES *attrs);

// 获取sftp错误代码
uint32_t sftp_last_error(SFTP_CONTEXT *ctx);

// 获取libssh2错误代码
int32_t libssh2_last_error(SFTP_CONTEXT *ctx);

// 将 flags 返回为 uint32
uint32_t sftp_attrs_flags(LIBSSH2_SFTP_ATTRIBUTES *attrs);

// 将 permissions 返回为 uint32
uint32_t sftp_attrs_permissions(LIBSSH2_SFTP_ATTRIBUTES *attrs);

// 将 uid 返回为 uint32
uint32_t sftp_attrs_uid(LIBSSH2_SFTP_ATTRIBUTES *attrs);

// 将 gid 返回为 uint32
uint32_t sftp_attrs_gid(LIBSSH2_SFTP_ATTRIBUTES *attrs);

// 将 atime 返回为 uint32
uint32_t sftp_attrs_atime(LIBSSH2_SFTP_ATTRIBUTES *attrs);

// 将 mtime 返回为 uint32
uint32_t sftp_attrs_mtime(LIBSSH2_SFTP_ATTRIBUTES *attrs);

// 将 filesize 返回为 int64
int64_t sftp_attrs_filesize(LIBSSH2_SFTP_ATTRIBUTES *attrs);

#endif // LIBSSH2_ADAPTER_H
