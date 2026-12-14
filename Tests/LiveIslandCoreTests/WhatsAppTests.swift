import Foundation
import SQLite3
import Testing
@testable import LiveIslandCore

/// A synthetic WhatsApp store shaped like the iPhone schema the Mac app shares, with made-up
/// chats and messages only. It runs every query the island builds, so a typo in the SQL fails
/// here rather than on someone's Mac.
private final class SyntheticStore {
    let folder: URL
    let path: String
    /// The writer stays open, so what it wrote sits in the WAL, as WhatsApp's newest messages do.
    private var writer: OpaquePointer?

    static let fullSchema = [
        "CREATE TABLE ZWACHATSESSION (Z_PK INTEGER PRIMARY KEY, ZCONTACTJID VARCHAR, ZPARTNERNAME VARCHAR, ZUNREADCOUNT INTEGER, ZLASTMESSAGE INTEGER, ZLASTMESSAGEDATE TIMESTAMP, ZLASTMESSAGETEXT VARCHAR, ZARCHIVED INTEGER, ZHIDDEN INTEGER, ZREMOVED INTEGER, ZGROUPINFO INTEGER, ZSESSIONTYPE INTEGER)",
        "CREATE TABLE ZWAMESSAGE (Z_PK INTEGER PRIMARY KEY, ZCHATSESSION INTEGER, ZGROUPMEMBER INTEGER, ZMEDIAITEM INTEGER, ZISFROMME INTEGER, ZMESSAGEDATE TIMESTAMP, ZMESSAGETYPE INTEGER, ZGROUPEVENTTYPE INTEGER, ZTEXT VARCHAR, ZFROMJID VARCHAR, ZTOJID VARCHAR, ZPUSHNAME VARCHAR, ZSTANZAID VARCHAR)",
        "CREATE TABLE ZWAGROUPMEMBER (Z_PK INTEGER PRIMARY KEY, ZMEMBERJID VARCHAR, ZCONTACTNAME VARCHAR, ZFIRSTNAME VARCHAR)",
        "CREATE TABLE ZWAMEDIAITEM (Z_PK INTEGER PRIMARY KEY, ZMEDIALOCALPATH VARCHAR, ZMOVIEDURATION FLOAT)",
        "CREATE TABLE ZWACHATPUSHCONFIG (Z_PK INTEGER PRIMARY KEY, ZJID VARCHAR, ZMUTEDUNTIL TIMESTAMP)",
        "CREATE TABLE ZWAPROFILEPICTUREITEM (Z_PK INTEGER PRIMARY KEY, ZJID VARCHAR, ZPATH VARCHAR)",
        "CREATE TABLE ZWAGROUPINFO (Z_PK INTEGER PRIMARY KEY, ZPICTUREPATH VARCHAR)",
    ]

    init(schema: [String] = SyntheticStore.fullSchema) throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("wa-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        path = folder.appendingPathComponent("Chat Storage.sqlite").path
        guard sqlite3_open(path, &writer) == SQLITE_OK else { throw CocoaError(.fileWriteUnknown) }
        exec("PRAGMA journal_mode=WAL")
        exec("PRAGMA wal_autocheckpoint=0")
        for statement in schema { exec(statement) }
    }

    deinit {
        sqlite3_close(writer)
        try? FileManager.default.removeItem(at: folder)
    }

    func exec(_ sql: String) {
        let code = sqlite3_exec(writer, sql, nil, nil, nil)
        precondition(code == SQLITE_OK, "fixture SQL failed: \(sql)")
    }

    /// Core Data seconds for a moment `ago` seconds before `now`.
    static func coreData(_ date: Date) -> Double { date.timeIntervalSince1970 - WhatsAppDate.offset }

    /// Opened the way the island opens WhatsApp's store: read-only, by URI, query only.
    func readOnly() throws -> OpaquePointer {
        var db: OpaquePointer?
        let encoded = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        guard sqlite3_open_v2("file:\(encoded)?mode=ro", &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK,
              let db else { throw CocoaError(.fileReadUnknown) }
        sqlite3_exec(db, "PRAGMA query_only=1", nil, nil, nil)
        return db
    }
}

/// The provider's way of running a statement, in small: rows by column name.
private func rows(_ db: OpaquePointer, _ sql: String, _ arguments: [WhatsAppValue] = []) -> [WhatsAppRow]? {
    var statement: OpaquePointer?
    defer { sqlite3_finalize(statement) }
    guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else { return nil }
    let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    for (index, argument) in arguments.enumerated() {
        switch argument {
        case .integer(let value): sqlite3_bind_int64(statement, Int32(index + 1), value)
        case .text(let value): sqlite3_bind_text(statement, Int32(index + 1), value, -1, transient)
        default: sqlite3_bind_null(statement, Int32(index + 1))
        }
    }
    var result: [WhatsAppRow] = []
    while sqlite3_step(statement) == SQLITE_ROW {
        var row: WhatsAppRow = [:]
        for column in 0..<sqlite3_column_count(statement) {
            let name = String(cString: sqlite3_column_name(statement, column))
            switch sqlite3_column_type(statement, column) {
            case SQLITE_INTEGER: row[name] = .integer(sqlite3_column_int64(statement, column))
            case SQLITE_FLOAT: row[name] = .real(sqlite3_column_double(statement, column))
            case SQLITE_TEXT: row[name] = .text(String(cString: sqlite3_column_text(statement, column)))
            default: row[name] = .null
            }
        }
        result.append(row)
    }
    return result
}

private func schema(_ db: OpaquePointer) -> WhatsAppSchema {
    var columns: [String: Set<String>] = [:]
    for table in WhatsAppSchema.tables {
        let found = Set((rows(db, WhatsAppQuery.tableInfo, [.text(table)]) ?? []).compactMap { $0["name"]?.string })
        if !found.isEmpty { columns[table] = found }
    }
    return WhatsAppSchema(columns: columns)
}

@Suite("WhatsApp: reading its store")
struct WhatsAppStoreTests {
    private let now = Date()

    private func filled(_ store: SyntheticStore) {
        let recent = SyntheticStore.coreData(now.addingTimeInterval(-30))
        let old = SyntheticStore.coreData(now.addingTimeInterval(-86_400))
        let mutedUntil = SyntheticStore.coreData(now.addingTimeInterval(3600))
        store.exec("""
        INSERT INTO ZWAGROUPINFO VALUES (1, 'Media/Profile/group-1');
        INSERT INTO ZWACHATSESSION VALUES (1, '447700900123@s.whatsapp.net', 'Sam', 1, 3, \(recent), 'See you at 8', 0, 0, 0, NULL, 0);
        INSERT INTO ZWACHATSESSION VALUES (2, '120363000000000000@g.us', 'Studio group', 2, 4, \(recent - 5), NULL, NULL, NULL, NULL, 1, 1);
        INSERT INTO ZWACHATSESSION VALUES (3, '447700900999@s.whatsapp.net', 'Quiet friend', 1, 5, \(recent - 10), 'Hi', 0, 0, 0, NULL, 0);
        INSERT INTO ZWACHATSESSION VALUES (4, '12345@newsletter', 'A channel', 4, NULL, \(recent), 'News', 0, 0, 0, NULL, 0);
        INSERT INTO ZWACHATSESSION VALUES (5, '447700900555@s.whatsapp.net', 'Archived', -1, NULL, \(old), 'Old', 1, 0, 0, NULL, 0);
        INSERT INTO ZWACHATSESSION VALUES (6, '99887766@lid', 'Locked', 3, NULL, \(recent), 'Hidden', 0, 1, 0, NULL, 0);
        INSERT INTO ZWACHATPUSHCONFIG VALUES (1, '447700900999@s.whatsapp.net', \(mutedUntil));
        INSERT INTO ZWAPROFILEPICTUREITEM VALUES (1, '447700900123@s.whatsapp.net', 'Media/Profile/sam');
        INSERT INTO ZWAPROFILEPICTUREITEM VALUES (2, '447700900123@s.whatsapp.net', 'Media/Profile/sam-2');
        INSERT INTO ZWAGROUPMEMBER VALUES (1, '447700900777@s.whatsapp.net', 'Alex', 'Alex');
        INSERT INTO ZWAMEDIAITEM VALUES (1, 'Message/Media/voice.opus', 12.4);
        INSERT INTO ZWAMESSAGE VALUES (1, 1, NULL, NULL, 1, \(old), 0, 0, 'Mine', NULL, NULL, NULL, NULL);
        INSERT INTO ZWAMESSAGE VALUES (2, 1, NULL, NULL, 0, \(old), 0, 0, 'Earlier', NULL, NULL, NULL, NULL);
        """)
    }

    @Test func everyQueryRunsReadOnlyAndSeesTheWAL() throws {
        let store = try SyntheticStore()
        filled(store)
        let db = try store.readOnly()
        defer { sqlite3_close(db) }
        let schema = schema(db)
        #expect(schema.isSupported)
        #expect(rows(db, WhatsAppQuery.maxMessage)?.first?["maxPK"]?.int == 2, "the WAL's rows are read: never immutable=1")
        // New messages arrive after the island looked.
        let recent = SyntheticStore.coreData(now.addingTimeInterval(-10))
        store.exec("""
        INSERT INTO ZWAMESSAGE VALUES (3, 1, NULL, NULL, 0, \(recent), 0, 0, 'See you at 8', NULL, NULL, NULL, NULL);
        INSERT INTO ZWAMESSAGE VALUES (4, 2, 1, 1, NULL, \(recent), 3, NULL, NULL, NULL, NULL, 'alex', NULL);
        INSERT INTO ZWAMESSAGE VALUES (5, 3, NULL, NULL, 0, \(recent), 0, 0, 'Hi', NULL, NULL, NULL, NULL);
        INSERT INTO ZWAMESSAGE VALUES (6, 2, NULL, NULL, 0, \(recent), 6, 2, NULL, NULL, NULL, NULL, NULL);
        INSERT INTO ZWAMESSAGE VALUES (7, 4, NULL, NULL, 0, \(recent), 0, 0, 'News', NULL, NULL, NULL, NULL);
        INSERT INTO ZWAMESSAGE VALUES (8, 1, NULL, NULL, 1, \(recent), 0, 0, 'Sent by me', NULL, NULL, NULL, NULL);
        INSERT INTO ZWAMESSAGE VALUES (9, 6, NULL, NULL, 0, \(recent), 0, 0, 'Locked chat', NULL, NULL, NULL, NULL);
        """)
        let raw = try #require(rows(db, WhatsAppQuery.newMessages(schema), [.integer(2), .integer(200)]))
        let messages = WhatsAppMapping.messages(raw, now: now)
        #expect(messages.map(\.serial) == [3, 4, 5], "not mine, not a group event, not a channel, not a locked chat; each once")
        let sam = try #require(messages.first)
        #expect(sam.conversation.name == "Sam")
        #expect(sam.conversation.handle == "447700900123")
        #expect(sam.text == "See you at 8")
        #expect(sam.picture == "Media/Profile/sam", "the first picture of two")
        let voice = messages[1]
        #expect(voice.kind == .voice)
        #expect(voice.duration == 12.4)
        #expect(voice.sender == "Alex")
        #expect(voice.isGroup)
        #expect(voice.picture == "Media/Profile/group-1")
        #expect(messages[2].isMuted)

        let chats = WhatsAppMapping.conversations(try #require(rows(db, WhatsAppQuery.chats(schema), [.integer(120)])), now: now)
        #expect(chats.map(\.name) == ["Sam", "Studio group", "Quiet friend"], "no channel, archived or locked chat")
        #expect(chats[0].unread == 1)
        #expect(chats[1].lastKind == .voice)
        #expect(chats[2].isMuted)

        let unread = WhatsAppMapping.unread(try #require(rows(db, WhatsAppQuery.unread(schema))))
        #expect(unread == ["whatsapp:447700900123@s.whatsapp.net": 1, "whatsapp:120363000000000000@g.us": 2,
                           "whatsapp:447700900999@s.whatsapp.net": 1])
        let muted = WhatsAppMapping.mutedUnread(try #require(rows(db, WhatsAppQuery.unread(schema))), now: now)
        #expect(muted == ["whatsapp:447700900999@s.whatsapp.net"], "a muted chat doesn't light the tab's dot")

        // Read-only: a write is refused.
        #expect(sqlite3_exec(db, "DELETE FROM ZWAMESSAGE", nil, nil, nil) != SQLITE_OK)
        for (_, sql) in WhatsAppQuery.statistics(schema) { #expect(rows(db, sql) != nil, "statistics: \(sql)") }
    }

    @Test func optionalTablesMissingStillRun() throws {
        let store = try SyntheticStore(schema: [
            "CREATE TABLE ZWACHATSESSION (Z_PK INTEGER PRIMARY KEY, ZCONTACTJID VARCHAR, ZPARTNERNAME VARCHAR, ZUNREADCOUNT INTEGER, ZLASTMESSAGEDATE TIMESTAMP)",
            "CREATE TABLE ZWAMESSAGE (Z_PK INTEGER PRIMARY KEY, ZCHATSESSION INTEGER, ZISFROMME INTEGER, ZMESSAGEDATE TIMESTAMP, ZMESSAGETYPE INTEGER, ZTEXT VARCHAR)",
        ])
        let recent = SyntheticStore.coreData(now.addingTimeInterval(-10))
        store.exec("""
        INSERT INTO ZWACHATSESSION VALUES (1, '120363000000000000@g.us', 'Studio group', 1, \(recent));
        INSERT INTO ZWAMESSAGE VALUES (1, 1, 0, \(recent), 0, 'Hello');
        """)
        let db = try store.readOnly()
        defer { sqlite3_close(db) }
        let schema = schema(db)
        #expect(schema.isSupported)
        let messages = WhatsAppMapping.messages(try #require(rows(db, WhatsAppQuery.newMessages(schema), [.integer(0), .integer(10)])), now: now)
        #expect(messages.map(\.text) == ["Hello"])
        #expect(messages.first?.sender == nil, "no member table: no sender name")
        #expect(rows(db, WhatsAppQuery.chats(schema), [.integer(10)])?.count == 1)
        #expect(rows(db, WhatsAppQuery.unread(schema))?.count == 1)
        for (_, sql) in WhatsAppQuery.statistics(schema) { #expect(rows(db, sql) != nil, "statistics: \(sql)") }
    }

    @Test func aMissingRequiredColumnTurnsItOff() {
        var columns = ["ZWAMESSAGE": Set(WhatsAppSchema.required["ZWAMESSAGE"]!), "ZWACHATSESSION": Set(WhatsAppSchema.required["ZWACHATSESSION"]!)]
        #expect(WhatsAppSchema(columns: columns).isSupported)
        columns["ZWAMESSAGE"]?.remove("ZTEXT")
        columns["ZWACHATSESSION"]?.remove("ZUNREADCOUNT")
        let schema = WhatsAppSchema(columns: columns)
        #expect(schema.missing == ["ZWACHATSESSION.ZUNREADCOUNT", "ZWAMESSAGE.ZTEXT"])
        #expect(MessageSourceStatus.unsupported(missing: schema.missing).summary(.whatsApp).contains("ZWAMESSAGE.ZTEXT"))
        #expect(!WhatsAppSchema(columns: [:]).isSupported)
    }

    @Test func theLinkedIdLookupRuns() throws {
        let store = try SyntheticStore(schema: ["CREATE TABLE ZWAPHONENUMBERLIDPAIR (Z_PK INTEGER PRIMARY KEY, ZLID VARCHAR, ZPHONENUMBER VARCHAR)"])
        store.exec("INSERT INTO ZWAPHONENUMBERLIDPAIR VALUES (1, '99887766@lid', '+44 7700 900123')")
        let db = try store.readOnly()
        defer { sqlite3_close(db) }
        let phone = rows(db, WhatsAppQuery.lidPhone, [.text("99887766@lid"), .text("99887766")])?.first?["phone"]?.string
        #expect(phone.flatMap(WhatsAppLink.digits) == "447700900123")
    }
}

@Suite("WhatsApp: rows, addresses and links")
struct WhatsAppMappingTests {
    private let now = Date(timeIntervalSince1970: 1_792_000_000)

    private func row(_ values: WhatsAppRow) -> WhatsAppRow {
        var base: WhatsAppRow = ["pk": .integer(1), "chat": .integer(1), "jid": .text("447700900123@s.whatsapp.net"),
                                 "name": .text("Sam"), "date": .real(SyntheticStore.coreData(now)), "type": .integer(0),
                                 "text": .text("Hi")]
        base.merge(values) { $1 }
        return base
    }

    @Test func coreDataDatesStartIn2001() {
        #expect(WhatsAppDate.date(0) == nil)
        #expect(WhatsAppDate.date(1) == Date(timeIntervalSince1970: 978_307_201))
        #expect(WhatsAppDate.date(SyntheticStore.coreData(now)) == now)
    }

    @Test func addressesByTheirSuffix() {
        #expect(WhatsAppJIDKind(jid: "447700900123@s.whatsapp.net") == .person)
        #expect(WhatsAppJIDKind(jid: "99887766@lid") == .personByLID)
        #expect(WhatsAppJIDKind(jid: "120363000000000000@g.us") == .group)
        #expect(WhatsAppJIDKind(jid: "12345@newsletter") == .channel)
        #expect(WhatsAppJIDKind(jid: "status@broadcast") == .broadcast)
        #expect(WhatsAppJIDKind(jid: nil) == .unknown)
        #expect(!WhatsAppJIDKind.channel.isShown && !WhatsAppJIDKind.broadcast.isShown)
    }

    @Test func typeCodesWithAnUnknownFallback() {
        #expect(MessageKind(whatsAppCode: 0) == .text)
        #expect(MessageKind(whatsAppCode: 1) == .image)
        #expect(MessageKind(whatsAppCode: 3, mediaPath: "a/b.opus") == .voice)
        #expect(MessageKind(whatsAppCode: 3, mediaPath: "a/b.m4a") == .audio)
        #expect(MessageKind(whatsAppCode: 15) == .sticker)
        #expect(MessageKind(whatsAppCode: 999) == .unknown(999))
        #expect(MessageKind.unknown(999).label == "Message")
        #expect(MessageKind(whatsAppCode: nil) == .text)
    }

    @Test func nullFlagsCountAsZero() {
        let message = WhatsAppMapping.message(row(["fromMe": .null, "groupEvent": .null, "archived": .null,
                                                   "hidden": .null, "removed": .null]), now: now)
        #expect(message?.text == "Hi")
        #expect(message?.isArchived == false)
    }

    @Test func whatNeverShows() {
        #expect(WhatsAppMapping.message(row(["fromMe": .integer(1)]), now: now) == nil)
        #expect(WhatsAppMapping.message(row(["groupEvent": .integer(3)]), now: now) == nil)
        #expect(WhatsAppMapping.message(row(["type": .integer(6)]), now: now) == nil, "system")
        #expect(WhatsAppMapping.message(row(["type": .integer(14)]), now: now) == nil, "deleted")
        #expect(WhatsAppMapping.message(row(["removed": .integer(1)]), now: now) == nil)
        #expect(WhatsAppMapping.message(row(["hidden": .integer(1)]), now: now) == nil, "a locked chat")
        #expect(WhatsAppMapping.message(row(["jid": .text("status@broadcast")]), now: now) == nil)
        #expect(WhatsAppMapping.message(row(["jid": .text("1@newsletter")]), now: now) == nil)
        #expect(WhatsAppMapping.message(row(["date": .null]), now: now) == nil)
        #expect(WhatsAppMapping.message(row(["archived": .integer(1)]), now: now)?.isArchived == true, "archived: a setting decides")
    }

    @Test func theLastTextIsTheMessageNotWhatsAppsEncodedRecord() {
        let chat: WhatsAppRow = ["pk": .integer(1), "jid": .text("447700900123@s.whatsapp.net"),
                                 "lastDate": .real(SyntheticStore.coreData(now)), "lastType": .integer(0)]
        let encoded = "KgQIABgAOABAkOj//////////AWIkRUY5MEE2OTMtNzY3OS00MTkwLUEwQjYtN0E0NUI="
        let both = chat.merging(["lastText": .text(encoded), "lastMessageText": .text("On my way")]) { $1 }
        #expect(WhatsAppMapping.conversation(both, now: now)?.lastText == "On my way")
        #expect(WhatsAppMapping.conversation(chat.merging(["lastText": .text(encoded)]) { $1 }, now: now)?.lastText == nil)
        #expect(WhatsAppMapping.conversation(chat.merging(["lastText": .text("See you")]) { $1 }, now: now)?.lastText == "See you")
        #expect(WhatsAppMapping.conversation(chat.merging(["lastText": .text("Supercalifragilistic")]) { $1 }, now: now)?.lastText
                == "Supercalifragilistic", "a long word is still text")
    }

    @Test func mutedUntilAheadOrForever() {
        #expect(WhatsAppMapping.isMuted(SyntheticStore.coreData(now.addingTimeInterval(60)), now: now))
        #expect(!WhatsAppMapping.isMuted(SyntheticStore.coreData(now.addingTimeInterval(-60)), now: now))
        #expect(WhatsAppMapping.isMuted(-1, now: now))
        #expect(!WhatsAppMapping.isMuted(nil, now: now))
        #expect(WhatsAppMapping.isMuted(4_102_444_800, now: now), "a date far ahead")
    }

    @Test func aGroupSenderFallsBackThroughWhatIsKnown() {
        let group: WhatsAppRow = ["jid": .text("120363000000000000@g.us")]
        #expect(WhatsAppMapping.message(row(group.merging(["memberFirstName": .text("Alex")]) { $1 }), now: now)?.sender == "Alex")
        #expect(WhatsAppMapping.message(row(group.merging(["pushName": .text("alex")]) { $1 }), now: now)?.sender == "alex")
        #expect(WhatsAppMapping.message(row(group.merging(["memberJID": .text("447700900777@s.whatsapp.net")]) { $1 }), now: now)?.sender
                == "+447700900777")
        #expect(WhatsAppMapping.message(row([:]), now: now)?.sender == nil, "one person: no sender")
    }

    @Test func namesFallBackToTheNumber() {
        let message = WhatsAppMapping.message(row(["name": .null]), now: now)
        #expect(message?.conversation.name == "+447700900123")
        #expect(WhatsAppMapping.message(row(["name": .text("  "), "jid": .text("1203@g.us")]), now: now)?.conversation.name == "WhatsApp group")
    }

    @Test func aMarkedUnreadChatCountsOne() {
        let rows: [WhatsAppRow] = [["pk": .integer(1), "jid": .text("447700900123@s.whatsapp.net"), "unread": .integer(-1)],
                                   ["pk": .integer(2), "jid": .text("447700900124@s.whatsapp.net"), "unread": .integer(0)],
                                   ["pk": .integer(3), "jid": .text("1@newsletter"), "unread": .integer(5)]]
        #expect(WhatsAppMapping.unread(rows) == ["whatsapp:447700900123@s.whatsapp.net": 1])
    }

    @Test func linksOpenTheRightChat() {
        #expect(WhatsAppLink.url(for: MessageFixture.sam)?.absoluteString == "whatsapp://send?phone=447700900123")
        #expect(WhatsAppLink.url(for: MessageFixture.studio)?.absoluteString == "whatsapp://send?jid=120363000000000000%40g.us")
        let lid = ConversationRef(service: .whatsApp, id: "99887766@lid", name: "Kim")
        #expect(WhatsAppLink.url(for: lid)?.absoluteString == "whatsapp://app", "no number known: WhatsApp itself")
        var mapped = lid
        mapped.handle = "+44 7700 900123"
        #expect(WhatsAppLink.url(for: mapped)?.absoluteString == "whatsapp://send?phone=447700900123")
        let sneaky = ConversationRef(service: .whatsApp, id: "1&text=hi@g.us", name: "x", isGroup: true)
        #expect(WhatsAppLink.url(for: sneaky)?.absoluteString == "whatsapp://send?jid=1%26text%3Dhi%40g.us", "a JID can't add a parameter")
    }

    @Test func phoneDigits() {
        #expect(WhatsAppLink.digits("+44 7700 900123") == "447700900123")
        #expect(WhatsAppLink.digits("447700900123@s.whatsapp.net") == "447700900123")
        #expect(WhatsAppLink.digits("12") == nil)
        #expect(WhatsAppMapping.phone(fromJID: "99887766@lid") == nil)
    }

    @Test func picturesStayInsideTheContainer() {
        let container = URL(fileURLWithPath: "/Users/me/Library/Group Containers/group.net.whatsapp.WhatsApp.shared")
        let found = WhatsAppPicture.candidates("Media/Profile/sam", container: container).map(\.path)
        #expect(found.first == container.path + "/Media/Profile/sam")
        #expect(found.contains(container.path + "/Media/Profile/sam.jpg"))
        #expect(WhatsAppPicture.candidates("abc.thumb", container: container).map(\.path).contains(container.path + "/Media/Profile/abc.thumb"))
        #expect(WhatsAppPicture.candidates("../../../../.ssh/id", container: container).isEmpty)
        #expect(WhatsAppPicture.candidates("/etc/passwd", container: container).isEmpty)
        #expect(WhatsAppPicture.candidates(container.path + "/Media/Profile/x.jpg", container: container).count == 1)
        #expect(WhatsAppPicture.candidates(nil, container: container).isEmpty)
    }

    @Test func theCheckSaysWhatToDo() {
        let fine = WhatsAppCheck(installed: true, running: true, readable: true, missing: [])
        #expect(fine.rows.allSatisfy { $0.state == .good })
        let noAccess = WhatsAppCheck(installed: true, running: false, readable: false, missing: nil)
        #expect(noAccess.rows.map(\.state) == [.good, .warning])
        let absent = WhatsAppCheck(installed: false, running: false, readable: nil, missing: nil)
        #expect(absent.rows.first?.detail == "Not installed")
    }
}
