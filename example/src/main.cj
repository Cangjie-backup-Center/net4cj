from commonsNet import hnu.commons.net.ftp.*
from commonsNet import hnu.commons.net.*
from commonsNet import hnu.commons.net.io.*

from std import socket.*
from std import regex.*
from std import io.*
from std import time.*
from std import fs.*
from std import sync.*
from net import tls.*
from std import os.*
from std import os.process.*
from std import convert.Parsable
from std import console.Console

main(args: Array<String>) {

    let ftp = FTPClient()
    // ftp.createCommandSupport()
    ftp.addProtocolCommandListener(PrintCommandListener())
    ftp.configure(FTPClientConfig("WINDOWS"))
    ftp.connect("127.0.0.1")
    ftp.login("anonymous", "")
    ftp.sendCommand("OPTS UTF8", "ON")
    println("Remote system is " + ftp.getSystemType())
    ftp.setFileType(FTP.ASCII_FILE_TYPE)
    ftp.storeFile("/word_upload.txt",File.openRead("D:\\word.txt"))
    ftp.retrieveFile("/word_upload.txt", File("D:\\word_download.txt", OpenOption.CreateOrTruncate(false)))
    let files = ftp.listFiles()
    println(files.size)
    for (f in files) {
        println(f.toFormattedString())
    }

    ftp.disconnect()
    //ftpClientExample(args)
    return 0
}

let USAGE = "Expected Parameters: [options] <hostname> <user> <password> [<remote file> [<local file>]]\n" +
    "\nDefault behavior is to download a file and use ASCII transfer mode.\n" +
    "\t-a - use local active mode (default is local passive)\n" +
    "\t-A - anonymous login (omit user and password parameters)\n" + "\t-b - use binary transfer mode\n" +
    "\t-c cmd - issue arbitrary command (remote is used as a parameter if provided) \n" +
    "\t-d - list directory details using MLSD (remote is used as the pathname if provided)\n" +
    "\t-e - use EPSV with IPv4 (default false)\n" + "\t-E - encoding to use for control channel\n" +
    "\t-f - issue FEAT command (remote and local files are ignored)\n" +
    "\t-h - list hidden files (applies to -l and -n only)\n" + "\t-i - issue SIZE command for a file\n" +
    "\t-k secs - use keep-alive timer (setControlKeepAliveTimeout)\n" +
    "\t-l - list files using LIST (remote is used as the pathname if provided)\n" +
    "\t     Files are listed twice: first in raw mode, then as the formatted parsed data.\n" +
    "\t     N.B. if the wrong server-type is used, output may be lost. Use -U or -S as necessary.\n" +
    "\t-L - use lenient future dates (server dates may be up to 1 day into future)\n" +
    "\t-m - list file details using MDTM (remote is used as the pathname if provided)\n" +
    "\t-n - list file names using NLST (remote is used as the pathname if provided)\n" +
    "\t-p true|false|protocol[,true|false] - use FTPSClient with the specified protocol and/or isImplicit setting\n" +
    "\t-s - store file on server (upload)\n" + "\t-S - systemType set server system type (e.g. UNIX VMS WINDOWS)\n" +
    "\t-t - list file details using MLST (remote is used as the pathname if provided)\n" +
    "\t-U - save unparseable responses\n" +
    "\t-w msec - wait time for keep-alive reply (setControlKeepAliveReplyTimeout)\n" +
    "\t-T  all|valid|none - use one of the built-in TrustManager implementations (none = JVM default)\n" +
    "\t-y format - set default date format string\n" + "\t-Y format - set recent date format string\n" +
    "\t-Z timezone - set the server time zone for parsing LIST responses\n" +
    "\t-z timezone - set the time zone for displaying MDTM, LIST, MLSD, MLST responses\n" +
    "\t-PrH server[:port] - HTTP Proxy host and optional port[80] \n" + "\t-PrU user - HTTP Proxy server user\n" +
    "\t-PrP password - HTTP Proxy server password\n" + "\t-# - add hash display during transfers\n";

class PrintCommandListener <: ProtocolCommandListener {
    public func protocolCommandSent(event: ProtocolCommandEvent): Unit {
        print("--->${event.message}")
    }

    public func protocolReplyReceived(event: ProtocolCommandEvent): Unit {
        print("<---${event.message}")
    }
}

class CSL <: CopyStreamListener {
    private var megsTotal: Int64 = 0

    public override func bytesTransferred(event: CopyStreamEvent): Unit {
        bytesTransferred(event.getTotalBytesTransferred(), event.getBytesTransferred(), event.getStreamSize());
    }

    public override func bytesTransferred(totalBytesTransferred: Int64, bytesTransferred: Int64, streamSize: Int64): Unit {
        let megs = totalBytesTransferred / 1000000
        for (_ in megsTotal..megs) {
            Console.stdErr.write("#")
        }
        megsTotal = megs
    }
}

func ftpClientExample(args: Array<String>): Unit {
    var storeFile = false
    var binaryTransfer = false
    var error = false
    var listFiles = false
    var listNames = false
    var hidden = false
    var localActive = false
    var useEpsvWithIPv4 = false
    var feat = false
    var printHash = false

    var mlst = false
    var mlsd = false
    var mdtm = false
    var saveUnparseable = false

    var size = false

    var lenient = false

    var keepAliveTimeoutSeconds = -1

    var controlKeepAliveReplyTimeoutMillis = -1

    var minParams = 5; // listings require 3 params
    var protocol: ?String = None // SSL protocol
    var doCommand: ?String = None
    var user: ?String = None
    var password: ?String = None
    var serverTimeZoneId: ?String = None
    var displayTimeZoneId: ?String = None
    var serverType: ?String = None
    var defaultDateFormat: ?String = None
    var recentDateFormat: ?String = None
    var base = 0
    while (base < args.size) {
        if (args[base] == "-s") {
            storeFile = true
        } else if (args[base] == "-a") {
            localActive = true
        } else if (args[base] == "-A") {
            user = "anonymous"
            // password = getEnv("user.name") + "@" + InetAddress.getLocalHost().getHostName()
            password = ""
        } else if (args[base] == "-b") {
            binaryTransfer = true
        } else if (args[base] == "-c") {
            doCommand = args[base + 1]
            base++
            minParams = 3
        } else if (args[base] == "-d") {
            mlsd = true
            minParams = 3
        } else if (args[base] == "-e") {
            useEpsvWithIPv4 = true
        } else if (args[base] == "-f") {
            feat = true
            minParams = 3
        } else if (args[base] == "-h") {
            hidden = true
        } else if (args[base] == "-i") {
            size = true
            minParams = 3
        } else if (args[base] == "-k") {
            keepAliveTimeoutSeconds = Int64.parse(args[base + 1])
            base++
        } else if (args[base] == "-l") {
            listFiles = true
            minParams = 3
        } else if (args[base] == "-m") {
            mdtm = true
            minParams = 3
        } else if (args[base] == "-L") {
            lenient = true
        } else if (args[base] == "-n") {
            listNames = true
            minParams = 3
        } else if (args[base] == "-p") {
            protocol = args[base + 1]
            base++
        } else if (args[base] == "-S") {
            serverType = args[base + 1]
            base++
        } else if (args[base] == "-t") {
            mlst = true
            minParams = 3
        } else if (args[base] == "-U") {
            saveUnparseable = true
        } else if (args[base] == "-w") {
            controlKeepAliveReplyTimeoutMillis = Int64.parse(args[base + 1])
            base++
        } else if (args[base] == "-y") {
            defaultDateFormat = args[base + 1]
            base++
        } else if (args[base] == "-Y") {
            recentDateFormat = args[base + 1]
            base++
        } else if (args[base] == "-Z") {
            serverTimeZoneId = args[base + 1]
            base++
        } else if (args[base] == "-z") {
            displayTimeZoneId = args[base + 1]
            base++
        } else if (args[base] == "-#") {
            printHash = true
        } else {
            break;
        }
        base++
    }

    let remain = args.size - base;
    if (user != None) {
        minParams -= 2
    }
    if (remain < minParams) // server, user, pass, remote, local [protocol]
    {
        if (args.size > 0) {
            Console.stdErr.write("Actual Parameters: ${args}")
        }
        Console.stdErr.write(USAGE)
        Process.current.exit(1)
    }

    var server = args[base]
    base++
    var port: UInt16 = 0
    let parts = server.split(":");
    if (parts.size == 2) {
        server = parts[0]
        port = UInt16.parse(parts[1])
    }
    if (user == None) {
        user = args[base]
        base++
        password = args[base]
        base++
    }

    var remote: ?String = None
    if (args.size - base > 0) {
        remote = args[base]
        base++
    }

    var local: ?String = None
    if (args.size - base > 0) {
        local = args[base]
        base++
    }

    let ftp: FTPClient
    if (protocol == None) {
        ftp = FTPClient()
    } else {
        let ftps: FTPSClient
        if (protocol == "true") {
            ftps = FTPSClient(true)
        } else {
            ftps = FTPSClient()
        }
        ftps.setVerifyMode(TrustAll)
        ftp = ftps
    }

    if (printHash) {
        ftp.setCopyStreamListener(CSL())
    }
    if (keepAliveTimeoutSeconds >= 0) {
        ftp.setControlKeepAliveTimeout(Duration.second * keepAliveTimeoutSeconds)
    }
    if (controlKeepAliveReplyTimeoutMillis >= 0) {
        ftp.setControlKeepAliveReplyTimeout(Duration.microsecond * controlKeepAliveReplyTimeoutMillis)
    }

    ftp.setListHiddenFiles(hidden)

    // ftp.createCommandSupport()
    // suppress login details
    ftp.addProtocolCommandListener(PrintCommandListener())

    let config: FTPClientConfig
    if (serverType != None) {
        config = FTPClientConfig(serverType.getOrThrow())
    } else {
        config = FTPClientConfig()
    }
    config.setUnparseableEntries(saveUnparseable)
    if (defaultDateFormat != None) {
        config.setDefaultDateFormatStr(defaultDateFormat)
    }
    if (recentDateFormat != None) {
        config.setRecentDateFormatStr(recentDateFormat)
    }
    ftp.configure(config)

    try {
        let reply: Int64
        if (port <= 0) {
            port = ftp.getDefaultPort()
        }
        ftp.connect(server, port)
        println("Connected to ${server} on ${port}")

        // After connection attempt, you should check the reply code to verify
        // success.
        reply = ftp.getReplyCode()

        if (!FTPReply.isPositiveCompletion(reply)) {
            ftp.disconnect();
            Console.stdErr.write("FTP server refused connection.")
            Process.current.exit(1)
        }
    } catch (e: IOException) {
        if (ftp.isConnected()) {
            try {
                ftp.disconnect();
            } catch (_: IOException) {
                // do nothing
            }
        }
        Console.stdErr.write("Could not connect to server.")
        e.printStackTrace()
        Process.current.exit(1)
    }

    try {
        if (!ftp.login(user.getOrThrow(), password.getOrThrow())) {
            ftp.logout()
            error = true
        } else {
            println("Remote system is " + ftp.getSystemType())

            if (binaryTransfer) {
                ftp.setFileType(FTP.BINARY_FILE_TYPE)
            } else {
                // in theory this should not be necessary as servers should default to ASCII,
                // but they don't all do so - see NET-500
                ftp.setFileType(FTP.ASCII_FILE_TYPE)
            }

            // Use passive mode as default because most of us are
            // behind firewalls these days.
            if (localActive) {
                ftp.enterLocalActiveMode()
            } else {
                ftp.enterLocalPassiveMode()
            }

            ftp.setUseEPSVwithIPv4(useEpsvWithIPv4)

            if (storeFile) {
                try (input = File.openRead(local.getOrThrow())) {
                    ftp.storeFile(remote.getOrThrow(), input)
                }

                // if (keepAliveTimeoutSeconds > 0) {
                //     showCslStats(ftp)
                // }
            }
                    // Allow multiple list types for single invocation
                    else if (listFiles || mlsd || mdtm || mlst || listNames || size) {
                if (mlsd) {
                    for (f in ftp.mlistDir(remote)) {
                        println(f.getRawListing())
                        println(f.toFormattedString(displayTimeZoneId))
                    }
                }
                if (mdtm) {
                    let f = ftp.mdtmFile(remote.getOrThrow())
                    if (let Some(f) <- f) {
                        println(f.getRawListing())
                        println(f.toFormattedString(displayTimeZoneId))
                    } else {
                        println("File not found")
                    }
                }
                if (mlst) {
                    let f = ftp.mlistFile(remote.getOrThrow())
                    if (let Some(f) <- f) {
                        println(f.toFormattedString(displayTimeZoneId))
                    }
                }
                if (listNames) {
                    for (s in ftp.listNames(remote).getOrThrow()) {
                        println(s)
                    }
                }
                if (size) {
                    println("Size=${ftp.getSize(remote.getOrThrow())}")
                }
                // Do this last because it changes the client
                if (listFiles) {
                    if (lenient || serverTimeZoneId != None) {
                        config.setLenientFutureDates(lenient);
                        if (serverTimeZoneId != None) {
                            config.setServerTimeZone(TimeZone.load(serverTimeZoneId.getOrThrow()))
                        }
                        ftp.configure(config);
                    }

                    for (f in ftp.listFiles(remote)) {
                        println(f.getRawListing())
                        println(f.toFormattedString(displayTimeZoneId))
                    }
                }
            } else if (feat) {
                // boolean feature check
                if (let Some(remote) <- remote) { // See if the command is present
                    if (ftp.hasFeature(remote)) {
                        println("Has feature: " + remote);
                    } else if (FTPReply.isPositiveCompletion(ftp.getReplyCode())) {
                        println("FEAT " + remote + " was not detected");
                    } else {
                        println("Command failed: " + ftp.getReplyString());
                    }

                    // Strings feature check
                    let features = ftp.featureValues(remote);
                    if (features != None) {
                        for (f in features.getOrThrow()) {
                            println("FEAT " + remote + "=" + f + ".")
                        }
                    } else if (FTPReply.isPositiveCompletion(ftp.getReplyCode())) {
                        println("FEAT " + remote + " is not present");
                    } else {
                        println("Command failed: " + ftp.getReplyString());
                    }
                } else if (ftp.features()) {
                    //Command listener has already printed the output
                } else {
                    println("Failed: " + ftp.getReplyString())
                }
            } else if (doCommand != None) {
                if (ftp.doCommand(doCommand.getOrThrow(), remote.getOrThrow())) {
                    //                  Command listener has already printed the output
                    //                    for(String s : ftp.getReplyStrings()) {
                    //                        System.out.println(s);
                    //                    }
                } else {
                    println("Failed: " + ftp.getReplyString())
                }
            } else {
                try (output = File(local.getOrThrow(), OpenOption.Create(false))) {
                    ftp.retrieveFile(remote.getOrThrow(), output);
                }

                // if (keepAliveTimeoutSeconds > 0) {
                //     showCslStats(ftp);
                // }
            }

            ftp.noop(); // check that control connection is working OK

            ftp.logout();
        }
    } catch (e: FTPConnectionClosedException) {
        error = true
        Console.stdErr.write("Server closed connection.");
        e.printStackTrace();
    } catch (e: IOException) {
        error = true
        e.printStackTrace();
    } finally {
        if (ftp.isConnected()) {
            try {
                ftp.disconnect();
            } catch (_) {
                // do nothing
            }
        }
    }
}

//   func showCslStats(  ftp:FTPClient) {
//     let stats = ftp.getCslDebug()
//     System.out.println("CslDebug=" + Arrays.toString(stats));

// }
