from std import collection.ArrayList
from std import collection.map
from std import collection.collectArrayList
from std import fs.Directory
from std import fs.File
from std import fs.OpenOption

public class Sftp {
    static init() {
        let rc = unsafe { init_libssh2() }
        if (rc != 0) {
            throw SftpException("init libssh2 failed")
        }
    }

    public static func cleanup() {
        unsafe {
            exit_libssh2()
        }
    }

    private var sftpCtx: CPointer<SFTP_CONTEXT> = CPointer<SFTP_CONTEXT>()

    public init() {}

    ~init() {
        unsafe {
            sftp_disconnect(sftpCtx)
            free_sftp_ctx(sftpCtx)
            sftpCtx = CPointer<SFTP_CONTEXT>()
        }
    }

    public func connect(host: String, port: UInt16, username: String, password: String): Unit {
        if (!sftpCtx.isNull()) {
            return
        }

        unsafe {
            sftpCtx = malloc_sftp_ctx()

            let hostC = LibC.mallocCString(host)
            var rc = sftp_connect(sftpCtx, hostC, port)
            LibC.free(hostC)

            if (let Some(e) <- checkReturnCode(rc)) {
                disconnect()
                throw e
            }

            let usernameC = LibC.mallocCString(username)
            let passwordC = LibC.mallocCString(password)
            rc = sftp_auth_pass(sftpCtx, usernameC, passwordC)
            LibC.free(usernameC)
            LibC.free(passwordC)

            if (let Some(e) <- checkReturnCode(rc)) {
                disconnect()
                throw e
            }

            if (let Some(e) <- checkReturnCode(sftp_session_init(sftpCtx))) {
                disconnect()
                throw e
            }
        }
    }

    public func put(local: InputStream, remote: String): Unit {
        unsafe {
            let remoteC = LibC.mallocCString(remote)
            let handle = sftp_open_file(sftpCtx, remoteC, LIBSSH2_FXF_WRITE | LIBSSH2_FXF_CREAT | LIBSSH2_FXF_TRUNC,
                SFTP_S_IRUSR | SFTP_S_IWUSR | SFTP_S_IRGRP | SFTP_S_IROTH)
            LibC.free(remoteC)

            if (handle.isNull()) {
                throw checkReturnCode(libssh2_last_error(sftpCtx)).getOrThrow()
            }

            let bufferSize = 1024
            let buffer = LibC.malloc<Byte>(count: bufferSize)
            try {
                while (true) {
                    var nread = readFromStream(buffer, bufferSize, local)
                    if (nread <= 0) {
                        break
                    }

                    var ptr = buffer
                    do {
                        let nwritten = sftp_write(handle, buffer, UInt64(nread))
                        if (nwritten < 0) {
                            throw checkReturnCode(libssh2_last_error(sftpCtx)).getOrThrow()
                        }
                        nread -= nwritten
                        ptr += nwritten
                    } while (nread > 0)
                }
            } catch (e: Exception) {
                throw e
            } finally {
                sftp_close_handle(handle)
                LibC.free(buffer)
            }
        }
    }

    public func put(local: String, remote: String): Unit {
        try (input = File.openRead(local)) {
            put(input, remote)
        }
    }

    public func get(remote: String, local: OutputStream): Unit {
        unsafe {
            let remoteC = LibC.mallocCString(remote)
            let handle = sftp_open_file(sftpCtx, remoteC, LIBSSH2_FXF_READ, 0)
            LibC.free(remoteC)
            if (handle.isNull()) {
                throw checkReturnCode(libssh2_last_error(sftpCtx)).getOrThrow()
            }

            let bufferSize = 1024
            let buffer = LibC.malloc<Byte>(count: bufferSize)
            try {
                while (true) {
                    let len = sftp_read(handle, buffer, UInt64(bufferSize))
                    if (len <= 0) {
                        break
                    }
                    writeToStream(buffer, len, local)
                }
            } catch (e: Exception) {
                throw e
            } finally {
                sftp_close_handle(handle)
                LibC.free(buffer)
            }
        }
    }

    public func get(remote: String, local: String): Unit {
        try (output = File(local, OpenOption.CreateOrTruncate(false))) {
            get(remote, output)
        }
    }

    public func recursiveDownloadFolder(remoteDir: String, localDir: String): Unit {
        let entries = lsEntries(remoteDir)
        for (entry in entries) {
            let remote = join(remoteDir, entry.filename)
            let local = join(localDir, entry.filename)

            if (entry.attrs.isDir()) {
                recursiveDownloadFolder(remote, local)
            } else {
                if (!Directory.exists(localDir)) {
                    Directory.create(localDir, recursive: true)
                }
                let file = File(local, OpenOption.CreateOrTruncate(false))
                get(remote, file)
                file.close()
            }
        }
    }

    public func ls(path: String): ArrayList<String> {
        return lsEntries(path) |> map {entry: LsEntry => entry.filename} |> collectArrayList
    }

    public func lsEntries(path: String): ArrayList<LsEntry> {
        return lsEntries(path, None)
    }

    public func lsEntries(path: String, filter: Option<(entry: LsEntry) -> Bool>): ArrayList<LsEntry> {
        let entries = ArrayList<LsEntry>()

        unsafe {
            let pathC = LibC.mallocCString(path)
            let handle = sftp_open_dir(sftpCtx, pathC)
            LibC.free(pathC)

            if (handle.isNull()) {
                let exception = checkReturnCode(libssh2_last_error(sftpCtx)).getOrThrow()
                if (exception is SftpException && exception.message == "No such file") {
                    return entries
                }
                throw exception
            }

            let bufferSize = 512
            let buffer = LibC.malloc<Byte>(count: bufferSize)
            let longEntry = LibC.malloc<Byte>(count: bufferSize)

            let attrs = sftp_malloc_attr()
            try {
                while (true) {
                    let rc = sftp_read_dir(sftpCtx, handle, buffer, UInt64(bufferSize), longEntry, UInt64(bufferSize),
                        attrs)
                    if (rc > 0) {
                        let filename = getString(buffer, bufferSize)
                        if (filename == "." || filename == "..") {
                            continue
                        }

                        let longname = getString(longEntry, bufferSize)
                        let sftpAttrs = SftpAttrs.of(attrs)
                        let entry = LsEntry(filename, longname, sftpAttrs)
                        if (filter.isNone() || (filter.getOrThrow())(entry)) {
                            entries.append(entry)
                        }
                    } else {
                        break
                    }
                }
            } catch (e: Exception) {
                throw e
            } finally {
                LibC.free(buffer)
                LibC.free(longEntry)
                sftp_free_attr(attrs)
                sftp_close_handle(handle)
            }

            return entries
        }
    }

    public func lsDirs(path: String) {
        return lsEntries(path, {
            entry => return entry.attrs.isDir()
        }) |> map {entry: LsEntry => entry.filename} |> collectArrayList
    }

    public func lsFiles(path: String) {
        return lsEntries(path, {
            entry => return !entry.attrs.isDir()
        }) |> map {entry: LsEntry => entry.filename} |> collectArrayList
    }

    public func delFile(filename: String): Bool {
        unsafe {
            let f = LibC.mallocCString(filename)
            let rc = sftp_del_file(sftpCtx, f)
            LibC.free(f)

            match (checkReturnCode(rc)) {
                case None => return true
                case Some(e) => throw e
            }
        }
    }

    public func delDir(path: String): Bool {
        let list = lsEntries(path)
        for (item in list) {
            let name = join(path, item.filename)
            if (item.attrs.isDir()) {
                delDir(name)
            } else {
                delFile(name)
            }
        }

        unsafe {
            let f = LibC.mallocCString(path)
            let rc = sftp_del_dir(sftpCtx, f)
            LibC.free(f)
            match (checkReturnCode(rc)) {
                case None => return true
                case Some(e) => throw e
            }
        }
    }

    public func mkDir(path: String): Bool {
        if (isDir(path)) {
            return true
        }
        unsafe {
            let f = LibC.mallocCString(path)
            let rc = sftp_mkdir(sftpCtx, f, SFTP_S_IRWXU | SFTP_S_IRGRP | SFTP_S_IXGRP | SFTP_S_IROTH | SFTP_S_IXOTH)
            LibC.free(f)

            match (checkReturnCode(rc)) {
                case None => return true
                case Some(e) => throw e
            }
        }
    }

    public func isDir(path: String): Bool {
        unsafe {
            let pathC = LibC.mallocCString(path)
            let attrs = sftp_malloc_attr()
            let rc = sftp_stat(sftpCtx, pathC, attrs)
            LibC.free(pathC)
            match (checkReturnCode(rc)) {
                case None =>
                    let sftpAttrs = SftpAttrs.of(attrs)
                    sftp_free_attr(attrs)
                    return sftpAttrs.isDir()
                case Some(exception) =>
                    sftp_free_attr(attrs)
                    if (exception is SftpException && exception.message == "No such file") {
                        return false
                    }
                    throw exception
            }
        }
    }

    public func disconnect(): Unit {
        if (sftpCtx.isNull()) {
            return
        }
        unsafe {
            sftp_disconnect(sftpCtx)
            free_sftp_ctx(sftpCtx)
            sftpCtx = CPointer<SFTP_CONTEXT>()
        }
    }

    private func checkReturnCode(rc: Int32): ?Exception {
        if (rc == LIBSSH2_ERROR_NONE) {
            return None
        }

        if (rc == LIBSSH2_ERROR_SFTP_PROTOCOL) {
            match (checkSftpError()) {
                case None => return None
                case Some(e) => return e
            }
        }

        return Libssh2Exception("Unknow error with code ${rc}")
    }

    private func checkSftpError(): ?SftpException {
        let error = unsafe { sftp_last_error(sftpCtx) }
        if (error == LIBSSH2_FX_OK) {
            return None
        }

        if (error == LIBSSH2_FX_NO_SUCH_FILE) {
            return SftpException("No such file")
        }

        return SftpException("Unknow error with code ${error}")
    }
}

public class LsEntry <: ToString {
    public LsEntry(public let filename: String, public let longname: String, public let attrs: SftpAttrs) {}

    public override func toString() {
        return longname
    }
}
