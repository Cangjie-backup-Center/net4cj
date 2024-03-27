from std import time.DateTime

public class SftpAttrs <: ToString {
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

    public override func toString() {
        return "${getPermissionsString()}\t${filesize}\t${getAtime()}\t${getMtime()}"
    }

    static func of(ptr: CPointer<LIBSSH2_SFTP_ATTRIBUTES>): SftpAttrs {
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
}
