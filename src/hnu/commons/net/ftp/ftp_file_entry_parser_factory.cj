package hnu.commons.net.ftp

/**
 * The interface describes a factory for creating FTPFileEntryParsers.
 */
public interface FTPFileEntryParserFactory {
    /**
     * <p>
     * Implementation should be a method that extracts a key from the supplied {@link FTPClientConfig FTPClientConfig} parameter and creates an object
     * implementing the interface FTPFileEntryParser and uses the supplied configuration to configure it.
     * </p>
     * <p>
     * Note that this method will generally not be called in scenarios that call for autodetection of parser type but rather, for situations where the user
     * knows that the server uses a non-default configuration and knows what that configuration is.
     * </p>
     *
     * @param config A {@link FTPClientConfig FTPClientConfig} used to configure the parser created
     *
     * @return the {@link FTPFileEntryParser} so created.
     * @throws ParserInitializationException Thrown on any exception in instantiation
     * @since 1.4
     */
    func createFileEntryParser(config: FTPClientConfig): FTPFileEntryParser

    /**
     * Implementation should be a method that decodes the supplied key and creates an object implementing the interface FTPFileEntryParser.
     *
     * @param key A string that somehow identifies an FTPFileEntryParser to be created.
     *
     * @return the FTPFileEntryParser created.
     * @throws ParserInitializationException Thrown on any exception in instantiation
     */
    func createFileEntryParser(key: String): FTPFileEntryParser
}

public class DefaultFTPFileEntryParserFactory <: FTPFileEntryParserFactory {
    /**
     * <p>
     * Implementation should be a method that extracts a key from the supplied {@link FTPClientConfig FTPClientConfig} parameter and creates an object
     * implementing the interface FTPFileEntryParser and uses the supplied configuration to configure it.
     * </p>
     * <p>
     * Note that this method will generally not be called in scenarios that call for autodetection of parser type but rather, for situations where the user
     * knows that the server uses a non-default configuration and knows what that configuration is.
     * </p>
     *
     * @param config A {@link FTPClientConfig FTPClientConfig} used to configure the parser created
     *
     * @return the {@link FTPFileEntryParser} so created.
     * @throws ParserInitializationException Thrown on any exception in instantiation
     * @since 1.4
     */
    public override func createFileEntryParser(config: FTPClientConfig): FTPFileEntryParser {
        let key = config.getServerSystemKey()
        return createFileEntryParser(key, config)
    }

    /**
     * Implementation should be a method that decodes the supplied key and creates an object implementing the interface FTPFileEntryParser.
     *
     * @param key A string that somehow identifies an FTPFileEntryParser to be created.
     *
     * @return the FTPFileEntryParser created.
     * @throws ParserInitializationException Thrown on any exception in instantiation
     */
    public override func createFileEntryParser(key: String): FTPFileEntryParser {
        return createFileEntryParser(key, None)
    }

    private func createFileEntryParser(key: String, config: ?FTPClientConfig): FTPFileEntryParser {
        let ukey = key.toAsciiUpper()

        var parser: FTPFileEntryParser

        if (ukey.contains(FTPClientConfig.SYST_UNIX_TRIM_LEADING)) {
            parser = UnixFTPEntryParser(config, true)
        } else if (ukey.contains(FTPClientConfig.SYST_UNIX)) { // must check this after SYST_UNIX_TRIM_LEADING as it is a substring of it
            parser = UnixFTPEntryParser(config, false)
        } else if (ukey.contains(FTPClientConfig.SYST_VMS)) {
            parser = VMSVersioningFTPEntryParser(config)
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
            if (let Some(p) <- parser as Configurable) {
                p.configure(c)
            }
        }

        return parser
    }

    public func createMVSEntryParser(): FTPFileEntryParser {
        return MVSFTPEntryParser()
    }

    public func createNetwareFTPEntryParser(): FTPFileEntryParser {
        return NetwareFTPEntryParser()
    }

    public func createNTFTPEntryParser(): FTPFileEntryParser {
        return createNTFTPEntryParser(None)
    }

    /**
     * Creates an NT FTP parser: if the config exists, and the system key equals {@link FTPClientConfig#SYST_NT} then a plain {@link NTFTPEntryParser} is used,
     * otherwise a composite of {@link NTFTPEntryParser} and {@link UnixFTPEntryParser} is used.
     *
     * @param config the config to use, may be {@code null}
     * @return the parser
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

    public func createOS2FTPEntryParser(): FTPFileEntryParser {
        return OS2FTPEntryParser()
    }

    public func createOS400FTPEntryParser(): FTPFileEntryParser {
        return createOS400FTPEntryParser(None)
    }

    /**
     * Creates an OS400 FTP parser: if the config exists, and the system key equals {@link FTPClientConfig#SYST_OS400} then a plain {@link OS400FTPEntryParser}
     * is used, otherwise a composite of {@link OS400FTPEntryParser} and {@link UnixFTPEntryParser} is used.
     *
     * @param config the config to use, may be {@code null}
     * @return the parser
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

    public func createUnixFTPEntryParser(): FTPFileEntryParser {
        return UnixFTPEntryParser()
    }

    public func createVMSVersioningFTPEntryParser(): FTPFileEntryParser {
        return VMSVersioningFTPEntryParser()
    }
}
