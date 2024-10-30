package tftp

import commonsNet.tftp.*
import std.fs.File
import std.fs.OpenOption
import std.fs.Path
import std.random.Random

main(): Int64 {
    let tftp_ip = "127.0.0.1"
    let tftp_text = "../doc/user_manual.md"
    let tftp_photo = "../doc/readme-image/readme-icon-introduction.png"
    
    let tftp_client = TFTPClient()
    tftp_client.open()
    tftp_client.setMaxTimeouts(6)
    let textName = Random().nextInt64().toString() + ".txt"
    let textFile = File(tftp_text, OpenOption.Open(true, false))

    //上传文件tftp_text，并命名为textName
    tftp_client.sendFile(textName, TFTP.ASCII_MODE, textFile, tftp_ip)
    textFile.close()
    
    let photoName = Random().nextInt64().toString() + ".png"
    let photoFile = File(tftp_photo, OpenOption.Open(true, false))

    //上传文件tftp_photo,并命名为textFile
    tftp_client.sendFile(photoName, TFTP.BINARY_MODE, photoFile, tftp_ip)
    photoFile.close()
    
    //下载服务器中的textName
    let textLocal = File(textName, OpenOption.Create(true))
    tftp_client.receiveFile(textName, TFTP.ASCII_MODE, textLocal, tftp_ip)
    textLocal.close()

    //下载服务器中的textFile
    let photoLocal = File(photoName, OpenOption.Create(true))
    tftp_client.receiveFile(photoName, TFTP.BINARY_MODE, photoLocal, tftp_ip)
    photoLocal.close()
    
    //File.delete(textName)
    //File.delete(photoName)
    tftp_client.close()
    
    return 0
}
