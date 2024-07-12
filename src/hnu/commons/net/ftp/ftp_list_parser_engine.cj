package hnu.commons.net.ftp

from std import collection.ArrayList
from std import collection.filter
from std import collection.map
from std import collection.collectArray
from std import io.InputStream
from std import io.StringReader

/**
 * 用于处理从服务器解析文件条目列表的整个过程。\n
 * 它定义了两部分的解析机制。\n
 * 第一部分包括将原始输入读取到内部字符串列表中。列表中的每一项都对应一个实际的文件，所有由服务器发出的无关内容在这个阶段都会被删除。
 * 这是通过与实例关联的 FTPFileEntryParser 来完成的。
 * 通过调用它的以下方法来实现：\n
 * readNextEntry()  - 用于处理条目之间的分隔符，通常是换行符；\n
 * preParse() - 用于处理无关内容，如列表的预处理行、版本控制系统上的重复项等。\n
 * 第二部分是由实际的解析组成，仍然与关联的 FTPFileEntryParser 有关。这由在内部字符串列表上的迭代器控制。
 * 可以凭块模式的方式操作，通过调用 getNext() 和 getPrevious() 方法提供“分页”输出，一次返回整个列表的一部分；\n
 * 或者通过调用 getFiles() 方法返回整个列表。
 */
public class FTPListParseEngine {
    /**空的不可变FTPFile数组。*/
    private static let EMPTY_FTP_FILE_ARRAY: Array<FTPFile> = []

    /**用于存储文件条目的列表*/
    private var entries: LinkedList<String> = LinkedList<String>()

    /**内部迭代器，用于遍历文件条目列表*/
    private var internalIterator = entries.iterator()

    /**内部文件条目解析器*/
    private let parser: FTPFileEntryParser

    // Should invalid files (parse failures) be allowed?
    /**如果为 true ，表示允许无效文件（解析失败的文件）的存在。*/
    private let saveUnparseableEntries: Bool

    /**
     * 构造与指定 FTPFileEntryParser相关的 FTPListParseEngine 对象实例。
     *
     * @param parser 与这个实例关联的文 FTPFileEntryParser
     */
    public init(parser: FTPFileEntryParser) {
        this(parser, None)
    }

    /**
     * 构造函数，仅供FTPClient使用。
     *
     * @param parser 与这个引擎关联的 FTPFileEntryParser ，不能为空
     * @param configuration 相关的 FTPClientConfig 对象，可以为空
     */
    init(parser: FTPFileEntryParser, configuration: ?FTPClientConfig) {
        this.parser = parser
        if (configuration.isSome()) {
            this.saveUnparseableEntries = configuration.getOrThrow().getUnparseableEntries()
        } else {
            this.saveUnparseableEntries = false
        }
    }

    /**
     * 获取一个包含服务器返回的所有文件列表的 FTPFile 对象列表。可以使用过滤器过滤条目。
     *
     * @param filter 给定的过滤条件
     * @return 包含服务器返回的所有满足给定条件的文件列表的FTPFile对象列表。
     * @notic 如果某个文件列表解析失败，此数组可能包含 None 成员，调用者应该在引用它之前检查每个条目是否为 None ，或者使用不允许 None 条目的过滤器。
     */
    public func getFileList(fileFilter: (?FTPFile) -> Bool) {
        entries |>
            map<String, ?FTPFile> {
            e =>
            let file = parser.parseFTPEntry(e)
            return if (file.isNone() && saveUnparseableEntries) {
                FTPFile(e)
            } else {
                file
            }
        } |> filter(fileFilter) |> collectArray
    }

    /**
     * 获取一个包含服务器返回的所有文件列表的 FTPFile 对象列表。
     *
     * @return 一个FTPFile对象数组，包含服务器返回的文件列表，不会有任何空条目。
     *
     * @throws NoneValueException 如果进行过滤器后条目中仍包含None，抛出异常。此异常永远不会抛出。
     */
    public func getFiles(): Array<FTPFile> {
        getFiles(FTPFileFilters.NOT_NONE) |> map<?FTPFile, FTPFile> {f => f.getOrThrow()} |> collectArray
    }

    /**
     * 返回一个FTPFile对象数组，其中包含服务器返回的文件列表，可能包含 None 成员。可以使用过滤器过滤条目。
     *
     * @param filter 给定的过滤条件
     *
     * @return 一个FTPFile对象数组，包含服务器返回的文件列表，可能包含 None 成员。
     */
    public func getFiles(filter: (?FTPFile) -> Bool): Array<?FTPFile> {
        return getFileList(filter).toArray()
    }

    /**
     * 从当前迭代器位置开始，返回最多 quantityRequested 个 FTPFile 对象的数组。\n
     * 如果可用的文件数量少于 quantityRequested ，则返回的数组长度将等于列表中当前位置之后的元素数量。
     * 如果没有找到这样的条目，则数组长度为0。\n
     * 在调用此方法后，此对象的内部迭代器将前进与返回数组大小相同的位置数。
     *
     * @param quantityRequested 想要获取的最大条目数。
     *
     * @return FTPFile对象数组。
     * @notic 如果某些文件列表无法解析，则此数组可能包含空成员。调用者应在引用每个条目之前检查它是否为空。
     */
    public func getNext(quantityRequested: Int64): Array<?FTPFile> {
        let tmpResults = ArrayList<?FTPFile>()
        var count = quantityRequested
        while (count > 0) {
            if (let Some(entry) <- this.internalIterator.next()) {
                var temp = this.parser.parseFTPEntry(entry)
                if (temp.isNone() && saveUnparseableEntries) {
                    temp = FTPFile(entry)
                }
                tmpResults.append(temp)
                count--
            } else {
                break
            }
        }
        return tmpResults.toArray()
    }

    /**
     * 读取输入到 {@link entries} 列表中。\n
     * 在此方法完成后，将在 entries 后加入从套接字流中读取的条目集合（但可能包含来自服务器输出的各种非条目预备行、重复项和其他数据，这些数据不会出现在最终列表中），
     * 数目由 {@link FTPFileEntryParser#readNextEntry()}确定。
     *
     * @param inputStream 将在其上读取输入的套接字流
     */
    private func read(inputStream: InputStream): Unit {
        let reader = StringReader<InputStream>(inputStream)
        while (let Some(line) <- this.parser.readNextEntry(reader)) {
            this.entries.append(line)
        }
    }

    /**
     * 读取服务器返回列表，并进行预处理。\n
     * 在这个方法完成后， {@link entries} 存储了未解析的条目（字符串），每个条目代表着服务器上的一个唯一文件，并将内部迭代器置于列表开头。
     *
     * @param inputStream 服务器套接字提供的输入流，用于从服务器读取数据
     */
    public func readServerList(inputStream: InputStream): Unit {
        this.entries = LinkedList<String>()
        read(inputStream)
        this.parser.preParse(this.entries)
        resetIterator()
    }

    /**
     * 将内部迭代器重置为列表的开头。
     */
    public func resetIterator(): Unit {
        this.internalIterator = this.entries.iterator()
    }
}
