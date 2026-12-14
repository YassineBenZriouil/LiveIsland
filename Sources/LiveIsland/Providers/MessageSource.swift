import AppKit
import LiveIslandCore

/// Where a connected service stands, and what it has: its conversations (read only while the
/// Messages tab is on screen) and its unread counts.
struct MessageSourceSnapshot: Equatable {
    var status: MessageSourceStatus = .off
    /// Recent conversations, newest first.
    var conversations: [Conversation] = []
    /// Unread counts by conversation key (those with none aren't listed).
    var unread: [String: Int] = [:]
    /// The conversations among `unread` that are muted: they don't light the tab's dot.
    var muted: Set<String> = []
}

/// A look at a service: where it stands, and the messages that came in since the last look.
struct MessageSourceUpdate {
    var snapshot: MessageSourceSnapshot
    var messages: [IncomingMessage]
}

/// One chat service the island shows messages from (WhatsApp, for now). Each reads its own
/// app's data on its own terms and hands over the neutral types; the island does the rest.
///
/// A source does nothing until `start()`, and after `stop()` it has dropped everything it read
/// and watches nothing: a service that isn't connected costs nothing and touches nothing.
@MainActor
protocol MessageSource: AnyObject {
    var service: MessageService { get }
    var snapshot: MessageSourceSnapshot { get }
    var onUpdate: ((MessageSourceUpdate) -> Void)? { get set }
    /// The Messages tab is on screen: read the conversation list too, not just what's new.
    var isVisible: Bool { get set }
    /// Whether the service's own app is in front: the person is already reading it.
    var isInFront: Bool { get }
    /// Pictures, loaded when first drawn and kept in memory only.
    var avatars: MessageAvatars { get }

    func start()
    func stop()
    /// Look again now (Settings' "Check again", after a permission may have been granted).
    func recheck()
    /// The link that opens a conversation in the service's app, for the person's click.
    func link(for conversation: ConversationRef) async -> URL?
}

/// Pictures for conversations, read the first time one is drawn and kept in memory only
/// (never copied to disk), until the service is disconnected.
@MainActor
final class MessageAvatars: ObservableObject {
    @Published private(set) var images: [String: NSImage] = [:]
    /// Asked for already, found or not, so a missing picture isn't looked for on every redraw.
    private var asked = Set<String>()
    private let candidates: @Sendable (String) -> [URL]
    private let queue = DispatchQueue(label: "com.ybz.liveisland.messages.avatars", qos: .utility)
    private static let limit = 120

    /// `candidates`: where a picture reference may be on disk, inside the service's own folder only.
    init(candidates: @escaping @Sendable (String) -> [URL]) {
        self.candidates = candidates
    }

    /// The picture, if loaded; otherwise starts loading it (views redraw when it's in).
    func image(for reference: String?) -> NSImage? {
        guard let reference, !reference.isEmpty else { return nil }
        if let image = images[reference] { return image }
        guard !asked.contains(reference) else { return nil }
        asked.insert(reference)
        let urls = candidates(reference)
        queue.async {
            let image = urls.lazy.compactMap { url -> NSImage? in
                guard FileManager.default.isReadableFile(atPath: url.path) else { return nil }
                return NSImage(contentsOf: url)
            }.first
            guard let image else { return }
            let loaded = LoadedImage(image: image)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    // Disconnected meanwhile: drop it.
                    guard self.asked.contains(reference) else { return }
                    if self.images.count >= Self.limit { self.images.removeAll() }
                    self.images[reference] = loaded.image
                }
            }
        }
        return nil
    }

    /// For screenshots with example data: a placeholder picture under a made-up reference.
    func set(_ image: NSImage, for reference: String) {
        asked.insert(reference)
        images[reference] = image
    }

    func clear() {
        asked.removeAll()
        if !images.isEmpty { images.removeAll() }
    }
}

/// An image handed from the loading queue to the main thread, once.
private struct LoadedImage: @unchecked Sendable {
    let image: NSImage
}
