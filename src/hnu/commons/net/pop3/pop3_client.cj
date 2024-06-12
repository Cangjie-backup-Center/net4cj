package hnu.commons.net.pop3

from std import convert.*
from std import regex.*
from crypto import digest.*
from std import crypto.digest.*
from encoding import hex.*

import hnu.commons.net.io.DotTerminatedMessageReader

public open class POP3Client <: POP3 {

    private static func parseStatus(line: String): ?POP3MessageInfo {
        var num: Int64 = 0
        var size: Int64 = 0

        let tokenizer = Regex("\\S+").matcher(line)
        if (tokenizer.allCount() == 0) {
            return None
        }

        try {
            num = Int64.parse(tokenizer.find().getOrThrow().matchStr())
            let nextToken = tokenizer.find()
            if (nextToken.isNone()) {
                return None
            }
            size = Int64.parse(nextToken.getOrThrow().matchStr())
        } catch (e: Exception) {
            return None
        }

        return POP3MessageInfo(num, size)
    }

    private static func parseUID(_line: String): ?POP3MessageInfo {
        var num: Int64 = 0
        var line = _line

        let tokenizer = Regex("\\S+").matcher(line)
        if (tokenizer.allCount() == 0) {
            return None
        }

        try {
            num = Int64.parse(tokenizer.find().getOrThrow().matchStr())
            let nextToken = tokenizer.find()
            if (nextToken.isNone()) {
                return None
            }
            line = nextToken.getOrThrow().matchStr()
        } catch (e: Exception) {
            return None
        }

        return POP3MessageInfo(num, line)
    }

    /**
     * Send a CAPA command to the POP3 server.
     *
     * @return True if the command was successful, false if not.
     * @throws IOException If a network I/O error occurs in the process of sending the CAPA command.
     * @since 3.1 (was previously in ExtendedPOP3Client)
     */
    public func capa(): Bool {
        if (sendCommand(POP3Command.CAPA) == POP3Reply.OK) {
            getAdditionalReply()
            return true
        }
        return false

    }

    /**
     * Delete a message from the POP3 server. The message is only marked for deletion by the server. If you decide to unmark the message, you must issue a
     * {@link #reset reset } command. Messages marked for deletion are only deleted by the server on {@link #logout logout }.
     * A deletion attempt can only succeed if the client is in the {@link org.apache.commons.net.pop3.POP3#TRANSACTION_STATE TRANSACTION_STATE } .
     *
     * @param messageId The message number to delete.
     * @return True if the deletion attempt was successful, false if not.
     * @throws IOException If a network I/O error occurs in the process of sending the delete command.
     */
    public func deleteMessage(messageId: Int64): Bool {
        if (getState() == TRANSACTION_STATE) {
            return sendCommand(POP3Command.DELE, messageId.toString()) == POP3Reply.OK
        }
        return false
    }

    /**
     * List an individual message. A list attempt can only succeed if the client is in the {@link org.apache.commons.net.pop3.POP3#TRANSACTION_STATE
     * TRANSACTION_STATE } . Returns a POP3MessageInfo instance containing the number of the listed message and the size of the message in bytes. Returns null
     * if the list attempt fails (e.g., if the specified message number does not exist).
     *
     * @param messageId The number of the message list.
     * @return A POP3MessageInfo instance containing the number of the listed message and the size of the message in bytes. Returns null if the list attempt
     *         fails.
     * @throws IOException If a network I/O error occurs in the process of sending the list command.
     */
    public func listMessage(messageId: Int64): ?POP3MessageInfo {
        if (getState() != TRANSACTION_STATE) {
            return None
        }
        if (sendCommand(POP3Command.LIST, messageId.toString()) != POP3Reply.OK) {
            return None
        }
        return parseStatus(lastReplyLine.getOrThrow()[3..])
    }

    /**
     * List all messages. A list attempt can only succeed if the client is in the {@link org.apache.commons.net.pop3.POP3#TRANSACTION_STATE TRANSACTION_STATE }
     * . Returns an array of POP3MessageInfo instances, each containing the number of a message and its size in bytes. If there are no messages, this method
     * returns a zero length array. If the list attempt fails, it returns null.
     *
     * @return An array of POP3MessageInfo instances representing all messages in the order they appear in the mailbox, each containing the number of a message
     *         and its size in bytes. If there are no messages, this method returns a zero length array. If the list attempt fails, it returns null.
     * @throws IOException If a network I/O error occurs in the process of sending the list command.
     */
    public func listMessages(): ?Array<POP3MessageInfo> {
        if (getState() != TRANSACTION_STATE) {
            return None
        }
        if (sendCommand(POP3Command.LIST) != POP3Reply.OK) {
            return None
        }
        getAdditionalReply()

        // This could be a zero length array if no messages present
        var messages = Array<POP3MessageInfo>(replyLines.size - 2, item: POP3MessageInfo()) // skip first and last lines

        let en = replyLines.iterator() // Skip first line
        en.next()
        // Fetch lines.
        for (i in 0..messages.size) {
            messages.set(i, parseStatus(en.next().getOrThrow()).getOrThrow())
        }

        return messages
    }

    /**
     * List the unique identifier for a message. A list attempt can only succeed if the client is in the
     * {@link org.apache.commons.net.pop3.POP3#TRANSACTION_STATE TRANSACTION_STATE } . Returns a POP3MessageInfo instance containing the number of the listed
     * message and the unique identifier for that message. Returns null if the list attempt fails (e.g., if the specified message number does not exist).
     *
     * @param messageId The number of the message list.
     * @return A POP3MessageInfo instance containing the number of the listed message and the unique identifier for that message. Returns null if the list
     *         attempt fails.
     * @throws IOException If a network I/O error occurs in the process of sending the list unique identifier command.
     */
    public func listUniqueIdentifier(messageId: Int64): ?POP3MessageInfo {
        if (getState() != TRANSACTION_STATE) {
            return None
        }
        if (sendCommand(POP3Command.UIDL, messageId.toString()) != POP3Reply.OK) {
            return None
        }
        return parseUID(lastReplyLine.getOrThrow()[3..])
    }

    /**
     * List the unique identifiers for all messages. A list attempt can only succeed if the client is in the
     * {@link org.apache.commons.net.pop3.POP3#TRANSACTION_STATE TRANSACTION_STATE } . Returns an array of POP3MessageInfo instances, each containing the number
     * of a message and its unique identifier. If there are no messages, this method returns a zero length array. If the list attempt fails, it returns null.
     *
     * @return An array of POP3MessageInfo instances representing all messages in the order they appear in the mailbox, each containing the number of a message
     *         and its unique identifier If there are no messages, this method returns a zero length array. If the list attempt fails, it returns null.
     * @throws IOException If a network I/O error occurs in the process of sending the list unique identifier command.
     */
    public func listUniqueIdentifiers(): ?Array<POP3MessageInfo> {
        if (getState() != TRANSACTION_STATE) {
            return None
        }
        if (sendCommand(POP3Command.UIDL) != POP3Reply.OK) {
            return None
        }
        getAdditionalReply()

        // This could be a zero length array if no messages present
        var messages = Array<POP3MessageInfo>(replyLines.size - 2, item: POP3MessageInfo()) // skip first and last lines

        var en = replyLines.iterator() // skip first line
        en.next()
        // Fetch lines.
        for (i in 0..messages.size) {
            messages.set(i, parseStatus(en.next().getOrThrow()).getOrThrow())
        }

        return messages
    }

    /**
     * Login to the POP3 server with the given user and password. You must first connect to the server with
     * {@link org.apache.commons.net.SocketClient#connect connect } before attempting to log in. A login attempt is only valid if the client is in the
     * {@link org.apache.commons.net.pop3.POP3#AUTHORIZATION_STATE AUTHORIZATION_STATE }. After logging in, the client enters the
     * {@link org.apache.commons.net.pop3.POP3#TRANSACTION_STATE TRANSACTION_STATE }.
     *
     * @param user The account name being logged in to.
     * @param password The plain text password of the account.
     * @return True if the login attempt was successful, false if not.
     * @throws IOException If a network I/O error occurs in the process of logging in.
     */
    public func login(user: String, password: String): Bool {
        if (getState() != AUTHORIZATION_STATE) {
            return false
        }

        if (sendCommand(POP3Command.USER, user) != POP3Reply.OK) {
            return false
        }

        if (sendCommand(POP3Command.PASS, password) != POP3Reply.OK) {
            return false
        }

        setState(TRANSACTION_STATE)

        return true
    }

    /**
     * Login to the POP3 server with the given username and authentication information. Use this method when connecting to a server requiring authentication
     * using the APOP command. Because the timestamp produced in the greeting banner varies from server to server, it is not possible to consistently extract
     * the information. Therefore, after connecting to the server, you must call {@link org.apache.commons.net.pop3.POP3#getReplyString getReplyString } and
     * parse out the timestamp information yourself.
     * <p>
     * You must first connect to the server with {@link org.apache.commons.net.SocketClient#connect connect } before attempting to log in. A login attempt is
     * only valid if the client is in the {@link org.apache.commons.net.pop3.POP3#AUTHORIZATION_STATE AUTHORIZATION_STATE }. After logging in, the client
     * enters the {@link org.apache.commons.net.pop3.POP3#TRANSACTION_STATE TRANSACTION_STATE }. After connecting, you must parse out the server specific
     * information to use as a timestamp, and pass that information to this method. The secret is a shared secret known to you and the server. See RFC 1939 for
     * more details regarding the APOP command.
     *
     * @param user  The account name being logged in to.
     * @param timestamp The timestamp string to combine with the secret.
     * @param secret    The shared secret which produces the MD5 digest when combined with the timestamp.
     * @return True if the login attempt was successful, false if not.
     * @throws IOException              If a network I/O error occurs in the process of logging in.
     * @throws NoSuchAlgorithmException If the MD5 encryption algorithm cannot be instantiated by the Java runtime system.
     */
    public func login(user: String, _timestamp: String, secret: String): Bool {
        var mddigest: Array<Byte>
        var buffer = StringBuilder(256)
        var digestBuffer = StringBuilder(128)  
        var md5 = MD5()
        var timestamp = _timestamp

        if (getState() != AUTHORIZATION_STATE) {
            return false
        }

        timestamp += secret
        mddigest = digest(md5, timestamp)     
        digestBuffer.append(toHexString(mddigest))

        buffer.append(user)
        buffer.append(' ')
        buffer.append(digestBuffer.toString())

        if (sendCommand(POP3Command.APOP, buffer.toString()) != POP3Reply.OK) {
            return false
        }

        setState(TRANSACTION_STATE)
        return true
    }

    /**
     * Logout of the POP3 server. To fully disconnect from the server you must call {@link org.apache.commons.net.pop3.POP3#disconnect disconnect }. A logout
     * attempt is valid in any state. If the client is in the {@link org.apache.commons.net.pop3.POP3#TRANSACTION_STATE TRANSACTION_STATE } , it enters the
     * {@link org.apache.commons.net.pop3.POP3#UPDATE_STATE UPDATE_STATE } on a successful logout.
     *
     * @return True if the logout attempt was successful, false if not.
     * @throws IOException If a network I/O error occurs in the process of logging out.
     */
    public func logout(): Bool {
        if (getState() == TRANSACTION_STATE) {
            setState(UPDATE_STATE)
        }
        sendCommand(POP3Command.QUIT)
        return replyCode == POP3Reply.OK
    }

    /**
     * Send a NOOP command to the POP3 server. This is useful for keeping a connection alive since most POP3 servers will time out after 10 minutes of
     * inactivity. A noop attempt will only succeed if the client is in the {@link org.apache.commons.net.pop3.POP3#TRANSACTION_STATE TRANSACTION_STATE } .
     *
     * @return True if the noop attempt was successful, false if not.
     * @throws IOException If a network I/O error occurs in the process of sending the NOOP command.
     */
    public func noop(): Bool {
        if (getState() == TRANSACTION_STATE) {
            return sendCommand(POP3Command.NOOP) == POP3Reply.OK
        }
        return false
    }

    /**
     * Reset the POP3 session. This is useful for undoing any message deletions that may have been performed. A reset attempt can only succeed if the client is
     * in the {@link org.apache.commons.net.pop3.POP3#TRANSACTION_STATE TRANSACTION_STATE } .
     *
     * @return True if the reset attempt was successful, false if not.
     * @throws IOException If a network I/O error occurs in the process of sending the reset command.
     */
    public func reset(): Bool {
        if (getState() == TRANSACTION_STATE) {
            return sendCommand(POP3Command.RSET) == POP3Reply.OK
        }
        return false
    }

    /**
     * Retrieve a message from the POP3 server. A retrieve message attempt can only succeed if the client is in the
     * {@link org.apache.commons.net.pop3.POP3#TRANSACTION_STATE TRANSACTION_STATE }
     * <p>
     * You must not issue any commands to the POP3 server (i.e., call any other methods) until you finish reading the message from the returned BufferedReader
     * instance. The POP3 protocol uses the same stream for issuing commands as it does for returning results. Therefore, the returned BufferedReader actually
     * reads directly from the POP3 connection. After the end of message has been reached, new commands can be executed and their replies read. If you do not
     * follow these requirements, your program will not work properly.
     *
     * @param messageId The number of the message to fetch.
     * @return A DotTerminatedMessageReader instance from which the entire message can be read. This can safely be cast to a {@link java.io.BufferedReader
     *         BufferedReader} in order to use the {@link java.io.BufferedReader#readLine() BufferedReader#readLine()} method. Returns null if the retrieval
     *         attempt fails (e.g., if the specified message number does not exist).
     * @throws IOException If a network I/O error occurs in the process of sending the retrieve message command.
     */
    public func retrieveMessage(messageId: Int64): ?DotTerminatedMessageReader<StreamingSocket>{
        if (getState() != TRANSACTION_STATE) {
            return None
        }
        if (sendCommand(POP3Command.RETR, messageId.toString()) != POP3Reply.OK) {
            return None
        }

        return DotTerminatedMessageReader(StringReader(_socket_.getOrThrow()))
    }

    /**
     * Retrieve only the specified top number of lines of a message from the POP3 server. A retrieve top lines attempt can only succeed if the client is in the
     * {@link org.apache.commons.net.pop3.POP3#TRANSACTION_STATE TRANSACTION_STATE }
     * <p>
     * You must not issue any commands to the POP3 server (i.e., call any other methods) until you finish reading the message from the returned BufferedReader
     * instance. The POP3 protocol uses the same stream for issuing commands as it does for returning results. Therefore, the returned BufferedReader
     * actually reads directly from the POP3 connection. After the end of message has been reached, new commands can be executed and their replies read.
     * If you do not follow these requirements, your program will not work properly.
     *
     * @param messageId The number of the message to fetch.
     * @param numLines  The top number of lines to fetch. This must be &gt;= 0.
     * @return A DotTerminatedMessageReader instance from which the specified top number of lines of the message can be read. This can safely be cast to a
     *         {@link java.io.BufferedReader BufferedReader} in order to use the {@link java.io.BufferedReader#readLine() BufferedReader#readLine()} method.
     *         Returns null if the retrieval attempt fails (e.g., if the specified message number does not exist).
     * @throws IOException If a network I/O error occurs in the process of sending the top command.
     */
    public func retrieveMessageTop(messageId: Int64, numLines: Int64):?DotTerminatedMessageReader<StreamingSocket>  {
        if (numLines < 0 || getState() != TRANSACTION_STATE) {
            return None
        }
        if (sendCommand(POP3Command.TOP, messageId.toString() + " " + numLines.toString()) != POP3Reply.OK) {
            return None
        }

        return DotTerminatedMessageReader(StringReader(_socket_.getOrThrow()))
    }

    /**
     * Gets the mailbox status. A status attempt can only succeed if the client is in the {@link org.apache.commons.net.pop3.POP3#TRANSACTION_STATE
     * TRANSACTION_STATE } . Returns a POP3MessageInfo instance containing the number of messages in the mailbox and the total size of the messages in bytes.
     * Returns null if the status the attempt fails.
     *
     * @return A POP3MessageInfo instance containing the number of messages in the mailbox and the total size of the messages in bytes. Returns null if the
     *         status the attempt fails.
     * @throws IOException If a network I/O error occurs in the process of sending the status command.
     */
    public func status(): ?POP3MessageInfo {
        if (getState() != TRANSACTION_STATE) {
            return None
        }
        if (sendCommand(POP3Command.STAT) != POP3Reply.OK) {
            return None
        }
        return parseStatus(lastReplyLine.getOrThrow()[3..])
    }

}
