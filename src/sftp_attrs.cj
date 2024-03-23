from std import time.DateTime

foreign {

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

public class SftpAttrs {
    public SftpAttrs(
        public let flags: UInt32,
        public let filesize: Int64,
        public let uid: UInt32,
        public let gid: UInt32,
        public let permissions: UInt32,
        public let atime: UInt32,
        public let mtime: UInt32
    ) {}

    private func isType(mask: UInt32): Bool {
        return (flags & SFTP_ATTR_PERMISSIONS) != 0 && (permissions & SFTP_S_IFMT) == mask
    }

    public func isReg() {
        return this.isType(SFTP_S_IFREG)
    }

    public func isDir() {
        return this.isType(SFTP_S_IFDIR)
    }

    public func isChr() {
        return this.isType(SFTP_S_IFCHR)
    }

    public func isBlk() {
        return this.isType(SFTP_S_IFBLK)
    }

    public func isFifo() {
        return this.isType(SFTP_S_IFIFO)
    }

    public func isLink() {
        return this.isType(SFTP_S_IFLNK)
    }

    public func isSock() {
        return this.isType(SFTP_S_IFSOCK)
    }

    public func getPermissionsString() {
        let sb = StringBuilder(10)

        if (this.isDir()) {
            sb.append('d')
        } else if (this.isLink()) {
            sb.append('l')
        } else {
            sb.append('-')
        }

        if ((this.permissions & SFTP_S_IRUSR) != 0) {
            sb.append('r')
        } else {
            sb.append('-')
        }

        if ((this.permissions & SFTP_S_IWUSR) != 0) {
            sb.append('w')
        } else {
            sb.append('-')
        }

        if ((this.permissions & SFTP_S_IXUSR) != 0) {
            sb.append('x')
        } else {
            sb.append('-')
        }

        if ((this.permissions & SFTP_S_IRGRP) != 0) {
            sb.append('r')
        } else {
            sb.append('-')
        }

        if ((this.permissions & SFTP_S_IWGRP) != 0) {
            sb.append('w')
        } else {
            sb.append('-')
        }

        if ((this.permissions & SFTP_S_IXGRP) != 0) {
            sb.append('x')
        } else {
            sb.append('-')
        }

        if ((this.permissions & SFTP_S_IROTH) != 0) {
            sb.append('r')
        } else {
            sb.append('-')
        }

        if ((this.permissions & SFTP_S_IWOTH) != 0) {
            sb.append('w')
        } else {
            sb.append('-')
        }

        if ((this.permissions & SFTP_S_IXOTH) != 0) {
            sb.append('x')
        } else {
            sb.append('-')
        }

        return sb.toString()
    }

    public func getAtime(): DateTime {
        return DateTime.ofEpoch(second: Int64(atime), nanosecond: 0)
    }

    public func getMtime(): DateTime {
        return DateTime.ofEpoch(second: Int64(mtime), nanosecond: 0)
    }
}

func getSftpAttrs(ptr: CPointer<LIBSSH2_SFTP_ATTRIBUTES>) {
    unsafe {
        return SftpAttrs(
            sftp_attrs_flags(ptr),
            sftp_attrs_filesize(ptr),
            sftp_attrs_uid(ptr),
            sftp_attrs_gid(ptr),
            sftp_attrs_permissions(ptr),
            sftp_attrs_atime(ptr),
            sftp_attrs_mtime(ptr)
        )
    }
}
