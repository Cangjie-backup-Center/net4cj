package hnu.commons.net.ftp

from std import time.*
from std import format.*
from std import io.InputStream
from std import io.OutputStream

/**
 * The FTPFile class is used to represent information about files stored on an FTP server.
 *
 * @see FTPFileEntryParser
 * @see FTPClient#listFiles
 */
public class FTPFile {

    private static let serialVersionUID: Int64 = 9010790363003271996

    /** A constant indicating an FTPFile is a file. */
    public static let FILE_TYPE: Int64 = 0

    /** A constant indicating an FTPFile is a directory. */
    public static let DIRECTORY_TYPE: Int64 = 1

    /** A constant indicating an FTPFile is a symbolic link. */
    public static let SYMBOLIC_LINK_TYPE: Int64 = 2

    /** A constant indicating an FTPFile is of unknown type. */
    public static let UNKNOWN_TYPE: Int64 = 3

    /** A constant indicating user access permissions. */
    public static let USER_ACCESS: Int64 = 0

    /** A constant indicating group access permissions. */
    public static let GROUP_ACCESS: Int64 = 1

    /** A constant indicating world access permissions. */
    public static let WORLD_ACCESS: Int64 = 2

    /** A constant indicating file/directory read permission. */
    public static let READ_PERMISSION: Int64 = 0

    /** A constant indicating file/directory write permission. */
    public static let WRITE_PERMISSION: Int64 = 1

    /** A constant indicating file execute permission or directory listing permission. */
    public static let EXECUTE_PERMISSION: Int64 = 2

    private var _type: Int64 = UNKNOWN_TYPE

    /** 0 is invalid as a link count. */
    private var hardLinkCount: Int64

    /** 0 is valid, so use -1. */
    private var size: Int64 = -1
    private var rawListing: String
    private var user: String = ""
    private var group: String = ""
    private var name: String
    private var link: String

    // TODO Consider changing internal representation to java.time.
    //仓颉没有calender类型，用datatime代替
    private var calendar: ?DateTime

    /** If this is null, then list entry parsing failed. */
    // e.g. _permissions[USER_ACCESS][READ_PERMISSION]

    private let permissions: ?Array<Array<Bool>>

    
    public init() {
        this.rawListing = ""
        this.calendar = DateTime.now()
        this.permissions = None     
        this.hardLinkCount = 0
        this.name = ""
        this.link = ""
    }
    

    /**
     * Constructor for use by {@link FTPListParseEngine} only. Used to create FTPFile entries for failed parses
     *
     * @param rawListing line that could not be parsed.
     * @since 3.4
     */
    public init(RawListing: String) {
        this.rawListing = RawListing
        this.calendar = DateTime.now()
        this.permissions = None     
        this.hardLinkCount = 0
        this.name = ""
        this.link = ""
    }

    private func formatType(): Char {
       match (_type) {
        case 0 => return '-'
        case 1 => return 'd'
        case 2 => return 'l'
        case _ => return '?'
        }
    }

    /**
     * Gets the name of the group owning the file. Sometimes this will be a string representation of the group number.
     *
     * @return The name of the group owning the file.
     */
    public func getGroup(): String {
        return group
    }

    /**
     * Gets the number of hard links to this file. This is not to be confused with symbolic links.
     *
     * @return The number of hard links to this file.
     */
    public func getHardLinkCount(): Int64 {
        return hardLinkCount
    }

    /**
     * If the FTPFile is a symbolic link, this method returns the name of the file being pointed to by the symbolic link.
     * Otherwise, it returns {@code null}.
     *
     * @return The file pointed to by the symbolic link ({@code null} if the FTPFile is not a symbolic link).
     */
    public func getLink(): String {
        return link
    }

    /**
     * Gets the name of the file.
     *
     * @return The name of the file.
     */
    public func getName(): String {
        return name
    }

    /**
     * Gets the original FTP server raw listing used to initialize the FTPFile.
     *
     * @return The original FTP server raw listing used to initialize the FTPFile.
     */
    public func getRawListing(): String {
        return rawListing
    }

    /**
     * Gets the file size in bytes.
     *
     * @return The file size in bytes.
     */
    public func getSize(): Int64 {
        return size
    }

    /**
     * Gets the file timestamp. This usually the last modification time.
     *
     * @return A Calendar instance representing the file timestamp.
     */
    public func getTimestamp(): ?DateTime {
        return calendar.getOrThrow()
    }

    /**
     * Gets the file timestamp. This usually the last modification time.
     *
     * @return A Calendar instance representing the file timestamp.
     * @since 3.9.0
     */
    //仓颉没有instant类型，这里用datatime类型代替
    public func getTimestampInstant(): ?DateTime {
        if (calendar == None) {
            return None
        }
        return calendar.getOrThrow()
    }
    

    /**
     * Gets the type of the file (one of the {@code _TYPE} constants), e.g., if it is a directory, a regular file, or a symbolic link.
     *
     * @return The type of the file.
     */
    public func getType(): Int64 {
        return _type
    }

    /**
     * Gets the name of the user owning the file. Sometimes this will be a string representation of the user number.
     *
     * @return The name of the user owning the file.
     */
    public func getUser(): String {
        return user
    }

    /**
     * Tests if the given access group (one of the {@code _ACCESS} constants) has the given access permission (one of the {@code _PERMISSION}
     * constants) to the file.
     *
     * @param access     The access group (one of the {@code _ACCESS} constants)
     * @param permission The access permission (one of the {@code _PERMISSION} constants)
     * @throws ArrayIndexOutOfBoundsException if either of the parameters is out of range
     * @return {@code true} if {@link #isValid()} is {@code true} and the associated permission is set; {@code false} otherwise.
     */
    public func hasPermission(access: Int64, permission: Int64): Bool {
        if (permissions == None) {
            return false
        }
        return permissions.getOrThrow()[access][permission]
    }

    /**
     * Tests if the file is a directory.
     *
     * @return {@code true} if the file is of type {@code DIRECTORY_TYPE}, {@code false} if not.
     */
    public func isDirectory(): Bool {
        return _type == DIRECTORY_TYPE
    }

    /**
     * Tests if the file is a regular file.
     *
     * @return {@code true} if the file is of type {@code FILE_TYPE}, {@code false} if not.
     */
    public func isFile(): Bool {
        return _type == FILE_TYPE
    }

    /**
     * Tests if the file is a symbolic link.
     *
     * @return {@code true} if the file is of type {@code SYMBOLIC_LINK_TYPE}, {@code false} if not.
     */
    public func isSymbolicLink(): Bool {
        return _type == SYMBOLIC_LINK_TYPE
    }

    /**
     * Tests if the type of the file is unknown.
     *
     * @return {@code true} if the file is of type {@code UNKNOWN_TYPE}, {@code false} if not.
     */
    public func isUnknown(): Bool {
        return _type == UNKNOWN_TYPE
    }

    /**
     * Tests whether an entry is valid or not. If the entry is invalid, only the {@link #getRawListing()} method will be useful. Other methods may fail.
     *
     * Used in conjunction with list parsing that preserves entries that failed to parse.
     *
     * @see FTPClientConfig#setUnparseableEntries(boolean)
     * @return {@code true} if the entry is valid; {@code false} otherwise
     * @since 3.4
     */
    public func isValid(): Bool {
        return permissions != None
    }

    private func permissionToString(access: Int64): String {
        let  sb = StringBuilder()
        if (hasPermission(access, READ_PERMISSION)) {
            sb.append('r')
        } else {
            sb.append('-')
        }
        if (hasPermission(access, WRITE_PERMISSION)) {
            sb.append('w')
        } else {
            sb.append('-')
        }
        if (hasPermission(access, EXECUTE_PERMISSION)) {
            sb.append('x')
        } else {
            sb.append('-')
        }
        return sb.toString()
    }

    private func readObject(In: InputStream): Unit {
        throw UnsupportedOperationException("Serialization is not supported")
    }

    /**
     * Sets the name of the group owning the file. This may be a string representation of the group number.
     *
     * @param group The name of the group owning the file.
     */
    public func setGroup(group: String): Unit {
        this.group = group
    }

    /**
     * Sets the number of hard links to this file. This is not to be confused with symbolic links.
     *
     * @param links The number of hard links to this file.
     */
    public func setHardLinkCount(links: Int64): Unit {
        this.hardLinkCount = links
    }

    /**
     * If the FTPFile is a symbolic link, use this method to set the name of the file being pointed to by the symbolic link.
     *
     * @param link The file pointed to by the symbolic link.
     */
    public func setLink(link: String): Unit {
        this.link = link
    }

    /**
     * Sets the name of the file.
     *
     * @param name The name of the file.
     */
    public func setName(name: String): Unit {
        this.name = name
    }

    /**
     * Sets if the given access group (one of the {@code _ACCESS} constants) has the given access permission (one of the {@code _PERMISSION}
     * constants) to the file.
     *
     * @param access     The access group (one of the {@code _ACCESS} constants)
     * @param permission The access permission (one of the {@code _PERMISSION} constants)
     * @param value      {@code true} if permission is allowed, {@code false} if not.
     * @throws ArrayIndexOutOfBoundsException if either of the parameters is out of range
     */
    public func setPermission(access: Int64, permission: Int64, value: Bool): Unit {
        // TODO: only allow permission setting if file is valid
        permissions.getOrThrow()[access][permission] = value
    }

    /**
     * Sets the original FTP server raw listing from which the FTPFile was created.
     *
     * @param rawListing The raw FTP server listing.
     */
    public func setRawListing(rawListing: String): Unit {
        this.rawListing = rawListing
    }

    /**
     * Sets the file size in bytes.
     *
     * @param size The file size in bytes.
     */
    public func setSize(size: Int64): Unit {
        this.size = size
    }

    /**
     * Sets the file timestamp. This usually the last modification time. The parameter is not cloned, so do not alter its value after calling this method.
     *
     * @param date A Calendar instance representing the file timestamp.
     */
    public func setTimestamp(date: DateTime): Unit {
        this.calendar = date
    }

    /**
     * Sets the type of the file ({@code DIRECTORY_TYPE}, {@code FILE_TYPE}, etc.).
     *
     * @param type The integer code representing the type of the file.
     */
    public func setType(Type: Int64): Unit {
        this._type = Type
    }

    /**
     * Sets the name of the user owning the file. This may be a string representation of the user number;
     *
     * @param user The name of the user owning the file.
     */
    public func setUser(user: String): Unit {
        this.user = user
    }

    /**
     * Gets a string representation of the FTPFile information. This currently mimics the Unix listing format. This method uses the time zone of the Calendar
     * entry, which is the server time zone (if one was provided) otherwise it is the local time zone.
     * <p>
     * Note: if the instance is not valid {@link #isValid()}, no useful information can be returned. In this case, use {@link #getRawListing()} instead.
     * </p>
     *
     * @return A string representation of the FTPFile information.
     * @since 3.0
     */
    public func toFormattedString(): String {
        return toFormattedString(None)
    }

    /**
     * Gets a string representation of the FTPFile information. This currently mimics the Unix listing format. This method allows the Calendar time zone to be
     * overridden.
     * <p>
     * Note: if the instance is not valid {@link #isValid()}, no useful information can be returned. In this case, use {@link #getRawListing()} instead.
     * </p>
     *
     * @param timezone the time zone to use for displaying the time stamp If {@code null}, then use the Calendar ({@link #getTimestamp()}) entry
     * @return A string representation of the FTPFile information.
     * @since 3.4
     */
    public func toFormattedString(timezone: ?String): String {

        if (!isValid()) {
            return "[Invalid: could not parse file entry]"
        }
        let sb = StringBuilder()
        try  {
            sb.append(formatType())
            sb.append(permissionToString(USER_ACCESS))
            sb.append(permissionToString(GROUP_ACCESS))
            sb.append(permissionToString(WORLD_ACCESS))    
            /*
            fmt.format(" %4d", Integer.valueOf(getHardLinkCount()))
            fmt.format(" %-8s %-8s", getUser(), getGroup())
            fmt.format(" %8d", Long.valueOf(getSize()))

            Calendar timestamp = getTimestamp()
            if (timestamp != null) {
                if (timezone != null) {
                    final TimeZone newZone = TimeZone.getTimeZone(timezone)
                    if (!newZone.equals(timestamp.getTimeZone())) {
                        final Date original = timestamp.getTime()
                        final Calendar newStamp = Calendar.getInstance(newZone)
                        newStamp.setTime(original)
                        timestamp = newStamp
                    }
                }
                fmt.format(" %1$tY-%1$tm-%1$td", timestamp)
                // Only display time units if they are present
                if (timestamp.isSet(Calendar.HOUR_OF_DAY)) {
                    fmt.format(" %1$tH", timestamp)
                    if (timestamp.isSet(Calendar.MINUTE)) {
                        fmt.format(":%1$tM", timestamp)
                        if (timestamp.isSet(Calendar.SECOND)) {
                            fmt.format(":%1$tS", timestamp)
                            if (timestamp.isSet(Calendar.MILLISECOND)) {
                                fmt.format(".%1$tL", timestamp)
                            }
                        }
                    }
                    fmt.format(" %1$tZ", timestamp)
                }
            }
            */
            sb.append(' ')
            sb.append(getName())

        } catch (e : Exception) {
            // None
        }

        return sb.toString()
    }

    /*
     * Serialization is unnecessary for this class. Reject attempts to do so until such time as the Serializable attribute can be dropped.
     */

    /**
     * Gets a string representation of the FTPFile information.
     * Delegates to {@link #getRawListing()}
     *
     * @see #getRawListing()
     * @return A string representation of the FTPFile information.
     */
    public func toString(): String {
        return getRawListing()
    }

    private func writeObject(out: OutputStream): Unit {
        throw UnsupportedOperationException("Serialization is not supported")
    }

}
