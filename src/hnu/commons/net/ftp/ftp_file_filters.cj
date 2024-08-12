package hnu.commons.net.ftp

/**一些简单的文件过滤器。*/
public class FTPFileFilters {
    /**接受所有FTPFile条目，包括None*/
    public static let ALL = {_: ?FTPFile => true}
    /**只接受非空的FTPFile条目*/
    public static let NOT_NONE = {f: ?FTPFile => f.isSome()}
    /**只接受非空的FTPFile目录条目*/
    public static let DIRECTORIES = {f: ?FTPFile => f.isSome() && f.getOrThrow().isDirectory()}
}
