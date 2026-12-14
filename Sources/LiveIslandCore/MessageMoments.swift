import Foundation

/// Whether a new message gets a moment in the island, like the iPhone's island when
/// a notification comes in: briefly open with the message, then in the closed notch a while.
public enum MessagePop {
    /// How long the island stays open with the message (unless the person points at it).
    public static let briefDuration: TimeInterval = 5
    /// How long the closed notch shows it after that, unless it's read sooner.
    public static let shownFor: TimeInterval = 12
    /// How old a message may be and still pop: a service catching up (WhatsApp's history
    /// sync) writes old messages as new ones, and those must stay quiet.
    public static let freshness: TimeInterval = 10 * 60

    /// What's going on around the message.
    public struct Context: Equatable, Sendable {
        /// "Stay quiet in Focus" (Settings), and whether a Focus is on (nil: macOS won't say).
        public var quietInFocus: Bool
        public var focused: Bool?
        /// The service's own app is in front: the person is already there.
        public var serviceInFront: Bool

        public init(quietInFocus: Bool, focused: Bool?, serviceInFront: Bool) {
            self.quietInFocus = quietInFocus
            self.focused = focused
            self.serviceInFront = serviceInFront
        }
    }

    /// Whether this message pops. Never an old one (a service catching up), never in a Focus
    /// when the person asked for quiet (the same rule as agent sounds), never while the
    /// service's app is in front; muted and archived conversations and groups as its settings say.
    public static func shouldPop(_ message: IncomingMessage, options: MessageOptions, context: Context,
                                 now: Date = Date()) -> Bool {
        guard now.timeIntervalSince(message.date) <= MessagePop.freshness else { return false }
        guard SoundPolicy.mayPlay(quietInFocus: context.quietInFocus, focused: context.focused) else { return false }
        guard !context.serviceInFront else { return false }
        if (message.isMuted || message.isArchived) && !options.popMuted { return false }
        if message.isGroup && !options.popGroups { return false }
        return true
    }

    /// The message to show from a batch: the newest one that pops. A burst shows once, with
    /// the latest word.
    public static func pick(_ messages: [IncomingMessage], options: MessageOptions, context: Context,
                            now: Date = Date()) -> IncomingMessage? {
        messages.filter { shouldPop($0, options: options, context: context, now: now) }
            .max { ($0.date, $0.serial) < ($1.date, $1.serial) }
    }
}

/// Notices when the conversation of the message on show has been read in its app, so its
/// moment can go. Only a drop counts: a message may be written a moment before its
/// conversation's unread count goes up, and that first zero isn't the person reading it.
public struct MessageReadWatch: Equatable, Sendable {
    public private(set) var conversation: String?
    private var sawUnread = false

    public init() {}

    /// `conversation`: the key (`ConversationRef.key`) of the conversation on show, nil for none.
    public mutating func watch(_ conversation: String?) {
        if conversation != self.conversation { sawUnread = false }
        self.conversation = conversation
    }

    /// `unread`: unread counts by conversation key (one that isn't there has none). True
    /// once, when the watched conversation's count drops to zero after it was seen above it.
    public mutating func observe(_ unread: [String: Int]) -> Bool {
        guard let conversation else { return false }
        if (unread[conversation] ?? 0) != 0 {
            sawUnread = true
            return false
        }
        guard sawUnread else { return false }
        self.conversation = nil
        sawUnread = false
        return true
    }
}
