package commonsNet.ftp

/** 
 * 工厂接口，用于创建 FTP 文件条目解析器 FTPFileEntryParsers
 *
 * @see FTPFileEntryParsers
 */
public interface FTPFileEntryParserFactory {
    /**
     * 创建一个FTPFileEntryParser对象，并从提供的 FTPClientConfig 对它进行配置。
     *
     * 通常只在用户知道服务器使用非默认配置并知道该配置是什么的情况下才调用此方法。
     *
     * @param config 用于配置所创建解析器的 FTPClientConfig
     *
     * @return 按照提供的配置创建的文件条目解析器 FTPFileEntryParser
     *
     * @throws ParserInitializationException 解析器实例化时发生异常
     */
    func createFileEntryParser(config: FTPClientConfig): FTPFileEntryParser

    /**
     * 该方法接受一个字符串类型的键作为输入，解码该键以确定适当的解析器类型（例如，UNIX或WINDOWS），并创建相应解析器类的实例。
     *
     * @param key 标识要创建解析器类型的字符串
     *
     * @return 创建出来的 FTPFileEntryParser 对象
     *
     * @throws ParserInitializationException 解析器实例化时发生异常
     */
    func createFileEntryParser(key: String): FTPFileEntryParser
}

/**
 * FTP协议中默认的工厂类，用于创建FTPFileEntryParsers 对象。
 *
 * @see FTPFileEntryParsers
 */
public class DefaultFTPFileEntryParserFactory <: FTPFileEntryParserFactory {
    /**
     * 创建一个FTPFileEntryParser对象，并从提供的 FTPClientConfig 对它进行配置。
     *
     * 通常只在用户知道服务器使用非默认配置并知道该配置是什么的情况下才调用此方法。
     *
     * @param config 用于配置所创建解析器的 FTPClientConfig
     *
     * @return 按照提供的配置创建的文件条目解析器 FTPFileEntryParser
     *
     * @throws ParserInitializationException 解析器实例化时发生异常
     */
    public override func createFileEntryParser(config: FTPClientConfig): FTPFileEntryParser {
        let key = config.getServerSystemKey()
        return createFileEntryParser(key, config)
    }

    /**
     * 该方法接受一个字符串类型的键作为输入，解码该键以确定适当的解析器类型（例如，UNIX或WINDOWS），并创建相应解析器类的实例。
     *
     * @param key 标识要创建解析器类型的字符串
     *
     * @return 创建出来的 FTPFileEntryParser 对象
     *
     * @throws ParserInitializationException 解析器实例化时发生异常
     */
    public override func createFileEntryParser(key: String): FTPFileEntryParser {
        return createFileEntryParser(key, None)
    }

    /**
     * 根据提供的键值字符串创建对应的实现接口 FTPFileEntryParser 的实例，并用所提供 FTPClientConfig 对它进行配置。
     *
     * 该方法首先识别传入的键值字符串，尝试查看它是否包含FTPClientConfig中已经定义系统标识符之一，这种比较不区分大小写。\n
     * 识别成功后会创建相应解析器类的实例。如果传入的解析器配置为非空，会使用此配置对生成的实例进行配置。
     *
     * @param key 标识要创建FTPFileEntryParser类型的字符串（不区分大小写），应当包含以下字符串之一：\nUNIX_LTRIM\nUNIX\nVMS\nWINDOWS\nOS/2\nOS/400\AS/400\nMVS\nNETWARE\nMACOS PETER\nTYPE: L8
     * @param config 用于配置所创建解析器的 FTPClientConfig
     *
     * @return 创建出的FTPFileEntryParser 对象
     *
     * @throws ParserInitializationException 解析器实例化时发生错误或者无法将键值识别为系统标识符之一
     */
    private func createFileEntryParser(key: String, config: ?FTPClientConfig): FTPFileEntryParser {
        let ukey = key.toAsciiUpper()

        var parser: FTPFileEntryParser

        if (ukey.contains(FTPClientConfig.SYST_UNIX_TRIM_LEADING)) {
            parser = UnixFTPEntryParser(config, true)
        } else if (ukey.contains(FTPClientConfig.SYST_UNIX)) { // must check this after SYST_UNIX_TRIM_LEADING as it is a substring of it
            parser = UnixFTPEntryParser(config, false)
        } else if (ukey.contains(FTPClientConfig.SYST_VMS)) {
            parser = VMSFTPEntryParser(config, true)
        } else if (ukey.contains(FTPClientConfig.SYST_NT)) {
            parser = createNTFTPEntryParser(config)
        } else if (ukey.contains(FTPClientConfig.SYST_OS2)) {
            parser = OS2FTPEntryParser(config)
        } else if (ukey.contains(FTPClientConfig.SYST_OS400) || ukey.contains(FTPClientConfig.SYST_AS400)) {
            parser = createOS400FTPEntryParser(config)
        } else if (ukey.contains(FTPClientConfig.SYST_MVS)) {
            parser = MVSFTPEntryParser() // Does not currently support config parameter
        } else if (ukey.contains(FTPClientConfig.SYST_NETWARE)) {
            parser = NetwareFTPEntryParser(config)
        } else if (ukey.contains(FTPClientConfig.SYST_MACOS_PETER)) {
            parser = MacOsPeterFTPEntryParser(config)
        } else if (ukey.contains(FTPClientConfig.SYST_L8)) {
            // L8 normally means Unix, but move it to the end for some L8 systems that aren't.
            // This check should be last!
            parser = UnixFTPEntryParser(config)
        } else {
            throw ParserInitializationException("Unknown parser type: " + key)
        }

        if (let Some(c) <- config) {
            if (let Some(p) <- (parser as Configurable)) {
                p.configure(c)
            }
        }

        return parser
    }

    /**
     * 创造解析器解析 MVS 条目。
     * @return 可以读取和解析 MVS 条目格式的解析器
     */
    public func createMVSEntryParser(): FTPFileEntryParser {
        return MVSFTPEntryParser()
    }

    /**
     * 创造解析器解析 NetWare FTP 条目。
     * @return 可以读取和解析 NetWare FTP 条目格式的解析器
     */
    public func createNetwareFTPEntryParser(): FTPFileEntryParser {
        return NetwareFTPEntryParser()
    }

    /**
     * 创造解析器解析 NT FTP 条目。
     * @return 可以读取和解析 NT FTP 条目格式的解析器
     */
    public func createNTFTPEntryParser(): FTPFileEntryParser {
        return createNTFTPEntryParser(None)
    }

    /**
     * 创造解析器解析 NT FTP 条目，并进行配置。
     *
     * 首先检查传入配置 config 是否为空，并且配置中设置的服务器系统键是否等于 FTPClientConfig.SYST_NT 。
     * 如果满足条件，按照配置创建一个新的 {@link NTFTPEntryParser} 对象并返回。
     * 如果不满足条件，则创建一个新的 FTPClientConfig 对象作为 config 的克隆。
     * 最后创建一个 CompositeFileEntryParser 对象并返回。
     * CompositeFileEntryParser 对象可以组合多个解析器，此处包含两个解析器：一个是 {@link NTFTPEntryParser} ，另一个是 {@link UnixFTPEntryParser} 。
     * 这两个解析器的构造函数分别接收 config 和 config 的克隆作为参数用于配置。
     *
     * @param config 客户端配置
     *
     * @return 可以读取和解析 NT FTP 条目格式的解析器
     */
    private func createNTFTPEntryParser(config: ?FTPClientConfig): FTPFileEntryParser {
        if (config.isSome() && FTPClientConfig.SYST_NT == config.getOrThrow().getServerSystemKey()) {
            return NTFTPEntryParser(config)
        }
        // clone the config as it may be changed by the parsers (NET-602)
        let config2 = if (config.isSome()) {
            FTPClientConfig(config.getOrThrow())
        } else {
            None<FTPClientConfig>
        }

        return CompositeFileEntryParser(
            NTFTPEntryParser(config),
            UnixFTPEntryParser(
                config2,
                config2.isSome() && FTPClientConfig.SYST_UNIX_TRIM_LEADING == config2.getOrThrow().getServerSystemKey()
            )
        )
    }

    /**
     * 创造解析器解析 OS/2 FTP 条目。
     *
     * @return 可以读取和解析 OS/2 FTP 条目格式的解析器
     */
    public func createOS2FTPEntryParser(): FTPFileEntryParser {
        return OS2FTPEntryParser()
    }

    /**
     * 创造解析器解析 OS/400 FTP 条目。
     * @return 可以读取和解析 OS/400 FTP 条目格式的解析器
     */
    public func createOS400FTPEntryParser(): FTPFileEntryParser {
        return createOS400FTPEntryParser(None)
    }

    /**
     * 创造解析器解析OS/400 FTP条目。
     *
     * 首先检查传入配置config是否为空，并且配置中设置的服务器系统键是否等于FTPClientConfig.SYST_OS400。
     * 如果满足条件，按照配置创建一个新的 {@link OS400FTPEntryParser} 对象并返回。
     * 如果不满足条件，则创建一个新的 FTPClientConfig 对象作为 config 的克隆。
     * 最后创建一个 CompositeFileEntryParser 对象并返回。
     *  CompositeFileEntryParser 对象可以组合多个解析器，此处包含两个解析器：一个是 {@link OS400FTPEntryParser} ，另一个是 {@link UnixFTPEntryParser} 。
     * 这两个解析器的构造函数分别接收 config 和 config 的克隆作为参数用于配置。
     *
     * @param config 客户端配置
     *
     * @return 可以读取和解析OS/400 FTP条目格式的解析器
     */
    private func createOS400FTPEntryParser(config: ?FTPClientConfig): FTPFileEntryParser {
        if (config.isSome() && FTPClientConfig.SYST_OS400 == config.getOrThrow().getServerSystemKey()) {
            return OS400FTPEntryParser(config)
        }
        // clone the config as it may be changed by the parsers (NET-602)
        let config2 = if (config.isSome()) {
            FTPClientConfig(config.getOrThrow())
        } else {
            None<FTPClientConfig>
        }
        return CompositeFileEntryParser(
            OS400FTPEntryParser(config),
            UnixFTPEntryParser(
                config2,
                config2.isSome() && FTPClientConfig.SYST_UNIX_TRIM_LEADING == config2.getOrThrow().getServerSystemKey()
            )
        )
    }

    /**
     * 创造解析器解析 Unix FTP 条目。
     *
     * @return 可以读取和解析 Unix FTP 条目格式的解析器
     */
    public func createUnixFTPEntryParser(): FTPFileEntryParser {
        return UnixFTPEntryParser()
    }

    /**
     * 创造解析器解析 VMS Versioning FTP 条目。
     *
     * @return 可以读取和解析 VMS Versioning FTP 条目格式的解析器
     */
    public func createVMSVersioningFTPEntryParser(): FTPFileEntryParser {
        return VMSFTPEntryParser(true)
    }
}
