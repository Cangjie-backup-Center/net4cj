package hnu.commons.net.telnet

/**
 * 实现 telnet 窗口大小选项 
 *
 */
public class WindowSizeOptionHandler <: TelnetOptionHandler {
    /**
     * 窗口大小选项
     */
    protected static let WINDOW_SIZE = 31

    /**
     * 水平尺寸
     */
    private var width = 80

    /**
     * 垂直尺寸
     */
    private var height = 24

    /**
     * 构造函数：初始和接受行为标志设置为 false
     *
     * @param nWidth  - 窗口宽度
     * @param nHeight - 窗口高度
     */
    public init(nWidth: Int64, nHeight: Int64) {
        super(TelnetOption.WINDOW_SIZE, false, false, false, false)

        width = nWidth
        height = nHeight
    }

    /**
     * 构造函数：允许定义此选项的本地/远程激活所需的初始设置，以及在收到此选项的本地/远程激活请求时的行为。
     * <p>
     *
     * @param nWidth       - 窗口宽度
     * @param nHeight      - 窗口高度
     * @param initlocal    - 如果设置为 true，则连接时会发送 WILL。
     * @param initremote   - 如果设置为 true，则连接时会发送 DO 。
     * @param acceptlocal  - 如果设置为 true，则接受任何 DO 请求。
     * @param acceptremote - 如果设置为 true，则接受任何 WILL 请求。
     */
    public init(nWidth: Int64, nHeight: Int64, initlocal: Bool, initremote: Bool, acceptlocal: Bool, acceptremote: Bool) {
        super(TelnetOption.WINDOW_SIZE, initlocal, initremote, acceptlocal, acceptremote)

        width = nWidth
        height = nHeight
    }

    /**
     * 实现 TelnetOptionHandler 的抽象方法。这将把客户端的高度和宽度发送到服务器。
     *
     * @return 发送到远程系统的数组
     */
    public override func startSubnegotiationLocal(): ?Array<Int64> {
        let nCompoundWindowSize = width * 0x10000 + height
        var nResponseSize = 5
        var nIndex: Int64 = 1
        var nShift: Int64 = 24
        var nTurnedOnBits: Int64

        if (width % 0x100 == 0xFF) {
            nResponseSize += 1
        }

        if (width / 0x100 == 0xFF) {
            nResponseSize += 1
        }

        if (height % 0x100 == 0xFF) {
            nResponseSize += 1
        }

        if (height / 0x100 == 0xFF) {
            nResponseSize += 1
        }

        // 分配响应数组
        var response = Array<Int64>(nResponseSize, item: 0)

        // 构建响应数组。
        // 1. 输入选项名称。
        // 2. 循环遍历窗口大小并填充值，
        // 3.如果需要，复制“ff”。

        response[0] = WINDOW_SIZE 
        while (nIndex < nResponseSize) {
            nTurnedOnBits = 0xFF;
            nTurnedOnBits <<= nShift
            response[nIndex] = (nCompoundWindowSize & nTurnedOnBits) >> nShift

            if (response[nIndex] == 0xff) {
                nIndex++
                response[nIndex] = 0xff
            }
            nShift -= 8
            nIndex++
        }

        return response
    }

}
