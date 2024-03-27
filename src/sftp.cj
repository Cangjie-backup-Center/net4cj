from std import collection.ArrayList
from std import collection.map
from std import collection.collectArrayList
from std import fs.Directory
from std import fs.File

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

    public func connect(host: String, port: UInt16): Unit {
        if (!sftpCtx.isNull()) {
            return
        }

        unsafe {
            sftpCtx = malloc_sftp_ctx()

            let hostC = LibC.mallocCString(host)
            let rc = sftp_connect(sftpCtx, hostC, port)
            LibC.free(hostC)
            if (rc != 0) {
                throw SftpException("connect to ${host}:${port} failed")
            }
        }
    }

    public func login(username: String, password: String): Unit {
        unsafe {
            let usernameC = LibC.mallocCString(username)
            let passwordC = LibC.mallocCString(password)
            let rc = sftp_auth_pass(sftpCtx, usernameC, passwordC)
            LibC.free(usernameC)
            LibC.free(passwordC)
            if (sftp_session_init(sftpCtx) != 0) {
                throw SftpException("init sftp session failed")
            }
        }
    }

    public func put(local: InputStream, remote: String): Unit {
        unsafe {
            let remoteC = LibC.mallocCString(remote)
            let handle = sftp_open_file(sftpCtx, remoteC, LIBSSH2_FXF_WRITE | LIBSSH2_FXF_CREAT | LIBSSH2_FXF_TRUNC,
                SFTP_S_IRUSR | SFTP_S_IWUSR | SFTP_S_IRGRP | SFTP_S_IROTH)
            LibC.free(remoteC)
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
                            throw SftpException("write data failed")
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
        let join = {
            parent: String, name: String => if (parent.endsWith("/")) {
                return parent + name
            } else {
                return parent + "/" + name
            }
        }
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
                return entries
                // throw SftpException("open dir failed")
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
}

public class LsEntry <: ToString {
    public LsEntry(public let filename: String, public let longname: String, public let attrs: SftpAttrs) {}

    public override func toString() {
        return longname
    }
}
