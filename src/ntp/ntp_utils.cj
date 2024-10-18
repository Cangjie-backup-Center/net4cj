package commonsNet.ntp

import std.unicode.*
import std.math.*

/**
 * NtpUtils 是一个常用的 NTP 工具类，提供了多个静态方法来处理 NTP（Network Time Protocol）相关的操作。
 */
public class NtpUtils {

    /**
     * 将 32 位整数地址转换为 IPv4 地址字符串格式 "%d.%d.%d.%d"。
     *
     * @param address 32 位地址
     * @return IPv4 地址的字符串表示形式
     */
    public static func getHostAddress(address: Int32): String {
        return "${address >> 24 & 0xFF}.${address >> 16 & 0xFF}.${address >> 8 & 0xFF}.${address >> 0 & 0xFF}"
    }

    /**
     * 返回消息模式类型（RFC 1305）的字符串表示。
     *
     * @param mode 模式类型
     * @return 模式名称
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
     * 将 NTP 数据包的参考标识符作为 IP 地址返回。
     *
     * @param packet NTP 数据包
     * @return 数据包参考 ID（作为 IP 地址）的字符串表示形式 "%d.%d.%d.%d"
     */
    public static func getRefAddress(packet: ?NtpV3Packet): String {
        let address: Int32
        if (packet.isNone()) {
            address = 0
        } else {
            address = packet.getOrThrow().getReferenceId()
        }
        return getHostAddress(address)
    }

    /**
     * 获取参考时钟字符串（如 GPS、WWV、LCL）。如果字符串无效（非 ASCII 字符），则返回空字符串 ""。
     *
     * 可参考http://www.eecis.udel.edu/~mills/ntp/html/refclock.html#list
     *
     * @param message 要检查的消息
     * @return 参考时钟字符串
     */
    public static func getReferenceClock(message: ?NtpV3Packet): String {
        if (message.isNone()) {
            //println("message is none")
            return ""
        }
        let refId: Int32 = message.getOrThrow().getReferenceId()
        if (refId == 0) {
            //println("refid is none")
            return ""
        }
        let buf: StringBuilder = StringBuilder(4);
        // start at highest-order byte (0x4c434c00 -> LCL)
        var shiftBits: Int32 = 24
        while (shiftBits >= 0) {
            let c: Rune = Rune(refId >> shiftBits & 0xff)
            if (c == Rune(0)) { // 0-terminated ASCII string
                break
            }
            if (!(c.isLetter() || c.isNumber())) {
                //println("is nor letter")
                return ""
            }
            buf.append(c)
            shiftBits -= 8
        }
        return buf.toString()
    }

    /**
     * 将一个 UInt32 类型的整数转换为相同16进制表示的 Int32 类型整数。
     *
     * @param orinumber 原 UInt32 类型整数
     * @return 对应的 Int32 类型整数
     */
    public static func UInt32toInt32(orinumber: UInt32): Int32 {
        var returnnumber: Int32
        if (orinumber >> 31 == 1) {
            returnnumber = -Int32(Int32.Max - Int32(orinumber & 0x7fffffff) + 1)
        } else {
            returnnumber = Int32(orinumber)
        }
        return returnnumber
    }

    /**
     * 将一个 UInt64 类型的整数转换为相同16进制表示的 Int64 类型整数。
     *
     * @param orinumber 原 UInt64 类型整数
     * @return 对应的 Int64 类型整数
     */
    public static func UInt64toInt64(orinumber: UInt64): Int64 {
        var returnnumber: Int64
        if (orinumber >> 63 == 1) {
            returnnumber = -Int64(Int64.Max - Int64(orinumber & 0x7fffffffffffffff) + 1)
        } else {
            returnnumber = Int64(orinumber)
        }
        return returnnumber
    }

    /**
     * 将一个 UInt8 类型的整数转换为相同16进制表示的 Int8 类型整数。
     *
     * @param orinumber 原 UInt8 类型整数
     * @return 对应的 Int8 类型整数
     */
    public static func UInt8toInt8(orinumber: UInt8): Int8 {
        var returnnumber: Int8
        if (orinumber >> 7 == 1) {
            returnnumber = -Int8(Int8.Max - Int8(orinumber & 0x7f) + 1)
        } else {
            returnnumber = Int8(orinumber)
        }
        return returnnumber
    }
}
