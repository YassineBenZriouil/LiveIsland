import AppKit
import CoreServices
import Foundation
import LiveIslandCore
import os
import SQLite3

private let log = Logger(subsystem: "com.ybz.liveisland", category: "whatsapp")

/// WhatsApp as a Messages source: reads new messages and the recent chats from the WhatsApp
/// Mac app's own database, read-only. Off until the person connects WhatsApp in Settings ›
/// Messages; until then (and once it's disconnected) it doesn't look at WhatsApp's files at all.
///
/// No polling: FSEvents says when WhatsApp writes its database (`ChatStorage.sqlite` or its
/// `-wal`), coalesced over a quarter second, and only then does the worker queue open the
/// store, read what's new after the last message seen and close it again. The store is
/// opened `mode=ro` with `PRAGMA query_only`, never `immutable` (that would skip the WAL,
/// where the newest messages are), and each read is one short statement, finalised at once,
/// so WhatsApp's checkpoints are never held up.
///
/// Privacy: message text and names stay in memory, in the snapshot and the island's views.
/// They're never written to disk and never logged; the log has counts and status only.
@MainActor
final class WhatsAppMonitor: MessageSource {
    let service = MessageService.whatsApp

    nonisolated static let bundleIdentifier = "net.whatsapp.WhatsApp"

    /// WhatsApp's shared container, or a folder with an example store for tests and screenshots
    /// (`LIVEISLAND_WHATSAPP_CONTAINER`), never the person's.
    nonisolated static let container: URL = ProcessInfo.processInfo.environment["LIVEISLAND_WHATSAPP_CONTAINER"]
        .map { URL(fileURLWithPath: $0, isDirectory: true) }
        ?? FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Group Containers/group.net.whatsapp.WhatsApp.shared", isDirectory: true)

    nonisolated static var store: URL { container.appendingPathComponent("ChatStorage.sqlite") }
    nonisolated static var lidStore: URL { container.appendingPathComponent("LID.sqlite") }

    var onUpdate: ((MessageSourceUpdate) -> Void)?
    private(set) var snapshot = MessageSourceSnapshot()
    /// Profile pictures from `Media/Profile`, inside WhatsApp's container only.
    let avatars = MessageAvatars { WhatsAppPicture.candidates($0, container: WhatsAppMonitor.container) }

    /// The Messages tab is on screen: the chat list is read too, not just what's new.
    var isVisible = false {
        didSet {
            guard isVisible != oldValue, running else { return }
            if isVisible { refresh(after: 0) }
        }
    }

    private let worker = WhatsAppWorker()
    private var stream: FSEventStreamRef?
    private var running = false
    /// A look is already on its way: further events in the meantime fold into one more look
    /// after it (`again`), so a write during a look is never missed.
    private var queued = false
    private var again = false

    func start() {
        guard !running else { return }
        running = true
        snapshot = MessageSourceSnapshot(status: .starting)
        log.notice("WhatsApp connected: watching its container")
        worker.queue.async { [worker] in worker.reset() }
        startWatching()
        refresh(after: 0)
    }

    /// Turned off: the stream stops, what was read is dropped, and the next start begins again
    /// from the newest message, so nothing from the time it was off pops.
    func stop() {
        guard running else { return }
        running = false
        stopStream()
        worker.queue.async { [worker] in worker.reset() }
        avatars.clear()
        snapshot = MessageSourceSnapshot()
        queued = false
        again = false
        log.notice("WhatsApp disconnected: stopped watching")
    }

    /// Settings' "Check again", and after Full Disk Access may have been granted.
    func recheck() {
        guard running else { return }
        if stream == nil { startWatching() }
        refresh(after: 0)
    }

    /// The diagnostics: installed, running, readable, schema. Only while it's on.
    func check() async -> WhatsAppCheck {
        let installed = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.bundleIdentifier) != nil
        let running = !NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleIdentifier).isEmpty
        let worker = self.worker
        let (readable, missing): (Bool?, [String]?) = await withCheckedContinuation { continuation in
            worker.queue.async { continuation.resume(returning: worker.check()) }
        }
        return WhatsAppCheck(installed: installed, running: running, readable: readable, missing: missing)
    }

    /// The link that opens the chat. A person WhatsApp knows only by a linked id gets their
    /// phone number from `LID.sqlite` first, when it's there.
    func link(for conversation: ConversationRef) async -> URL? {
        var resolved = conversation
        if conversation.handle == nil, WhatsAppJIDKind(jid: conversation.id) == .personByLID, running {
            let worker = self.worker
            let jid = conversation.id
            resolved.handle = await withCheckedContinuation { continuation in
                worker.queue.async { continuation.resume(returning: worker.phone(forLID: jid)) }
            }
        }
        return WhatsAppLink.url(for: resolved)
    }

    /// Whether WhatsApp is the app in front: the person is already reading it.
    var isInFront: Bool {
        NSWorkspace.shared.frontmostApplication?.bundleIdentifier == Self.bundleIdentifier
    }

    // MARK: - Reading

    private func refresh(after delay: TimeInterval) {
        guard running else { return }
        guard !queued else {
            again = true
            return
        }
        queued = true
        let withChats = isVisible
        worker.queue.asyncAfter(deadline: .now() + delay) { [worker] in
            let result = worker.look(chats: withChats)
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self.publish(result, withChats: withChats) }
            }
        }
    }

    private func publish(_ result: WhatsAppWorker.Result, withChats: Bool) {
        queued = false
        guard running else { return }
        Logger(subsystem: "com.ybz.liveisland", category: "whatsapp-diag")
            .notice("look status=\(String(describing: result.status), privacy: .public) new=\(result.messages.count, privacy: .public) unreadChats=\(result.unread.count, privacy: .public)")
        if again {
            again = false
            refresh(after: 0.25)
        }
        var next = snapshot
        next.status = result.status
        next.unread = result.unread
        next.muted = result.muted
        if withChats { next.conversations = result.chats ?? [] }
        if result.status != .ready {
            next.conversations = []
            next.unread = [:]
            next.muted = []
        }
        let changed = next != snapshot
        snapshot = next
        if changed || !result.messages.isEmpty {
            onUpdate?(MessageSourceUpdate(snapshot: next, messages: result.messages))
        }
        // The tab opened while a look without the chat list was on its way.
        if isVisible, !withChats, result.status == .ready { refresh(after: 0) }
    }

    // MARK: - FSEvents

    private func startWatching() {
        let root = Self.container.path
        guard FileManager.default.fileExists(atPath: root) else { return }
        // TEMP-DIAG: also watch WhatsApp's other containers to see where background messages land.
        let groups = (NSHomeDirectory() as NSString).appendingPathComponent("Library/Group Containers")
        let diagRoots = [root, groups + "/group.net.whatsapp.WhatsApp.private", groups + "/group.net.whatsapp.family",
                         (NSHomeDirectory() as NSString).appendingPathComponent("Library/Containers/net.whatsapp.WhatsApp")]
            .filter { FileManager.default.fileExists(atPath: $0) }
        var context = FSEventStreamContext(
            version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil, copyDescription: nil)
        let callback: FSEventStreamCallback = { _, info, count, paths, flags, _ in
            guard let info, count > 0 else { return }
            let monitor = Unmanaged<WhatsAppMonitor>.fromOpaque(info).takeUnretainedValue()
            let list = unsafeBitCast(paths, to: NSArray.self) as? [String] ?? []
            let rescan = (0..<count).contains { UInt32(flags[$0]) & UInt32(kFSEventStreamEventFlagMustScanSubDirs) != 0 }
            // TEMP-DIAG: which files change, names only, digits masked.
            for path in list.prefix(12) {
                let masked = String(path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
                    .map { $0.isNumber ? "#" : $0 })
                Logger(subsystem: "com.ybz.liveisland", category: "whatsapp-diag").notice("fs \(masked, privacy: .public)")
            }
            // Only the store and its write-ahead log: WhatsApp's media, caches and the shared
            // memory file change all the time and say nothing about new messages.
            let relevant = rescan || list.contains { path in
                let name = (path as NSString).lastPathComponent
                return name == "ChatStorage.sqlite" || name == "ChatStorage.sqlite-wal"
            }
            guard relevant else { return }
            MainActor.assumeIsolated { monitor.refresh(after: 0.25) }
        }
        // No NoDefer: the stream itself waits a quarter second and hands over the burst at once.
        let flags = UInt32(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes)
        guard let stream = FSEventStreamCreate(nil, callback, &context, diagRoots as CFArray,
                                               FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.25, flags) else { return }
        FSEventStreamSetDispatchQueue(stream, .main)
        FSEventStreamStart(stream)
        self.stream = stream
    }

    private func stopStream() {
        if let stream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
        }
        stream = nil
    }
}

/// Everything that touches the database, on its own serial queue.
private final class WhatsAppWorker: @unchecked Sendable {
    let queue = DispatchQueue(label: "com.ybz.liveisland.whatsapp", qos: .utility)

    struct Result {
        var status: MessageSourceStatus
        var messages: [IncomingMessage] = []
        var unread: [String: Int] = [:]
        var muted: Set<String> = []
        var chats: [Conversation]?
    }

    /// The newest message seen: anything after it is new. nil until the first look, which
    /// only remembers where things stand, so nothing already there pops.
    private var lastSeen: Int64?
    /// The debug line is written once per start.
    private var described = false
    /// Messages read per look at most: more at once is a history sync, not someone writing.
    private static let batch = 200
    /// Chats read for the list, before channels and broadcasts are dropped.
    private static let chatRows = 120

    func reset() {
        lastSeen = nil
        described = false
        schema = nil
    }

    /// The columns found, read once per start: a look after a failed statement reads them again
    /// (WhatsApp may have updated meanwhile).
    private var schema: WhatsAppSchema?

    // MARK: Looking

    func look(chats withChats: Bool) -> Result {
        let opened = open(Self.storePath)
        guard case .success(let db) = opened else {
            if case .failure(let status) = opened { return Result(status: status) }
            return Result(status: .unavailable)
        }
        defer { sqlite3_close_v2(db) }
        let schema = self.schema ?? Self.schema(db)
        guard schema.isSupported else {
            self.schema = nil
            log.error("WhatsApp's store is missing \(schema.missing.count, privacy: .public) required columns: \(schema.missing.joined(separator: ", "), privacy: .public)")
            return Result(status: .unsupported(missing: schema.missing))
        }
        self.schema = schema
        if !described {
            described = true
            describe(db, schema: schema)
        }
        let now = Date()
        var result = Result(status: .ready)
        if let lastSeen {
            let rows = Self.query(db, WhatsAppQuery.newMessages(schema), [.integer(lastSeen), .integer(Int64(Self.batch))])
            if let rows {
                let ids = rows.compactMap { $0["pk"]?.int }
                if rows.count >= Self.batch {
                    // A history sync: skip to the end rather than pop old messages.
                    self.lastSeen = Self.maxMessage(db) ?? ids.max() ?? lastSeen
                    log.notice("WhatsApp wrote \(rows.count, privacy: .public)+ messages at once: skipped as history")
                } else {
                    self.lastSeen = max(lastSeen, ids.max() ?? lastSeen)
                    result.messages = WhatsAppMapping.messages(rows, now: now)
                }
            } else {
                result.status = .unavailable
                self.schema = nil
            }
        } else if let newest = Self.maxMessage(db) {
            // The first look only remembers where things stand. If even that failed, the
            // next look tries again rather than treat every message as new.
            lastSeen = newest
        } else {
            lastSeen = Self.isEmpty(db) ? 0 : nil
        }
        if let rows = Self.query(db, WhatsAppQuery.unread(schema), []) {
            result.unread = WhatsAppMapping.unread(rows)
            result.muted = WhatsAppMapping.mutedUnread(rows, now: now)
        } else {
            self.schema = nil
        }
        if withChats {
            if let rows = Self.query(db, WhatsAppQuery.chats(schema), [.integer(Int64(Self.chatRows))]) {
                result.chats = WhatsAppMapping.conversations(rows, limit: 30, now: now)
            } else {
                self.schema = nil
            }
        }
        if result.messages.count > 0 {
            log.debug("\(result.messages.count, privacy: .public) new WhatsApp messages")
        }
        return result
    }

    /// The diagnostics' readable and schema answers.
    func check() -> (Bool?, [String]?) {
        switch open(Self.storePath) {
        case .success(let db):
            defer { sqlite3_close_v2(db) }
            return (true, Self.schema(db).missing)
        case .failure(.notInstalled):
            return (nil, nil)
        case .failure(.needsAccess):
            return (false, nil)
        case .failure:
            return (true, nil)
        }
    }

    /// A linked id's phone number, from `LID.sqlite`, or nil.
    func phone(forLID jid: String) -> String? {
        guard case .success(let db) = open(WhatsAppMonitor.lidStore.path) else { return nil }
        defer { sqlite3_close_v2(db) }
        let columns = Self.columns(db, "ZWAPHONENUMBERLIDPAIR")
        guard columns.contains("ZLID"), columns.contains("ZPHONENUMBER") else { return nil }
        let bare = String(jid.prefix { $0 != "@" })
        let rows = Self.query(db, WhatsAppQuery.lidPhone, [.text(jid), .text(bare)])
        return rows?.first?["phone"]?.string.flatMap(WhatsAppLink.digits)
    }

    // MARK: SQLite

    private static var storePath: String { WhatsAppMonitor.store.path }

    /// Opens a store read-only. Tells apart a store that isn't there (WhatsApp not set up)
    /// from one macOS won't let LiveIsland read (no Full Disk Access), by trying a plain
    /// read-only `open` first: SQLite's own error doesn't say which.
    private func open(_ path: String) -> Result2 {
        let fd = Darwin.open(path, O_RDONLY)
        if fd < 0 {
            let error = errno
            switch error {
            case ENOENT, ENOTDIR: return .failure(.notInstalled)
            case EPERM, EACCES: return .failure(.needsAccess)
            default:
                log.error("WhatsApp's store didn't open: errno \(error, privacy: .public)")
                return .failure(.unavailable)
            }
        }
        Darwin.close(fd)
        let encoded = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        var db: OpaquePointer?
        let code = sqlite3_open_v2("file:\(encoded)?mode=ro", &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil)
        guard code == SQLITE_OK, let db else {
            log.error("WhatsApp's store didn't open: SQLite \(code, privacy: .public)")
            sqlite3_close_v2(db)
            return .failure(code == SQLITE_AUTH || code == SQLITE_PERM ? .needsAccess : .unavailable)
        }
        // A writer holding the lock for a moment is waited on briefly, never for long.
        sqlite3_busy_timeout(db, 150)
        sqlite3_exec(db, "PRAGMA query_only=1", nil, nil, nil)
        return .success(db)
    }

    private enum Result2 {
        case success(OpaquePointer)
        case failure(MessageSourceStatus)
    }

    private static func schema(_ db: OpaquePointer) -> WhatsAppSchema {
        var columns: [String: Set<String>] = [:]
        for table in WhatsAppSchema.tables {
            let found = Self.columns(db, table)
            if !found.isEmpty { columns[table] = found }
        }
        return WhatsAppSchema(columns: columns)
    }

    private static func columns(_ db: OpaquePointer, _ table: String) -> Set<String> {
        Set((query(db, WhatsAppQuery.tableInfo, [.text(table)]) ?? []).compactMap { $0["name"]?.string })
    }

    private static func maxMessage(_ db: OpaquePointer) -> Int64? {
        query(db, WhatsAppQuery.maxMessage, [])?.first?["maxPK"]?.int
    }

    /// No messages at all yet (MAX is NULL), as opposed to the query failing.
    private static func isEmpty(_ db: OpaquePointer) -> Bool {
        query(db, WhatsAppQuery.maxMessage, [])?.first?["maxPK"] == .null
    }

    /// Runs one statement and returns its rows by column name; nil when it failed (the code
    /// is logged, never the message, which can quote a value).
    static func query(_ db: OpaquePointer, _ sql: String, _ arguments: [WhatsAppValue]) -> [WhatsAppRow]? {
        var statement: OpaquePointer?
        let prepared = sqlite3_prepare_v2(db, sql, -1, &statement, nil)
        // Finalised on every path: a statement left stepping holds a read transaction open.
        defer { sqlite3_finalize(statement) }
        guard prepared == SQLITE_OK, let statement else {
            log.error("A WhatsApp query didn't prepare: SQLite \(prepared, privacy: .public)")
            return nil
        }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (index, argument) in arguments.enumerated() {
            let position = Int32(index + 1)
            switch argument {
            case .integer(let value): sqlite3_bind_int64(statement, position, value)
            case .real(let value): sqlite3_bind_double(statement, position, value)
            case .text(let value): sqlite3_bind_text(statement, position, value, -1, transient)
            case .blob, .null: sqlite3_bind_null(statement, position)
            }
        }
        var rows: [WhatsAppRow] = []
        let count = sqlite3_column_count(statement)
        while true {
            let step = sqlite3_step(statement)
            if step == SQLITE_DONE { break }
            guard step == SQLITE_ROW else {
                log.error("A WhatsApp query stopped: SQLite \(step, privacy: .public)")
                return nil
            }
            var row: WhatsAppRow = [:]
            for column in 0..<count {
                guard let name = sqlite3_column_name(statement, column).map({ String(cString: $0) }) else { continue }
                switch sqlite3_column_type(statement, column) {
                case SQLITE_INTEGER: row[name] = .integer(sqlite3_column_int64(statement, column))
                case SQLITE_FLOAT: row[name] = .real(sqlite3_column_double(statement, column))
                case SQLITE_TEXT:
                    row[name] = sqlite3_column_text(statement, column).map { .text(String(cString: $0)) } ?? .null
                case SQLITE_BLOB:
                    let length = Int(sqlite3_column_bytes(statement, column))
                    if let bytes = sqlite3_column_blob(statement, column), length > 0 {
                        row[name] = .blob(Data(bytes: bytes, count: length))
                    } else {
                        row[name] = .null
                    }
                default: row[name] = .null
                }
            }
            rows.append(row)
        }
        return rows
    }

    /// The debug line, written once each time WhatsApp is turned on (and the store opens):
    /// counts, codes and column names only, never a name, number or word of a message. It's
    /// there to check the recalled schema against a real store.
    private func describe(_ db: OpaquePointer, schema: WhatsAppSchema) {
        var numbers: [String] = []
        var types: [String] = []
        for (label, sql) in WhatsAppQuery.statistics(schema) {
            guard let rows = Self.query(db, sql, []) else { numbers.append("\(label)=?"); continue }
            if label == "types" {
                types = rows.map { "\($0["type"]?.int.map(String.init) ?? "null"):\($0["n"]?.int ?? 0)" }
            } else if let value = rows.first?["n"] {
                numbers.append("\(label)=\(value.int.map(String.init) ?? value.double.map { String($0) } ?? "null")")
            }
        }
        let journal = Self.query(db, "PRAGMA journal_mode", [])?.first?.values.first?.string ?? "?"
        // Column names are WhatsApp's schema, not the person's data: safe to log.
        let required = WhatsAppSchema.required.keys.sorted().flatMap { table in
            WhatsAppSchema.required[table, default: []].map { "\(table).\($0)=\(schema.has(table, $0) ? "yes" : "no")" }
        }
        let optional = ["ZWAMESSAGE.ZGROUPEVENTTYPE", "ZWAMESSAGE.ZPUSHNAME", "ZWAMESSAGE.ZGROUPMEMBER", "ZWAMESSAGE.ZMEDIAITEM",
                        "ZWACHATSESSION.ZLASTMESSAGE", "ZWACHATSESSION.ZLASTMESSAGETEXT", "ZWACHATSESSION.ZARCHIVED",
                        "ZWACHATSESSION.ZHIDDEN", "ZWACHATSESSION.ZREMOVED", "ZWACHATSESSION.ZGROUPINFO",
                        "ZWAGROUPMEMBER.ZCONTACTNAME", "ZWAGROUPMEMBER.ZFIRSTNAME", "ZWAGROUPMEMBER.ZMEMBERJID",
                        "ZWAMEDIAITEM.ZMOVIEDURATION", "ZWAMEDIAITEM.ZMEDIALOCALPATH", "ZWACHATPUSHCONFIG.ZMUTEDUNTIL",
                        "ZWAPROFILEPICTUREITEM.ZPATH", "ZWAGROUPINFO.ZPICTUREPATH"].map { name -> String in
            let parts = name.split(separator: ".").map(String.init)
            return "\(name)=\(schema.has(parts[0], parts[1]) ? "yes" : "no")"
        }
        let maxPK = Self.maxMessage(db) ?? -1
        log.notice("WhatsApp store opened · journal \(journal, privacy: .public) · maxPK \(maxPK, privacy: .public) · \(numbers.joined(separator: " "), privacy: .public) · types \(types.joined(separator: " "), privacy: .public) · required \(required.joined(separator: " "), privacy: .public) · optional \(optional.joined(separator: " "), privacy: .public)")
    }
}
