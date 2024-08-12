package hnu.commons.net.ntp

from std import unicode.*

public class NtpUtils {

    /**
     * Returns 32-bit integer address to IPv4 address string "%d.%d.%d.%d" format.
     *
     * @param address the 32-bit address
     * @return the raw IP address in a string format.
     */
    public static func getHostAddress(address: Int32): String {
        return "${address >> 24 & 0xFF}.${address >> 16 & 0xFF}.${address >> 8 & 0xFF}.${address >> 0 & 0xFF}"
    }

    /**
     * Return human-readable name of message mode type (RFC 1305).
     *
     * @param mode the mode type
     * @return mode name
     */
    public static func getModeName(mode: UInt32): String {
        match (mode) {
            case 0 => return "Reserved"
            case 1 => return "Symmetric Active"
            case 2 => return "Symmetric Passive"
            case 3 => return "Client"
            case 4 => return "Server"
            case 5 => return "Broadcast"
            case 6 => return "Control"
            case 7 => return "Private"
            case _ => return "Unknown"
        }
    }
    /**
     * Returns NTP packet reference identifier as IP address.
     *
     * @param packet NTP packet
     * @return the packet reference id (as IP address) in "%d.%d.%d.%d" format.
     */
    public static func getRefAddress(packet: ?NtpV3Packet): String {
        let address: Int32
        if (packet.isNone()) {
            address = 0
        } else {
            address = Int32(packet.getOrThrow().getReferenceId())
        }
        return getHostAddress(address)
    }

    /**
     * Get refId as reference clock string (e.g. GPS, WWV, LCL). If string is invalid (non-ASCII character) then returns empty string "". For details refer to
     * the <A HREF="http://www.eecis.udel.edu/~mills/ntp/html/refclock.html#list">Comprehensive List of Clock Drivers</A>.
     *
     * @param message the message to check
     * @return reference clock string if primary NTP server
     */
    public static func getReferenceClock(message: ?NtpV3Packet): String {
        if (message.isNone()) {
            return ""
        }
        let refId: Int32 = Int32(message.getOrThrow().getReferenceId())
        if (refId == 0) {
            return ""
        }
        let buf: StringBuilder = StringBuilder(4);
        // start at highest-order byte (0x4c434c00 -> LCL)
        var shiftBits: Int32 = 24
        while (shiftBits >= 0) {
            let c: Char = Char(refId >> shiftBits & 0xff)
            if (c == '0') { // 0-terminated ASCII string
                break
            }
            if (!(c.isLetter() || c.isNumber())) {
                return ""
            }
            buf.append(c)
            shiftBits -= 8
        }
        return buf.toString()
    }
}
