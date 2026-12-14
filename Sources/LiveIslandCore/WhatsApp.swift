import Foundation

// WhatsApp, the first service connected to Messages. Its data is the WhatsApp Mac app's own
// database (`WhatsAppStore` has the SQL); this file maps the rows into the neutral message
// types and builds the `whatsapp://` links. Nothing here touches the disk.

/// What a WhatsApp address (a JID) points at, from its suffix.
public enum WhatsAppJIDKind: Equatable, Sendable {
    /// `<phone>@s.whatsapp.net`.
    case person
    /// `<lid>@lid`: a person known by a linked id. Its phone number, if WhatsApp has it, is in
    /// `LID.sqlite`.
    case personByLID
    /// `<id>@g.us`.
    case group
    /// `<id>@newsletter`: a channel. Never shown.
    case channel
    /// `…@broadcast`, `status@broadcast`: broadcast lists and status updates. Never shown.
    case broadcast
    case unknown

    public init(jid: String?) {
        let jid = (jid ?? "").lowercased()
        if jid.hasSuffix("@s.whatsapp.net") || jid.hasSuffix("@c.us") { self = .person }
        else if jid.hasSuffix("@lid") { self = .personByLID }
        else if jid.hasSuffix("@g.us") { self = .group }
        else if jid.hasSuffix("@newsletter") { self = .channel }
        else if jid.hasSuffix("@broadcast") { self = .broadcast }
        else { self = .unknown }
    }

    /// Chats the island lists and pops for: people and groups.
    public var isShown: Bool {
        switch self {
        case .person, .personByLID, .group: return true
        case .channel, .broadcast, .unknown: return false
        }
    }
}

public extension MessageKind {
    /// From `ZWAMESSAGE.ZMESSAGETYPE`. The codes are the iPhone app's (the Mac app shares its
    /// database), recalled rather than documented, so anything unknown is `.unknown` and still
    /// shows as "Message". `mediaPath` tells a voice message (`.opus`) from an audio file.
    init(whatsAppCode code: Int?, mediaPath: String? = nil) {
        switch code ?? 0 {
        case 0: self = .text
        case 1: self = .image
        case 2: self = .video
        case 3:
            let path = (mediaPath ?? "").lowercased()
            // A voice message is an .opus; with no file yet (still downloading), it's most
            // likely one too: audio files are rarer.
            self = path.isEmpty || path.hasSuffix(".opus") || path.hasSuffix(".ogg") ? .voice : .audio
        case 4: self = .contact
        case 5: self = .location
        case 6: self = .system
        case 7: self = .link
        case 8: self = .document
        case 11: self = .gif
        case 14: self = .deleted
        case 15: self = .sticker
        case 46: self = .poll
        case let other: self = .unknown(other)
        }
    }
}

/// Core Data dates count seconds from 1 January 2001.
public enum WhatsAppDate {
    /// Seconds between 1970 and 2001.
    public static let offset: TimeInterval = 978_307_200

    public static func date(_ coreData: Double?) -> Date? {
        guard let coreData, coreData.isFinite, coreData != 0 else { return nil }
        return Date(timeIntervalSince1970: coreData + offset)
    }
}

/// A value read from SQLite, kept as SQLite typed it.
public enum WhatsAppValue: Equatable, Sendable {
    case integer(Int64)
    case real(Double)
    case text(String)
    case blob(Data)
    case null

    public var int: Int64? {
        switch self {
        case .integer(let value): return value
        case .real(let value): return value.isFinite ? Int64(exactly: value.rounded(.towardZero)) : nil
        case .text(let value): return Int64(value)
        case .blob, .null: return nil
        }
    }

    public var double: Double? {
        switch self {
        case .integer(let value): return Double(value)
        case .real(let value): return value
        case .text(let value): return Double(value)
        case .blob, .null: return nil
        }
    }

    /// Text, or a blob that is UTF-8 text (some name columns are stored that way). Empty is nil.
    public var string: String? {
        let value: String?
        switch self {
        case .text(let text): value = text
        case .blob(let data): value = String(data: data, encoding: .utf8)
        case .integer, .real, .null: value = nil
        }
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed?.isEmpty == false ? trimmed : nil
    }

    /// A Core Data flag: NULL counts as 0 (Core Data leaves a column NULL when it was never set).
    public var flag: Bool { (int ?? 0) != 0 }
}

/// A result row, by the column names `WhatsAppQuery` gives its columns.
public typealias WhatsAppRow = [String: WhatsAppValue]

/// WhatsApp's rows as the neutral message types. Every filter that decides what the person
/// sees is here, not in the SQL, and NULL flags count as 0.
public enum WhatsAppMapping {
    /// The conversation in the neutral model, from the chat's JID.
    public static func ref(jid: String, name: String?) -> ConversationRef {
        ConversationRef(service: .whatsApp, id: jid, name: chatName(name, jid: jid),
                        isGroup: WhatsAppJIDKind(jid: jid) == .group, handle: phone(fromJID: jid))
    }

    /// A message row from `WhatsAppQuery.newMessages`, if it's one the person received: not
    /// their own, not a group event or WhatsApp's own note, not deleted, in a chat that's
    /// shown (a person or a group, not removed or locked). Muted and archived stay on the
    /// message: whether those pop is a setting (`MessagePop`).
    public static func message(_ row: WhatsAppRow, now: Date = Date()) -> IncomingMessage? {
        guard let serial = row["pk"]?.int, let jid = row["jid"]?.string,
              let date = WhatsAppDate.date(row["date"]?.double)
        else { return nil }
        if row["fromMe"]?.flag == true || row["groupEvent"]?.flag == true { return nil }
        if row["removed"]?.flag == true || row["hidden"]?.flag == true { return nil }
        let jidKind = WhatsAppJIDKind(jid: jid)
        guard jidKind.isShown else { return nil }
        let kind = MessageKind(whatsAppCode: row["type"]?.int.map(Int.init), mediaPath: row["mediaPath"]?.string)
        if kind == .system || kind == .deleted { return nil }
        let sender = jidKind == .group
            ? (row["memberName"]?.string ?? row["memberFirstName"]?.string ?? row["pushName"]?.string
                ?? row["memberJID"]?.string.flatMap(phone(fromJID:)).map { "+" + $0 })
            : nil
        let duration = row["duration"]?.double.flatMap { $0 > 0 && $0.isFinite ? $0 : nil }
        return IncomingMessage(
            service: .whatsApp, serial: serial, conversation: ref(jid: jid, name: row["name"]?.string),
            sender: sender, kind: kind, text: kind.textIsContent ? row["text"]?.string : nil, date: date,
            duration: kind.hasLength ? duration : nil,
            isMuted: isMuted(row["mutedUntil"]?.double, now: now), isArchived: row["archived"]?.flag ?? false,
            picture: row["picture"]?.string ?? row["groupPicture"]?.string)
    }

    /// A chat row from `WhatsAppQuery.chats`, if the list shows it: a person or a group with
    /// at least one message, not removed, locked or archived.
    public static func conversation(_ row: WhatsAppRow, now: Date = Date()) -> Conversation? {
        guard row["pk"]?.int != nil, let jid = row["jid"]?.string else { return nil }
        if row["removed"]?.flag == true || row["hidden"]?.flag == true || row["archived"]?.flag == true { return nil }
        guard WhatsAppJIDKind(jid: jid).isShown, let lastDate = WhatsAppDate.date(row["lastDate"]?.double) else { return nil }
        let lastKind = MessageKind(whatsAppCode: row["lastType"]?.int.map(Int.init))
        return Conversation(
            ref: ref(jid: jid, name: row["name"]?.string),
            unread: unreadCount(row["unread"]?.int), lastDate: lastDate,
            lastText: lastKind.textIsContent ? lastText(row) : nil, lastKind: lastKind,
            lastFromMe: row["lastFromMe"]?.flag ?? false, isMuted: isMuted(row["mutedUntil"]?.double, now: now),
            isArchived: false, picture: row["picture"]?.string ?? row["groupPicture"]?.string)
    }

    /// The chat's last words: the last message's own text. The chat's `ZLASTMESSAGETEXT` is
    /// only a fallback, because recent WhatsApp versions keep an encoded record there (base64
    /// of a protobuf), which must never show as text.
    static func lastText(_ row: WhatsAppRow) -> String? {
        if let text = row["lastMessageText"]?.string, !text.isEmpty { return text }
        guard let text = row["lastText"]?.string, !looksEncoded(text) else { return nil }
        return text
    }

    /// One long run of base64 with no spaces, with symbols or digits in it (a long word has
    /// none), that decodes to bytes that aren't text.
    static func looksEncoded(_ text: String) -> Bool {
        guard text.count >= 32, text.contains(where: { "+/0123456789".contains($0) }),
              text.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "+/=".contains($0)) }) else { return false }
        var padded = text
        while padded.count % 4 != 0 { padded += "=" }
        guard let data = Data(base64Encoded: padded) else { return false }
        return String(data: data, encoding: .utf8) == nil || data.contains { $0 < 0x09 }
    }

    /// Rows can repeat when a join matches twice (two pictures for one address): the first of
    /// each chat, newest first, at most `limit`.
    public static func conversations(_ rows: [WhatsAppRow], limit: Int = 30, now: Date = Date()) -> [Conversation] {
        var seen = Set<String>()
        let list = rows.compactMap { conversation($0, now: now) }.filter { seen.insert($0.id).inserted }
        return Array(list.sorted { ($0.lastDate ?? .distantPast) > ($1.lastDate ?? .distantPast) }.prefix(limit))
    }

    /// New messages, each once, oldest first.
    public static func messages(_ rows: [WhatsAppRow], now: Date = Date()) -> [IncomingMessage] {
        var seen = Set<Int64>()
        return rows.compactMap { message($0, now: now) }.filter { seen.insert($0.serial).inserted }
            .sorted { $0.serial < $1.serial }
    }

    /// The muted ones among the unread chats (from `WhatsAppQuery.unread`): they don't light
    /// the Messages tab's dot.
    public static func mutedUnread(_ rows: [WhatsAppRow], now: Date = Date()) -> Set<String> {
        Set(rows.compactMap { row in
            guard let jid = row["jid"]?.string, isMuted(row["mutedUntil"]?.double, now: now) else { return nil }
            return ref(jid: jid, name: nil).key
        })
    }

    /// Unread counts by conversation key, for the chats the island would show (from
    /// `WhatsAppQuery.unread`).
    public static func unread(_ rows: [WhatsAppRow]) -> [String: Int] {
        var counts: [String: Int] = [:]
        for row in rows {
            guard let jid = row["jid"]?.string, WhatsAppJIDKind(jid: jid).isShown,
                  row["removed"]?.flag != true, row["hidden"]?.flag != true, row["archived"]?.flag != true
            else { continue }
            let count = unreadCount(row["unread"]?.int)
            if count > 0 { counts[ref(jid: jid, name: nil).key] = count }
        }
        return counts
    }

    /// A negative count is a chat marked as unread: one.
    static func unreadCount(_ value: Int64?) -> Int {
        let count = Int(clamping: value ?? 0)
        return count < 0 ? 1 : count
    }

    /// Muted while the mute's end is still ahead. "Always" is stored as a date far ahead; any
    /// negative value is taken as "always" too.
    public static func isMuted(_ until: Double?, now: Date) -> Bool {
        guard let until, until.isFinite, until != 0 else { return false }
        if until < 0 { return true }
        return Date(timeIntervalSince1970: until + WhatsAppDate.offset) > now
    }

    /// The phone number a person's JID carries: `447700900123@s.whatsapp.net` → `447700900123`.
    public static func phone(fromJID jid: String) -> String? {
        guard WhatsAppJIDKind(jid: jid) == .person else { return nil }
        return WhatsAppLink.digits(String(jid.prefix { $0 != "@" }))
    }

    /// The chat's name as WhatsApp shows it; with none, the number (or "WhatsApp group").
    static func chatName(_ name: String?, jid: String) -> String {
        if let name = name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty { return name }
        if let phone = phone(fromJID: jid) { return "+" + phone }
        return WhatsAppJIDKind(jid: jid) == .group ? "WhatsApp group" : "WhatsApp contact"
    }
}

/// The `whatsapp://` link that opens a chat in WhatsApp's own app. Only ever opened on the
/// person's click.
public enum WhatsAppLink {
    /// A person with a known number: `whatsapp://send?phone=<digits>`. A group:
    /// `whatsapp://send?jid=<id>@g.us`. A person known only by a linked id with no number
    /// opens WhatsApp itself: there's no documented link to such a chat.
    public static func url(for conversation: ConversationRef) -> URL? {
        guard conversation.service == .whatsApp else { return nil }
        if WhatsAppJIDKind(jid: conversation.id) == .group {
            return URL(string: "whatsapp://send?jid=" + encode(conversation.id))
        }
        if let phone = conversation.handle.flatMap(digits) {
            return URL(string: "whatsapp://send?phone=" + phone)
        }
        return URL(string: "whatsapp://app")
    }

    /// Unreserved characters only (RFC 3986), everything else percent-encoded, so a JID can't
    /// add a parameter.
    static func encode(_ value: String) -> String {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
    }

    /// The digits of a phone number, however it's written: "+44 7700 900123", "447700900123@s.whatsapp.net".
    public static func digits(_ text: String) -> String? {
        let number = text.prefix { $0 != "@" }.filter { $0.isASCII && $0.isNumber }
        return number.count >= 5 && number.count <= 20 ? String(number) : nil
    }
}

public enum WhatsAppPicture {
    /// Where a picture path from the database may be, inside WhatsApp's container only: a
    /// path that leads elsewhere (`..`, another folder) is ignored. Relative paths are tried
    /// against the container and its `Media/Profile`, with and without a picture extension.
    public static func candidates(_ path: String?, container: URL) -> [URL] {
        guard let path, !path.isEmpty, !path.contains("\0") else { return [] }
        let root = container.standardizedFileURL.path
        let prefix = root.hasSuffix("/") ? root : root + "/"
        var bases: [URL]
        if path.hasPrefix("/") {
            bases = [URL(fileURLWithPath: path)]
        } else {
            let relative = path.hasPrefix("./") ? String(path.dropFirst(2)) : path
            bases = [container.appendingPathComponent(relative)]
            if !relative.hasPrefix("Media/") {
                bases.append(container.appendingPathComponent("Media/Profile").appendingPathComponent(relative))
            }
        }
        var urls: [URL] = []
        for base in bases.map(\.standardizedFileURL) where base.path.hasPrefix(prefix) {
            urls.append(base)
            if base.pathExtension.isEmpty {
                urls.append(base.appendingPathExtension("jpg"))
                urls.append(base.appendingPathExtension("thumb"))
            }
        }
        return urls
    }
}
