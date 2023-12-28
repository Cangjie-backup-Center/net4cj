package hnu.commons.net.ftp

public class FTPReply {
    public static let ENTERING_PASSIVE_MODE = 227;

    /** Reply code {@value}. */
    public static let SERVICE_NOT_AVAILABLE = 421;

    public static func isPositivePreliminary(code: Int64): Bool {
        return code >= 100 && code < 200;
    }

    public static func isPositiveCompletion(code: Int64): Bool {
        return code >= 200 && code <= 300
    }

    public static func isPositiveIntermediate(code: Int64): Bool {
        return code >= 300 && code < 400;
    }
}
