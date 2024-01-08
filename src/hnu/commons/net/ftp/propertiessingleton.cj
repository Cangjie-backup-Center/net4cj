package hnu.commons.net.ftp;

from std import io.IOException;
from std import io.InputStream;

public class PropertiesSingleton {

    //需要Properties
    let PROPERTIES : Properties;

    let  resourceAsStream : InputStream= FTPClient.class.getResourceAsStream(SYSTEM_TYPE_PROPERTIES);
    Properties p = null;
    if (resourceAsStream != null) {
        p = new Properties();
        try {
            p.load(resourceAsStream);
        } catch (e : IOException) {
            // Ignored
        } finally {
            try {
                resourceAsStream.close();
            } catch (e : IOException) {
                // Ignored
            }
        }
    }
    PROPERTIES = p;

}