type SFTP_CONTEXT = Unit
type LIBSSH2_SFTP_HANDLE = Unit
type LIBSSH2_SFTP_ATTRIBUTES = Unit

/* SFTP attribute flag bits */
let SFTP_ATTR_SIZE: UInt32 = 0x00000001
let SFTP_ATTR_UIDGID: UInt32 = 0x00000002
let SFTP_ATTR_PERMISSIONS: UInt32 = 0x00000004
let SFTP_ATTR_ACMODTIME: UInt32 = 0x00000008
let SFTP_ATTR_EXTENDED: UInt32 = 0x80000000

/* File type */
let SFTP_S_IFMT: UInt32 = 0o170000 /* type of file mask */
let SFTP_S_IFIFO: UInt32 = 0o010000 /* named pipe (fifo) */
let SFTP_S_IFCHR: UInt32 = 0o020000 /* character special */
let SFTP_S_IFDIR: UInt32 = 0o040000 /* directory */
let SFTP_S_IFBLK: UInt32 = 0o060000 /* block special */
let SFTP_S_IFREG: UInt32 = 0o100000 /* regular */
let SFTP_S_IFLNK: UInt32 = 0o120000 /* symbolic link */
let SFTP_S_IFSOCK: UInt32 = 0o140000 /* socket */

/* Read, write, execute by owner */
let SFTP_S_IRUSR: UInt32 = 0o000400 /* R for owner */
let SFTP_S_IWUSR: UInt32 = 0o000200 /* W for owner */
let SFTP_S_IXUSR: UInt32 = 0o000100 /* X for owner */

/* Read, write, execute by group */
let SFTP_S_IRGRP: UInt32 = 0o000040 /* R for group */
let SFTP_S_IWGRP: UInt32 = 0o000020 /* W for group */
let SFTP_S_IXGRP: UInt32 = 0o000010 /* X for group */

/* Read, write, execute by others */
let SFTP_S_IROTH: UInt32 = 0o000004 /* R for other */
let SFTP_S_IWOTH: UInt32 = 0o000002 /* W for other */
let SFTP_S_IXOTH: UInt32 = 0o000001 /* X for other */

/* SFTP File Transfer Flags -- (e.g. flags parameter to sftp_open_file()) 
 * APPEND doesn't have any effect on OpenSSH servers */
let LIBSSH2_FXF_READ: UInt32 = 0x00000001
let LIBSSH2_FXF_WRITE: UInt32 = 0x00000002
let LIBSSH2_FXF_APPEND: UInt32 = 0x00000004
let LIBSSH2_FXF_CREAT: UInt32 = 0x00000008
let LIBSSH2_FXF_TRUNC: UInt32 = 0x00000010
let LIBSSH2_FXF_EXCL: UInt32 = 0x00000020
