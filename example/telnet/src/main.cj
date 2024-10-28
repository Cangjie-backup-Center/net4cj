package telnet

import std.io.StringReader
import std.console.Console
import commonsNet.telnet.*

main(): Int64 {
    let telnet = TelnetClient()
    telnet.connect("127.0.0.1")

    spawn {
        let reader = StringReader(telnet.getInputStream().getOrThrow())
        try {
            while (let Some(ch) <- reader.read()) {
                Console.stdOut.write(ch)
            }
        } catch (e: Exception) {
            e.printStackTrace()
        } finally {
            println("disconnect")
            telnet.disconnect()
        }
    }

    let out = telnet.getOutputStream().getOrThrow()
    while (let Some(line) <- Console.stdIn.readln()) {
        if (telnet.isConnected()) {
            out.write("${line}\r\n".toArray())
            out.flush()
        } else {
            break
        }
    }
    telnet.disconnect()

    return 0
}
