import Foundation

/// The parts of WhatsApp's database (`ChatStorage.sqlite`, the iPhone app's Core Data store,
/// shared by the Mac app) the island reads, and what it does when they've changed.
///
/// The schema isn't documented and can change with any WhatsApp update. A few columns are
/// required: without one of them the feature turns itself off and Settings says which. Every
/// other column is optional: when it's missing, the query reads NULL in its place and the
/// island does without (no sender name in groups, no mute, no picture).
public struct WhatsAppSchema: Equatable, Sendable {
    /// The columns each table has, as `pragma_table_info` lists them.
    public var columns: [String: Set<String>]

    public init(columns: [String: Set<String>]) {
        self.columns = columns
    }

    /// Every table the queries touch, for `pragma_table_info`.
    public static let tables = ["ZWAMESSAGE", "ZWACHATSESSION", "ZWAGROUPMEMBER", "ZWAMEDIAITEM",
                                "ZWACHATPUSHCONFIG", "ZWAPROFILEPICTUREITEM", "ZWAGROUPINFO"]

    /// Without these there's nothing to show.
    public static let required: [String: [String]] = [
        "ZWAMESSAGE": ["Z_PK", "ZCHATSESSION", "ZISFROMME", "ZMESSAGETYPE", "ZMESSAGEDATE", "ZTEXT"],
        "ZWACHATSESSION": ["Z_PK", "ZCONTACTJID", "ZPARTNERNAME", "ZUNREADCOUNT", "ZLASTMESSAGEDATE"],
    ]

    /// "TABLE.COLUMN" for each required column that's missing, in a stable order; empty when
    /// the island can read the store.
    public var missing: [String] {
        Self.required.keys.sorted().flatMap { table in
            Self.required[table, default: []].filter { !has(table, $0) }.map { "\(table).\($0)" }
        }
    }

    public var isSupported: Bool { missing.isEmpty }

    public func has(_ table: String, _ column: String) -> Bool {
        columns[table]?.contains(column) == true
    }

    public func has(_ table: String) -> Bool {
        columns[table]?.isEmpty == false
    }

    /// `alias.column`, or NULL when the column (or its join) isn't there.
    func column(_ alias: String, _ table: String, _ column: String, joined: Bool = true) -> String {
        joined && has(table, column) ? "\(alias).\(column)" : "NULL"
    }

    /// What can be joined.
    var joinsMember: Bool { has("ZWAGROUPMEMBER", "Z_PK") && has("ZWAMESSAGE", "ZGROUPMEMBER") }
    var joinsMedia: Bool { has("ZWAMEDIAITEM", "Z_PK") && has("ZWAMESSAGE", "ZMEDIAITEM") }
    var joinsMute: Bool { has("ZWACHATPUSHCONFIG", "ZJID") }
    var joinsPicture: Bool { has("ZWAPROFILEPICTUREITEM", "ZJID") }
    var joinsGroupInfo: Bool { has("ZWAGROUPINFO", "Z_PK") && has("ZWACHATSESSION", "ZGROUPINFO") }
    var joinsLastMessage: Bool { has("ZWACHATSESSION", "ZLASTMESSAGE") }

    /// A Core Data flag that's 0 or NULL ("never set"), or true when the column isn't there.
    func isClear(_ alias: String, _ table: String, _ column: String) -> String {
        has(table, column) ? "COALESCE(\(alias).\(column), 0) = 0" : "1"
    }
}

/// The SQL the island runs, built for the schema found. All of it reads; none of it writes.
/// Parameters are bound, never pasted in. Every filter that decides what the person sees is
/// in `WhatsAppMapping` (tested), and the SQL only narrows what's read.
public enum WhatsAppQuery {
    /// The chat's flags, mute and picture, shared by the message and chat queries.
    private static func chatColumns(_ schema: WhatsAppSchema) -> [String] {
        [
            "\(schema.column("s", "ZWACHATSESSION", "ZARCHIVED")) AS archived",
            "\(schema.column("s", "ZWACHATSESSION", "ZHIDDEN")) AS hidden",
            "\(schema.column("s", "ZWACHATSESSION", "ZREMOVED")) AS removed",
            "\(schema.column("pc", "ZWACHATPUSHCONFIG", "ZMUTEDUNTIL", joined: schema.joinsMute)) AS mutedUntil",
            "\(schema.column("pp", "ZWAPROFILEPICTUREITEM", "ZPATH", joined: schema.joinsPicture)) AS picture",
            "\(schema.column("gi", "ZWAGROUPINFO", "ZPICTUREPATH", joined: schema.joinsGroupInfo)) AS groupPicture",
        ]
    }

    private static func chatJoins(_ schema: WhatsAppSchema) -> [String] {
        var joins: [String] = []
        if schema.joinsMute { joins.append("LEFT JOIN ZWACHATPUSHCONFIG pc ON pc.ZJID = s.ZCONTACTJID") }
        if schema.joinsPicture { joins.append("LEFT JOIN ZWAPROFILEPICTUREITEM pp ON pp.ZJID = s.ZCONTACTJID") }
        if schema.joinsGroupInfo { joins.append("LEFT JOIN ZWAGROUPINFO gi ON gi.Z_PK = s.ZGROUPINFO") }
        return joins
    }

    /// Messages after `?1` (the last one seen), oldest first, at most `?2` rows.
    public static func newMessages(_ schema: WhatsAppSchema) -> String {
        let columns = [
            "m.Z_PK AS pk", "m.ZCHATSESSION AS chat", "m.ZISFROMME AS fromMe", "m.ZMESSAGETYPE AS type",
            "m.ZMESSAGEDATE AS date", "m.ZTEXT AS text",
            "\(schema.column("m", "ZWAMESSAGE", "ZGROUPEVENTTYPE")) AS groupEvent",
            "\(schema.column("m", "ZWAMESSAGE", "ZPUSHNAME")) AS pushName",
            "s.ZCONTACTJID AS jid", "s.ZPARTNERNAME AS name",
            "\(schema.column("gm", "ZWAGROUPMEMBER", "ZCONTACTNAME", joined: schema.joinsMember)) AS memberName",
            "\(schema.column("gm", "ZWAGROUPMEMBER", "ZFIRSTNAME", joined: schema.joinsMember)) AS memberFirstName",
            "\(schema.column("gm", "ZWAGROUPMEMBER", "ZMEMBERJID", joined: schema.joinsMember)) AS memberJID",
            "\(schema.column("mi", "ZWAMEDIAITEM", "ZMOVIEDURATION", joined: schema.joinsMedia)) AS duration",
            "\(schema.column("mi", "ZWAMEDIAITEM", "ZMEDIALOCALPATH", joined: schema.joinsMedia)) AS mediaPath",
        ] + chatColumns(schema)
        var joins = ["JOIN ZWACHATSESSION s ON s.Z_PK = m.ZCHATSESSION"]
        if schema.joinsMember { joins.append("LEFT JOIN ZWAGROUPMEMBER gm ON gm.Z_PK = m.ZGROUPMEMBER") }
        if schema.joinsMedia { joins.append("LEFT JOIN ZWAMEDIAITEM mi ON mi.Z_PK = m.ZMEDIAITEM") }
        joins += chatJoins(schema)
        return "SELECT \(columns.joined(separator: ", ")) FROM ZWAMESSAGE m \(joins.joined(separator: " ")) "
            + "WHERE m.Z_PK > ?1 ORDER BY m.Z_PK LIMIT ?2"
    }

    /// The most recent chats, newest first, at most `?1` rows (ask for more than are shown:
    /// `WhatsAppMapping.chats` drops channels and broadcasts and keeps 30).
    public static func chats(_ schema: WhatsAppSchema) -> String {
        let columns = [
            "s.Z_PK AS pk", "s.ZCONTACTJID AS jid", "s.ZPARTNERNAME AS name", "s.ZUNREADCOUNT AS unread",
            "s.ZLASTMESSAGEDATE AS lastDate",
            "\(schema.column("s", "ZWACHATSESSION", "ZLASTMESSAGETEXT")) AS lastText",
            "\(schema.column("lm", "ZWAMESSAGE", "ZMESSAGETYPE", joined: schema.joinsLastMessage)) AS lastType",
            "\(schema.column("lm", "ZWAMESSAGE", "ZISFROMME", joined: schema.joinsLastMessage)) AS lastFromMe",
            "\(schema.column("lm", "ZWAMESSAGE", "ZTEXT", joined: schema.joinsLastMessage)) AS lastMessageText",
        ] + chatColumns(schema)
        var joins: [String] = []
        if schema.joinsLastMessage { joins.append("LEFT JOIN ZWAMESSAGE lm ON lm.Z_PK = s.ZLASTMESSAGE") }
        joins += chatJoins(schema)
        let filters = ["s.ZLASTMESSAGEDATE IS NOT NULL",
                       schema.isClear("s", "ZWACHATSESSION", "ZREMOVED"),
                       schema.isClear("s", "ZWACHATSESSION", "ZHIDDEN"),
                       schema.isClear("s", "ZWACHATSESSION", "ZARCHIVED")]
        return "SELECT \(columns.joined(separator: ", ")) FROM ZWACHATSESSION s \(joins.joined(separator: " ")) "
            + "WHERE \(filters.joined(separator: " AND ")) ORDER BY s.ZLASTMESSAGEDATE DESC LIMIT ?1"
    }

    /// Chats with something unread (a negative count is "marked as unread"), with their mute.
    public static func unread(_ schema: WhatsAppSchema) -> String {
        let mute = schema.joinsMute ? " LEFT JOIN ZWACHATPUSHCONFIG pc ON pc.ZJID = s.ZCONTACTJID" : ""
        return "SELECT s.Z_PK AS pk, s.ZCONTACTJID AS jid, s.ZUNREADCOUNT AS unread, "
            + "\(schema.column("s", "ZWACHATSESSION", "ZARCHIVED")) AS archived, "
            + "\(schema.column("s", "ZWACHATSESSION", "ZHIDDEN")) AS hidden, "
            + "\(schema.column("s", "ZWACHATSESSION", "ZREMOVED")) AS removed, "
            + "\(schema.column("pc", "ZWACHATPUSHCONFIG", "ZMUTEDUNTIL", joined: schema.joinsMute)) AS mutedUntil "
            + "FROM ZWACHATSESSION s\(mute) WHERE COALESCE(s.ZUNREADCOUNT, 0) <> 0"
    }

    /// The newest message's id: where "new" starts when the island starts watching.
    public static let maxMessage = "SELECT MAX(Z_PK) AS maxPK FROM ZWAMESSAGE"

    /// The columns a table has.
    public static let tableInfo = "SELECT name FROM pragma_table_info(?1)"

    /// A linked id's phone number, from `LID.sqlite`: `?1` the JID as the chat has it,
    /// `?2` without its `@lid`.
    public static let lidPhone = "SELECT ZPHONENUMBER AS phone FROM ZWAPHONENUMBERLIDPAIR WHERE ZLID = ?1 OR ZLID = ?2 LIMIT 1"

    /// Numbers only, for the debug line when the monitor first opens the store: how many
    /// chats and messages, the message type codes in use, and how often each flag is NULL
    /// (`WhatsAppMapping` treats NULL as 0). Never a name, a number or a word of text.
    public static func statistics(_ schema: WhatsAppSchema) -> [(label: String, sql: String)] {
        var list: [(String, String)] = [
            ("chats", "SELECT COUNT(*) AS n FROM ZWACHATSESSION"),
            ("messages", "SELECT COUNT(*) AS n FROM ZWAMESSAGE"),
            ("fromMeNull", "SELECT COUNT(*) AS n FROM ZWAMESSAGE WHERE ZISFROMME IS NULL"),
            ("types", "SELECT ZMESSAGETYPE AS type, COUNT(*) AS n FROM ZWAMESSAGE GROUP BY ZMESSAGETYPE ORDER BY n DESC LIMIT 20"),
            ("lidChats", "SELECT COUNT(*) AS n FROM ZWACHATSESSION WHERE ZCONTACTJID LIKE '%@lid'"),
        ]
        if schema.has("ZWAMESSAGE", "ZGROUPEVENTTYPE") {
            list.append(("groupEventNull", "SELECT COUNT(*) AS n FROM ZWAMESSAGE WHERE ZGROUPEVENTTYPE IS NULL"))
        }
        for column in ["ZARCHIVED", "ZHIDDEN", "ZREMOVED"] where schema.has("ZWACHATSESSION", column) {
            list.append(("\(column.lowercased())Null", "SELECT COUNT(*) AS n FROM ZWACHATSESSION WHERE \(column) IS NULL"))
        }
        if schema.has("ZWACHATPUSHCONFIG", "ZMUTEDUNTIL") {
            // How "muted forever" is stored: the largest and smallest end dates, and how many are negative.
            list.append(("mutedMax", "SELECT MAX(ZMUTEDUNTIL) AS n FROM ZWACHATPUSHCONFIG"))
            list.append(("mutedNegative", "SELECT COUNT(*) AS n FROM ZWACHATPUSHCONFIG WHERE ZMUTEDUNTIL < 0"))
        }
        if schema.has("ZWAPROFILEPICTUREITEM", "ZPATH") {
            list.append(("picturesAbsolute", "SELECT COUNT(*) AS n FROM ZWAPROFILEPICTUREITEM WHERE ZPATH LIKE '/%'"))
            list.append(("picturesRelative", "SELECT COUNT(*) AS n FROM ZWAPROFILEPICTUREITEM WHERE ZPATH NOT LIKE '/%'"))
        }
        return list
    }
}

/// The diagnostics check, as yes/no answers.
public struct WhatsAppCheck: Equatable, Sendable {
    public var installed: Bool
    public var running: Bool
    /// nil: not tried (no container).
    public var readable: Bool?
    /// Required columns missing; nil when the store couldn't be opened.
    public var missing: [String]?

    public init(installed: Bool, running: Bool, readable: Bool?, missing: [String]?) {
        self.installed = installed
        self.running = running
        self.readable = readable
        self.missing = missing
    }

    public enum State: Equatable, Sendable { case good, warning, info }

    public struct Row: Equatable, Sendable {
        public let id: String
        public let title: String
        public let detail: String
        public let state: State
    }

    /// One line per answer. No names, paths of messages or counts of anything personal: the
    /// rows go into a copied report.
    public var rows: [Row] {
        var rows = [
            Row(id: "whatsapp-app", title: "WhatsApp", detail: installed ? (running ? "Installed and running" : "Installed, not running")
                    : "Not installed", state: installed ? .good : .info),
        ]
        switch readable {
        case true?:
            rows.append(Row(id: "whatsapp-db", title: "WhatsApp's messages", detail: "Readable (Full Disk Access is on)", state: .good))
        case false?:
            rows.append(Row(id: "whatsapp-db", title: "WhatsApp's messages",
                            detail: "Not readable: allow Full Disk Access for LiveIsland in System Settings", state: .warning))
        case nil:
            rows.append(Row(id: "whatsapp-db", title: "WhatsApp's messages", detail: "No WhatsApp data on this Mac", state: .info))
        }
        if let missing {
            rows.append(missing.isEmpty
                ? Row(id: "whatsapp-schema", title: "Message store", detail: "Every column LiveIsland reads is there", state: .good)
                : Row(id: "whatsapp-schema", title: "Message store", detail: "Missing \(missing.joined(separator: ", "))", state: .warning))
        }
        return rows
    }
}
