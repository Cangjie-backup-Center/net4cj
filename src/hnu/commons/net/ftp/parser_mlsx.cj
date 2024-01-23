package hnu.commons.net.ftp

/**
 * Parser class for MSLT and MLSD replies. See RFC 3659.
 * <p>
 * Format is as follows:
 * </p>
 *
 * <pre>
 * entry            = [ facts ] SP pathname
 * facts            = 1*( fact ";" )
 * fact             = factname "=" value
 * factname         = "Size" / "Modify" / "Create" /
 *                    "Type" / "Unique" / "Perm" /
 *                    "Lang" / "Media-Type" / "CharSet" /
 * os-depend-fact / local-fact
 * os-depend-fact   = {IANA assigned OS name} "." token
 * local-fact       = "X." token
 * value            = *SCHAR
 *
 * Sample os-depend-fact:
 * UNIX.group=0;UNIX.mode=0755;UNIX.owner=0;
 * </pre>
 * <p>
 * A single control response entry (MLST) is returned with a leading space; multiple (data) entries are returned without any leading spaces. The parser requires
 * that the leading space from the MLST entry is removed. MLSD entries can begin with a single space if there are no facts.
 * </p>
 *
 */
public class MLSxEntryParser <: FTPFileEntryParserImpl {

    // This class is immutable, so a single instance can be shared.
    private static let INSTANCE = MLSxEntryParser()

    private static let UNIX_GROUPS: Array<Int64> = [ // Groups in order of mode digits
        FTPFile.USER_ACCESS, FTPFile.GROUP_ACCESS, FTPFile.WORLD_ACCESS]

    private static let UNIX_PERMS: Array<Array<Int64>> = [ // perm bits, broken down by octal int value
        /* 0 */ [], /* 1 */ [FTPFile.EXECUTE_PERMISSION], /* 2 */ [FTPFile.WRITE_PERMISSION],
        /* 3 */ [FTPFile.EXECUTE_PERMISSION, FTPFile.WRITE_PERMISSION], /* 4 */ [FTPFile.READ_PERMISSION],
        /* 5 */ [FTPFile.READ_PERMISSION, FTPFile.EXECUTE_PERMISSION], /* 6 */ [FTPFile.READ_PERMISSION, FTPFile.WRITE_PERMISSION],
        /* 7 */ [FTPFile.READ_PERMISSION, FTPFile.WRITE_PERMISSION, FTPFile.EXECUTE_PERMISSION]
    ]

    private static func typeToInt(t: String): Int64 {
        return match (t) {
            case "file" => FTPFile.FILE_TYPE
            case "cdir" | "pdir" | "dir" => FTPFile.DIRECTORY_TYPE
            case _ => FTPFile.UNKNOWN_TYPE
        }
    }

    private init() {}

    public static func getInstance() {
        return INSTANCE
    }

    public static func parseEntry(entry: String) {
        return INSTANCE.parseFTPEntry(entry)
    }

    /**
     * Parse a GMT time stamp of the form yyyyMMDDHHMMSS[.sss]
     *
     * @param timestamp the date-time to parse
     * @return a Calendar entry, may be {@code null}
     */
    public static func parseGMTDateTime(timestamp: String): ?DateTime {
        let dateFormat: String= if (timestamp.contains(".")) {
            "yyyyMMddHHmmss.SSS"
        } else {
            "yyyyMMddHHmmss"
        }

        try {
            return DateTime.parse("${timestamp} GMT+0", "${dateFormat} Z")
        } catch (_: TimeParseException) {
            return None
        }
    }

    // perm-fact = "Perm" "=" *pvals
    // pvals = "a" / "c" / "d" / "e" / "f" /
    // "l" / "m" / "p" / "r" / "w"
    private func doUnixPerms(file: FTPFile, valueLowerCase: String): Unit {
        for (c in valueLowerCase) {
            // TODO these are mostly just guesses at present
            match (c) {
                case b'a' => // (file) may APPEnd
                    file.setPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION, true)
                case b'c' => // (dir) files may be created in the dir
                    file.setPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION, true)
                case b'd' => // deletable
                    file.setPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION, true)
                case b'e' => // (dir) can change to this dir
                    file.setPermission(FTPFile.USER_ACCESS, FTPFile.READ_PERMISSION, true)
                case b'f' => () // (file) renamable
                // ?? file.setPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION, true);
                case b'l' => // (dir) can be listed
                    file.setPermission(FTPFile.USER_ACCESS, FTPFile.EXECUTE_PERMISSION, true)
                case b'm' => // (dir) can create directory here
                    file.setPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION, true)
                case b'p' => // (dir) entries may be deleted
                    file.setPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION, true)
                case b'r' => // (files) file may be RETRieved
                    file.setPermission(FTPFile.USER_ACCESS, FTPFile.READ_PERMISSION, true)
                case b'w' => // (files) file may be STORed
                    file.setPermission(FTPFile.USER_ACCESS, FTPFile.WRITE_PERMISSION, true)
                case _ => ()
                // ignore unexpected flag for now.
            } // switch
        } // each char
    }

    public override func parseFTPEntry(entry: String): ?FTPFile {
        if (entry.startsWith(" ")) { // leading space means no facts are present
            if (entry.size > 1) { // is there a path name?
                let file = FTPFile()
                file.setRawListing(entry)
                file.setName(entry[1..])
                return file
            }
            return None // Invalid - no pathname
        }

        let parts = entry.split(" ", 2) // Path may contain space
        if (parts.size != 2 || parts[1].isEmpty()) {
            return None // no space found or no file name
        }

        let factList = parts[0]
        if (!factList.endsWith(";")) {
            return None
        }

        let file = FTPFile()
        file.setRawListing(entry)
        file.setName(parts[1])
        let facts = factList.split(";",removeEmpty:true)
        let hasUnixMode = parts[0].toAsciiLower().contains("unix.mode=")
        for (fact in facts) {
            let factparts = fact.split("=", -1); // Don't drop empty values
            // Sample missing permission
            // drwx------   2 mirror   mirror       4096 Mar 13  2010 subversion
            // modify=20100313224553;perm=;type=dir;unique=811U282598;UNIX.group=500;UNIX.mode=0700;UNIX.owner=500; subversion
            if (factparts.size != 2) {
                return None // invalid - there was no "=" sign
            }
            let factname = factparts[0].toAsciiLower()
            let factvalue = factparts[1]
            if (factvalue.isEmpty()) {
                continue; // nothing to see here
            }
            let valueLowerCase = factvalue.toAsciiLower()
            if ("size" == factname || "sizd" == factname) {
                file.setSize(Int64.parse(factvalue))
            } else if ("modify" == factname) {
                let parsed = parseGMTDateTime(factvalue)
                match (parsed) {
                    case Some(parsed) => file.setTimestamp(parsed)
                    case None => return None
                }
            } else if ("type" == factname) {
                file.setType(typeToInt(valueLowerCase))
            } else if (factname.startsWith("unix.")) {
                let unixfact = factname["unix.".size..].toAsciiLower()
                if ("group" == unixfact) {
                    file.setGroup(factvalue)
                } else if ("owner" == unixfact) {
                    file.setUser(factvalue)
                } else if ("mode" == unixfact) { // e.g. 0[1]755
                    let off = factvalue.size - 3; // only parse last 3 digits
                    for (i in 0..3) {
                        let ch = Int64(factvalue[off + i]) - Int64(b'0')
                        if (ch >= 0 && ch <= 7) { // Check it's valid octal
                            for (p in UNIX_PERMS[ch]) {
                                file.setPermission(UNIX_GROUPS[i], p, true)
                            }
                        } else {
                            // TODO should this cause failure, or can it be reported somehow?
                        }
                    } // digits
                } // mode
            } // unix.
                    else if (!hasUnixMode && "perm" == factname) { // skip if we have the UNIX.mode
                doUnixPerms(file, valueLowerCase)
            } // process "perm"
        } // each fact
        return file
    }
}
