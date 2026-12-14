import Foundation

// Messages in the island: new messages from the person's chat apps, and their recent
// conversations, from every connected service. A service (WhatsApp, for now the only one)
// maps its own data into these neutral types; everything the island shows and decides works
// on them. Message text and names live in memory only: never write them anywhere, never log them.

/// A chat app the island can show messages from. Off until the person connects it in
/// Settings › Messages.
public enum MessageService: String, CaseIterable, Codable, Sendable {
    case whatsApp = "whatsapp"

    /// The service's name, in copy and as the small mark beside a conversation.
    public var displayName: String {
        switch self {
        case .whatsApp: return "WhatsApp"
        }
    }
}

/// What a message is. Services map their own types into these; anything unknown shows as
/// "Message".
public enum MessageKind: Equatable, Sendable {
    case text
    case image
    case video
    /// A recorded voice message.
    case voice
    /// An audio file sent as one.
    case audio
    case contact
    case location
    /// A group event or another note from the service itself. Never pops.
    case system
    case link
    case document
    case gif
    case deleted
    case sticker
    case poll
    case unknown(Int)

    /// The word for it, in the island and in VoiceOver.
    public var label: String {
        switch self {
        case .text, .link, .unknown, .system: return "Message"
        case .image: return "Photo"
        case .video: return "Video"
        case .voice: return "Voice message"
        case .audio: return "Audio"
        case .contact: return "Contact"
        case .location: return "Location"
        case .document: return "Document"
        case .gif: return "GIF"
        case .deleted: return "Deleted message"
        case .sticker: return "Sticker"
        case .poll: return "Poll"
        }
    }

    /// An outline SF Symbol for the kind, beside the preview; nil for plain text.
    public var symbol: String? {
        switch self {
        case .text, .link, .unknown, .system: return nil
        case .image: return "photo"
        case .video: return "video"
        case .voice: return "mic"
        case .audio: return "headphones"
        case .contact: return "person.crop.circle"
        case .location: return "mappin.and.ellipse"
        case .document: return "doc"
        case .gif: return "photo.on.rectangle"
        case .deleted: return "nosign"
        case .sticker: return "face.smiling"
        case .poll: return "chart.bar.xaxis"
        }
    }

    /// Whether its text is something a person wrote and may be shown: a caption, a poll's
    /// question, a document's name. A deleted message's text is gone.
    public var textIsContent: Bool {
        switch self {
        case .deleted, .system: return false
        default: return true
        }
    }

    /// Whether it has a length worth saying.
    public var hasLength: Bool { self == .voice || self == .audio || self == .video }

    /// Plain text: the text is the whole message.
    var isPlain: Bool {
        switch self {
        case .text, .link, .unknown: return true
        default: return false
        }
    }
}

/// Which conversation, on which service: what opening it needs now, and what replying will
/// need in the next phase.
public struct ConversationRef: Equatable, Hashable, Sendable {
    public var service: MessageService
    /// The service's own id for the conversation (a WhatsApp JID).
    public var id: String
    public var name: String
    public var isGroup: Bool
    /// A service address the conversation can be reached at besides its id, when known
    /// (a WhatsApp person's phone number, digits only).
    public var handle: String?

    public init(service: MessageService, id: String, name: String, isGroup: Bool = false, handle: String? = nil) {
        self.service = service
        self.id = id
        self.name = name
        self.isGroup = isGroup
        self.handle = handle
    }

    /// Unique across services: `whatsapp:<id>`.
    public var key: String { "\(service.rawValue):\(id)" }
}

/// What the island can do with a conversation besides showing and opening it. Replies come in
/// the next phase, one message per press, through the service's own app; until then the reply
/// button doesn't exist anywhere.
public enum MessageCapabilities {
    public static func canReply(_ service: MessageService) -> Bool {
        switch service {
        case .whatsApp: return false
        }
    }
}

/// One conversation, as the Messages tab lists it.
public struct Conversation: Equatable, Identifiable, Sendable {
    public var ref: ConversationRef
    public var unread: Int
    public var lastDate: Date?
    /// The last message's text.
    public var lastText: String?
    public var lastKind: MessageKind
    public var lastFromMe: Bool
    public var isMuted: Bool
    public var isArchived: Bool
    /// Where its picture is, in the service's own terms (its source loads it).
    public var picture: String?

    public init(ref: ConversationRef, unread: Int = 0, lastDate: Date? = nil, lastText: String? = nil,
                lastKind: MessageKind = .text, lastFromMe: Bool = false, isMuted: Bool = false,
                isArchived: Bool = false, picture: String? = nil) {
        self.ref = ref
        self.unread = unread
        self.lastDate = lastDate
        self.lastText = lastText
        self.lastKind = lastKind
        self.lastFromMe = lastFromMe
        self.isMuted = isMuted
        self.isArchived = isArchived
        self.picture = picture
    }

    public var id: String { ref.key }
    public var name: String { ref.name }
    public var isGroup: Bool { ref.isGroup }
    public var service: MessageService { ref.service }
}

/// One message someone sent the person.
public struct IncomingMessage: Equatable, Identifiable, Sendable {
    public var service: MessageService
    /// The service's own order for messages: only ever grows (WhatsApp's row id).
    public var serial: Int64
    public var conversation: ConversationRef
    /// Who wrote it, in a group; nil in a conversation with one person.
    public var sender: String?
    public var kind: MessageKind
    public var text: String?
    public var date: Date
    /// Seconds, for a voice message, an audio file or a video.
    public var duration: TimeInterval?
    public var isMuted: Bool
    public var isArchived: Bool
    public var picture: String?

    public init(service: MessageService, serial: Int64, conversation: ConversationRef, sender: String? = nil,
                kind: MessageKind = .text, text: String? = nil, date: Date, duration: TimeInterval? = nil,
                isMuted: Bool = false, isArchived: Bool = false, picture: String? = nil) {
        self.service = service
        self.serial = serial
        self.conversation = conversation
        self.sender = sender
        self.kind = kind
        self.text = text
        self.date = date
        self.duration = duration
        self.isMuted = isMuted
        self.isArchived = isArchived
        self.picture = picture
    }

    /// Unique across services: `whatsapp:<serial>`.
    public var id: String { "\(service.rawValue):\(serial)" }
    public var isGroup: Bool { conversation.isGroup }
}

/// What a service's messages may do, from its settings under Settings › Messages.
public struct MessageOptions: Equatable, Sendable {
    /// Show what messages say (off: only their kind, "Message", "Photo").
    public var showText: Bool
    /// Pop for muted and archived conversations (off: like the apps themselves, they stay quiet).
    public var popMuted: Bool
    /// Pop for group messages.
    public var popGroups: Bool

    public init(showText: Bool = true, popMuted: Bool = false, popGroups: Bool = true) {
        self.showText = showText
        self.popMuted = popMuted
        self.popGroups = popGroups
    }
}

/// Where a connected service stands, for Settings, the Messages tab and diagnostics.
public enum MessageSourceStatus: Equatable, Sendable {
    /// Not connected: nothing is read or watched.
    case off
    /// Connected, the first look not done yet.
    case starting
    /// The service's app or its data isn't on this Mac.
    case notInstalled
    /// macOS refused to open the service's files: LiveIsland needs Full Disk Access.
    case needsAccess
    /// The data opened but something required is missing: an update changed it.
    case unsupported(missing: [String])
    /// It couldn't be read just now (busy, or being replaced); the next change tries again.
    case unavailable
    case ready

    /// What Settings and the tab say, in a sentence.
    public func summary(_ service: MessageService) -> String {
        let name = service.displayName
        switch self {
        case .off: return "Not connected"
        case .starting: return "Looking for \(name)…"
        case .notInstalled: return "\(name) isn't set up on this Mac. Install it and sign in."
        case .needsAccess: return "LiveIsland needs Full Disk Access to read \(name)'s messages on this Mac."
        case .unsupported(let missing):
            return "This version of \(name) keeps its messages differently, so LiveIsland can't read them. Missing: "
                + missing.prefix(3).joined(separator: ", ") + (missing.count > 3 ? "…" : "")
        case .unavailable: return "\(name)'s messages couldn't be read just now. LiveIsland tries again on the next message."
        case .ready: return "Connected"
        }
    }

    public var isReady: Bool { self == .ready }
}

// MARK: - Lists

public enum MessageLists {
    /// Every connected service's conversations in one list, newest first, at most `limit`.
    public static func merged(_ lists: [[Conversation]], limit: Int = 30) -> [Conversation] {
        var seen = Set<String>()
        return lists.joined()
            .filter { seen.insert($0.id).inserted }
            .sorted { ($0.lastDate ?? .distantPast) > ($1.lastDate ?? .distantPast) }
            .prefix(limit).map { $0 }
    }
}

// MARK: - Words

/// Everything the island says about a message, with what the person allowed: message text
/// only with "Show message text" on and nothing shared on screen. Text that mustn't show is
/// replaced, not just blurred, so it isn't in tooltips or VoiceOver either.
public enum MessageText {
    /// The longest preview kept, in characters; the view cuts it to its lines anyway.
    public static let previewLength = 160

    /// "Voice message · 0:12", "Photo · Look at this", "See you at 8". With text hidden,
    /// only the kind: "Message", "Photo", "Voice message · 0:12".
    public static func preview(_ message: IncomingMessage, showText: Bool, hidingDetails: Bool) -> String {
        preview(kind: message.kind, text: message.text, duration: message.duration, showText: showText && !hidingDetails)
    }

    /// The list's line under a name, with "You: " for the person's own last message.
    public static func preview(_ conversation: Conversation, showText: Bool, hidingDetails: Bool) -> String {
        let shown = showText && !hidingDetails
        let line = preview(kind: conversation.lastKind, text: conversation.lastText, duration: nil, showText: shown)
        return conversation.lastFromMe && shown ? "You: " + line : line
    }

    static func preview(kind: MessageKind, text: String?, duration: TimeInterval?, showText: Bool) -> String {
        let body = showText && kind.textIsContent ? text.map(oneLine).flatMap { $0.isEmpty ? nil : $0 } : nil
        if kind.isPlain { return cut(body ?? kind.label) }
        var parts = [kind.label]
        if let duration, kind.hasLength { parts.append(Format.clock(duration.rounded())) }
        if let body { parts.append(body) }
        return cut(parts.joined(separator: " · "))
    }

    /// The whole message for the open island: its text as written (line breaks kept), or
    /// its kind when it has none or text is hidden.
    public static func body(_ message: IncomingMessage, showText: Bool, hidingDetails: Bool) -> String {
        let length = message.kind.hasLength ? message.duration.map { " · " + Format.clock($0.rounded()) } ?? "" : ""
        guard showText, !hidingDetails, let text = message.text, message.kind.textIsContent, !text.isEmpty else {
            return message.kind.label + length
        }
        return message.kind.isPlain ? text : message.kind.label + length + "\n" + text
    }

    /// The title above a preview: "Sam", or "Alex · Studio group" in a group.
    public static func title(_ message: IncomingMessage) -> String {
        guard message.isGroup, let sender = message.sender else { return message.conversation.name }
        return "\(sender) · \(message.conversation.name)"
    }

    /// One sentence for VoiceOver. With details hidden: no names, no text.
    public static func spoken(_ message: IncomingMessage, showText: Bool, hidingDetails: Bool) -> String {
        if hidingDetails { return "New \(message.service.displayName) message" }
        let name = message.conversation.name
        var who = "Message from \(name)"
        if message.isGroup {
            who = message.sender.map { "\($0) in \(name)" } ?? "Message in \(name)"
        }
        let what: String
        if message.kind.isPlain {
            what = showText ? (message.text.map(oneLine) ?? "") : ""
        } else {
            let length = message.kind.hasLength ? message.duration.map { ", " + Spoken.duration($0) } ?? "" : ""
            what = message.kind.label + length + (showText ? (message.text.map { ": " + oneLine($0) } ?? "") : "")
        }
        return what.isEmpty ? who : "\(who): \(what)"
    }

    /// One sentence for a conversation in the list, for VoiceOver.
    public static func spoken(_ conversation: Conversation, showText: Bool, hidingDetails: Bool) -> String {
        var parts = [hidingDetails ? (conversation.isGroup ? "Group" : "Conversation") : conversation.name]
        if conversation.unread > 0 { parts.append(Spoken.count(conversation.unread, "unread message", "unread messages")) }
        if conversation.isMuted { parts.append("muted") }
        parts.append(preview(conversation, showText: showText, hidingDetails: hidingDetails))
        return parts.joined(separator: ", ")
    }

    /// Up to two letters for an avatar with no picture: "Sam Lee" → "SL", "studio" → "S".
    /// nil for a number or a name with no letters: the avatar shows a person symbol instead.
    public static func initials(_ name: String) -> String? {
        let words = name.split(whereSeparator: { $0.isWhitespace || $0 == "-" || $0 == "_" })
        let letters = words.compactMap { word in word.first(where: \.isLetter) }.prefix(2)
        guard !letters.isEmpty else { return nil }
        return String(letters).uppercased()
    }

    /// Lines folded into one, runs of spaces into one.
    static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    static func cut(_ text: String) -> String {
        text.count > previewLength ? String(text.prefix(previewLength - 1)) + "…" : text
    }
}

/// When a message or conversation was last active, the way chat apps' lists say it: the time
/// today, "Yesterday", the weekday this week, else the date. "Now" for the last minute.
public final class MessageTime: @unchecked Sendable {
    private let format: TaskTimeFormat
    private let calendar: Calendar
    private let locale: Locale
    private let timeZone: TimeZone
    private let lock = NSLock()
    private var formatters: [String: DateFormatter] = [:]

    public init(locale: Locale = .autoupdatingCurrent, timeZone: TimeZone = .autoupdatingCurrent) {
        self.locale = locale
        self.timeZone = timeZone
        format = TaskTimeFormat(locale: locale, timeZone: timeZone)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = locale
        self.calendar = calendar
    }

    public func text(_ date: Date, now: Date = Date()) -> String {
        let age = now.timeIntervalSince(date)
        if age >= -60, age < 60 { return "Now" }
        if calendar.isDate(date, inSameDayAs: now) { return format.short(date, now: now) }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return "Yesterday"
        }
        return formatted(date, template: age > 0 && age < 6 * 86_400 ? "EEE" : "dMMM")
    }

    /// Forgets the patterns, so the next time follows a changed 12/24-hour setting or language.
    public func reset() {
        format.reset()
        lock.lock()
        formatters.removeAll()
        lock.unlock()
    }

    private func formatted(_ date: Date, template: String) -> String {
        lock.lock()
        defer { lock.unlock() }
        if let formatter = formatters[template] { return formatter.string(from: date) }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.setLocalizedDateFormatFromTemplate(template)
        formatters[template] = formatter
        return formatter.string(from: date)
    }
}
