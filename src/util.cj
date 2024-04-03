from std import io.InputStream
from std import io.OutputStream

func writeToStream(buf: CPointer<Byte>, size: Int64, output: OutputStream) {
    var ptr = buf
    let buffer = Array<Byte>(size, item: 0)
    for (i in 0..size) {
        unsafe {
            buffer[i] = ptr.read()
            ptr = ptr + 1
        }
    }
    output.write(buffer)
}

func readFromStream(buf: CPointer<Byte>, maxSize: Int64, input: InputStream) {
    var ptr = buf
    let buffer = Array<Byte>(maxSize, item: 0)

    let len = input.read(buffer)
    for (i in 0..len) {
        unsafe {
            ptr.write(buffer[i])
            ptr = ptr + 1
        }
    }
    return len
}

func getString(buf: CPointer<Byte>, maxSize: Int64) {
    let list = ArrayList<Byte>()
    var ptr = buf
    for (_ in 0..maxSize) {
        let b: Byte
        unsafe {
            b = ptr.read()
            ptr = ptr + 1
        }
        if (b == 0) {
            break
        }
        list.append(b)
    }
    return String.fromUtf8(list.toArray())
}

func join(parent: String, name: String) {
    if (parent.endsWith("/") || parent.endsWith("\\")) {
        return parent + name
    } else {
        return parent + "/" + name
    }
}
