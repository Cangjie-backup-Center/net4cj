package hnu.commons.net.io

from std import io.StringReader
from std import io.InputStream
from std import io.StringEncoding
from std import io.Endian
from std import io.CURRENT_ENDIAN
from std import sync.ReentrantMutex
from std import collection.ArrayList

public interface CRLFLineReader {
    func readUntilCRLF(): ?String
}

extend StringReader<T> <: CRLFLineReader {

    /**
     * 读取以CRLF作为行结束符的一行内容
     * @return 返回读取的一行字符串(不含结尾的CRLF)，没有内容可读返回None
     */
    public func readUntilCRLF(): ?String {
        let preWasCR = Box(false)

        let line = this.readUntil {
            ch =>
            if (preWasCR.value && ch == '\n') {
                return true
            }
            preWasCR.value = ch == '\r'
            return false
        }

        return match (line) {
            case None => None
            case Some(line) => line[0..line.size - 2]
        }
    }
}

// /**
//  * CRLFLineReader实现了一个readln方法用于按行读取，该方法仅以CRLF作为一行输入的结束符，这是IMAP所必需的，因为IMAP仅允许CRLF。
//  */
// public class CRLFLineReader<T> where T <: InputStream {
//     private static let CR = '\r'
//     private static let LF = '\n'

//     protected let lock = ReentrantMutex()
//     let source: StringReader<T>

//     /**
//      * 包装一个输入源来创建一个CRLFLineReader实例
//      * @param input StringReader输入源
//      */
//     public init(input: StringReader<T>) {
//         this.source = input
//     }

//     /**
//      * 读取一个字符
//      * @return 返回读取的字符，没有内容可读返回None
//      */
//     public func read(): ?Char {
//         synchronized(lock) {
//             return source.read()
//         }
//     }

//     /**
//      * 读取一行内容，仅以CRLF作为一行的结束符
//      * @return 返回读取的一行字符串(不含结尾的CRLF)，没有内容可读返回None
//      */
//     public func readln(): ?String {
//         let sb = StringBuilder()
//         var preWasCR = false

//         synchronized(lock) {
//             while (let Some(ch) <- read()) {
//                 if (preWasCR && ch == LF) {
//                     return sb.toString()[0..sb.size - 1]
//                 }
//                 sb.append(ch)
//                 preWasCR = ch == CR
//             }
//         }

//         if (sb.size > 0) {
//             return sb.toString()
//         } else {
//             return None
//         }
//     }
// }

// /**
//  * 扩展CRLFLineReader的Resource接口
//  */
// extend CRLFLineReader<T> <: Resource where T <: Resource {

//     /**
//      * 判断资源是否已关闭
//      * @return 已关闭返回true，否则返回false
//      */
//     public func isClosed(): Bool {
//         synchronized(lock) {
//             return source.isClosed()
//         }
//     }

//     /**
//      * 关闭资源
//      */
//     public func close(): Unit {
//         synchronized(lock) {
//             source.close()
//         }
//     }
// }
