package sftp

/**
 * @file 关于SFTP文件属性SftAttrs的声明。
 */
from std import time.DateTime

/**
 * SFTP文件属性
 */
public class SftpAttrs <: ToString {

    /**文件或目录的权限标志*/
    public let flags: UInt32
    /**文件的大小，单位为字节*/
    public let filesize: Int64
    /**用户的身份标识*/
    public let uid: UInt32
    /**组的身份标识*/
    public let gid: UInt32
    /**文件或目录的访问权限*/
    public let permissions: UInt32
    /**最后访问时间，单位为秒*/
    public let atime: UInt32
    /**最后修改时间，单位为秒*/
    public let mtime: UInt32

    /**
     * 用于初始化SftpAttrs对象。
     *
     * @param flags 文件或目录的权限标志
     * @param filesize 文件的大小，单位为字节
     * @param uid 用户的身份标识
     * @param gid 组的身份标识
     * @param permissions 文件或目录的访问权限
     * @param atime 最后访问时间，单位为秒
     * @param mtime: 最后修改时间，单位为秒
     */
    public init(
        flags: UInt32,
        filesize: Int64,
        uid: UInt32,
        gid: UInt32,
        permissions: UInt32,
        atime: UInt32,
        mtime: UInt32
    ) {
        this.flags = flags
        this.filesize = filesize
        this.uid = uid
        this.gid = gid
        this.permissions = permissions
        this.atime = atime
        this.mtime = mtime
    }

    /**
     * 判断文件的类型是否与给定的掩码匹配。
     * @param mask 表示文件类型的掩码
     * @return 如果文件具有执行权限且类型与掩码匹配，则返回true；否则返回false
     */
    private func isType(mask: UInt32): Bool {
        return (flags & SFTP_ATTR_PERMISSIONS) != 0 && (permissions & SFTP_S_IFMT) == mask
    }

    /**
     * 识别文件类型为普通类型。
     * @return 如果文件具有执行权限且类型为普通文件，则返回true；否则返回false
     */
    public func isReg() {
        return this.isType(SFTP_S_IFREG)
    }

    /**
     * 识别文件类型为目录类型。
     * @return 如果文件具有执行权限且类型为目录，则返回true；否则返回false
     */
    public func isDir() {
        return this.isType(SFTP_S_IFDIR)
    }

    /**
     * 识别文件类型为字符设备类型。
     * @return 如果文件具有执行权限且类型为字符设备，则返回true；否则返回false
     */
    public func isChr() {
        return this.isType(SFTP_S_IFCHR)
    }

    /**
     * 识别文件类型为块设备类型。
     * @return 如果文件具有执行权限且类型为块设备，则返回true；否则返回false
     */
    public func isBlk() {
        return this.isType(SFTP_S_IFBLK)
    }

    /**
     * 识别文件类型为fifo文件类型。
     * @return 如果文件具有执行权限且类型为fifo文件，则返回true；否则返回false
     */
    public func isFifo() {
        return this.isType(SFTP_S_IFIFO)
    }

    /**
     * 识别文件类型为符号链接文件类型。
     * @return 如果文件具有执行权限且类型为符号链接文件，则返回true；否则返回false
     */
    public func isLink() {
        return this.isType(SFTP_S_IFLNK)
    }

    /**
     * 识别文件类型为字符设备类型。
     * @return 如果文件具有执行权限且类型为字符设备，则返回true；否则返回false
     */
    public func isSock() {
        return this.isType(SFTP_S_IFSOCK)
    }

    /**
     *
     * 生成文件或目录的权限字符串。\n
     * 生成的字符串第0位用'd'、'l'、'-'来区分文件为目录、链接还是其他文件。\n
     * 然后分别用三位字符表示用户、组、其他用户的读、写、执行权限。
     * @return 表示所给文件或目录权限的字符串
     */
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

    /**
     * 获取最后访问时间。
     * @return 根据文件或目录的访问时间构造的DateTime实例
     * @throws ArithmeticException atime超过DateTime的表示范围
     */
    public func getAtime(): DateTime {
        return DateTime.ofEpoch(second: Int64(atime), nanosecond: 0)
    }

    /**
     * 获取最后修改时间。
     * @return 根据文件或目录的修改时间构造的DateTime实例
     * @throws ArithmeticException mtime超过DateTime的表示范围
     */
    public func getMtime(): DateTime {
        return DateTime.ofEpoch(second: Int64(mtime), nanosecond: 0)
    }

    /**
     * 生成文件或目录的属性字符串。格式为"权限\t文件大小\t最后访问时间\t最后修改时间"。
     * @return 文件或目录的属性字符串
     * @throws ArithmeticException atime或mtime超过DateTime的表示范围
     */
    public override func toString() {
        return "${getPermissionsString()}\t${filesize}\t${getAtime()}\t${getMtime()}"
    }

    /**
     * 从已有的LIBSSH2_SFTP_ATTRIBUTES实例生成SftpAttrs
     * @param ptr 指向已有的LIBSSH2_SFTP_ATTRIBUTES实例的指针
     * @return 根据LIBSSH2_SFTP_ATTRIBUTES实例生成的SftpAttrs
     */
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
