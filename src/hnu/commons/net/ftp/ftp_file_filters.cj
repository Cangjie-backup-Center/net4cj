package hnu.commons.net.ftp

public class FTPFileFilters {
    public static let ALL = {_: ?FTPFile => true}
    public static let NOT_NONE = {f: ?FTPFile => f.isSome()}
    public static let DIRECTORIES = {f: ?FTPFile => f.isSome() && f.getOrThrow().isDirectory()}
}
