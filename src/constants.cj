package sftp

type SFTP_CONTEXT = Unit
type LIBSSH2_SFTP_HANDLE = Unit
type LIBSSH2_SFTP_ATTRIBUTES = Unit

/* SFTP attribute flag bits */
const SFTP_ATTR_SIZE: UInt32 = 0x00000001
const SFTP_ATTR_UIDGID: UInt32 = 0x00000002
const SFTP_ATTR_PERMISSIONS: UInt32 = 0x00000004
const SFTP_ATTR_ACMODTIME: UInt32 = 0x00000008
const SFTP_ATTR_EXTENDED: UInt32 = 0x80000000

/* File type */
const SFTP_S_IFMT: UInt32 = 0o170000 /* type of file mask */
const SFTP_S_IFIFO: UInt32 = 0o010000 /* named pipe (fifo) */
const SFTP_S_IFCHR: UInt32 = 0o020000 /* character special */
const SFTP_S_IFDIR: UInt32 = 0o040000 /* directory */
const SFTP_S_IFBLK: UInt32 = 0o060000 /* block special */
const SFTP_S_IFREG: UInt32 = 0o100000 /* regular */
const SFTP_S_IFLNK: UInt32 = 0o120000 /* symbolic link */
const SFTP_S_IFSOCK: UInt32 = 0o140000 /* socket */

/* Read, write, execute by owner */
const SFTP_S_IRWXU: UInt32 = 0o000700
const SFTP_S_IRUSR: UInt32 = 0o000400 /* R for owner */
const SFTP_S_IWUSR: UInt32 = 0o000200 /* W for owner */
const SFTP_S_IXUSR: UInt32 = 0o000100 /* X for owner */

/* Read, write, execute by group */
const SFTP_S_IRWXG: UInt32 = 0o000070
const SFTP_S_IRGRP: UInt32 = 0o000040 /* R for group */
const SFTP_S_IWGRP: UInt32 = 0o000020 /* W for group */
const SFTP_S_IXGRP: UInt32 = 0o000010 /* X for group */

/* Read, write, execute by others */
const SFTP_S_IRWXO: UInt32 = 0o000007
const SFTP_S_IROTH: UInt32 = 0o000004 /* R for other */
const SFTP_S_IWOTH: UInt32 = 0o000002 /* W for other */
const SFTP_S_IXOTH: UInt32 = 0o000001 /* X for other */

/* SFTP File Transfer Flags -- (e.g. flags parameter to sftp_open_file()) 
 * APPEND doesn't have any effect on OpenSSH servers */
const LIBSSH2_FXF_READ: UInt32 = 0x00000001
const LIBSSH2_FXF_WRITE: UInt32 = 0x00000002
const LIBSSH2_FXF_APPEND: UInt32 = 0x00000004
const LIBSSH2_FXF_CREAT: UInt32 = 0x00000008
const LIBSSH2_FXF_TRUNC: UInt32 = 0x00000010
const LIBSSH2_FXF_EXCL: UInt32 = 0x00000020

/* SFTP Status Codes (returned by libssh2_sftp_last_error() ) */
const LIBSSH2_FX_OK                     :UInt32 =  0
const LIBSSH2_FX_EOF                    :UInt32 =  1
const LIBSSH2_FX_NO_SUCH_FILE           :UInt32 =  2
const LIBSSH2_FX_PERMISSION_DENIED      :UInt32 =  3
const LIBSSH2_FX_FAILURE                :UInt32 =  4
const LIBSSH2_FX_BAD_MESSAGE            :UInt32 =  5
const LIBSSH2_FX_NO_CONNECTION          :UInt32 =  6
const LIBSSH2_FX_CONNECTION_LOST        :UInt32 =  7
const LIBSSH2_FX_OP_UNSUPPORTED         :UInt32 =  8
const LIBSSH2_FX_INVALID_HANDLE         :UInt32 =  9
const LIBSSH2_FX_NO_SUCH_PATH           :UInt32 =  10
const LIBSSH2_FX_FILE_ALREADY_EXISTS    :UInt32 =  11
const LIBSSH2_FX_WRITE_PROTECT          :UInt32 =  12
const LIBSSH2_FX_NO_MEDIA               :UInt32 =  13
const LIBSSH2_FX_NO_SPACE_ON_FILESYSTEM :UInt32 =  14
const LIBSSH2_FX_QUOTA_EXCEEDED         :UInt32 =  15
const LIBSSH2_FX_UNKNOWN_PRINCIPLE      :UInt32 =  16 /* Initial mis-spelling */
const LIBSSH2_FX_UNKNOWN_PRINCIPAL      :UInt32 =  16
const LIBSSH2_FX_LOCK_CONFlICT          :UInt32 =  17 /* Initial mis-spelling */
const LIBSSH2_FX_LOCK_CONFLICT          :UInt32 =  17
const LIBSSH2_FX_DIR_NOT_EMPTY          :UInt32 =  18
const LIBSSH2_FX_NOT_A_DIRECTORY        :UInt32 =  19
const LIBSSH2_FX_INVALID_FILENAME       :UInt32 =  20
const LIBSSH2_FX_LINK_LOOP              :UInt32 =  21

/* Error Codes (defined by libssh2) */
const LIBSSH2_ERROR_NONE: Int32 = 0
const LIBSSH2_ERROR_SFTP_PROTOCOL: Int32 = -31
