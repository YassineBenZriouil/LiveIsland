import Foundation

/// Which coding agents the person uses: Claude Code, Codex, or both. Whatever they don't use
/// leaves LiveIsland completely: its sessions, limits, accounts and switcher, and its files
/// are no longer watched.
public enum AgentChoice: String, CaseIterable, Identifiable, Sendable {
    case claude
    case codex
    case both

    public var id: String { rawValue }

    /// What was saved, or nil when nothing (or something unknown) was: then LiveIsland asks.
    public init?(saved: String?) {
        guard let saved, let choice = AgentChoice(rawValue: saved) else { return nil }
        self = choice
    }

    public var saved: String { rawValue }

    /// The agents this choice keeps, in the order the app lists them.
    public var kinds: [AgentKind] {
        switch self {
        case .claude: return [.claude]
        case .codex: return [.codex]
        case .both: return [.claude, .codex]
        }
    }

    public func includes(_ kind: AgentKind) -> Bool { kinds.contains(kind) }

    /// The one agent left, when only one is.
    public var only: AgentKind? { kinds.count == 1 ? kinds[0] : nil }

    /// The picker's words.
    public var label: String {
        switch self {
        case .claude: return AgentKind.claude.displayName
        case .codex: return AgentKind.codex.displayName
        case .both: return "Both"
        }
    }

    /// For sentences that name every agent in use: "Claude Code and Codex", or just one.
    public var names: String { kinds.map(\.displayName).joined(separator: " and ") }

    /// The same, as alternatives: "Claude Code or Codex".
    public var eitherName: String { kinds.map(\.displayName).joined(separator: " or ") }

    /// The account switchers in use: "claude-swap and ccswap", or just one.
    public var switchers: String { kinds.map(Self.switcher(for:)).joined(separator: " and ") }

    /// The tool that switches an agent's accounts.
    public static func switcher(for kind: AgentKind) -> String { kind == .claude ? "claude-swap" : "ccswap" }

    /// A kind the app may show: the one asked for when it's in use, else the first that is.
    /// Keeps a list picker or a link from landing on an agent that's been turned off.
    public func pick(_ kind: AgentKind) -> AgentKind { includes(kind) ? kind : kinds[0] }

    /// The sessions of the agents in use.
    public func filter(_ sessions: [AgentSession]) -> [AgentSession] {
        sessions.filter { includes($0.kind) }
    }

    /// A first guess from what's installed (`~/.claude`, `~/.codex`): one folder means that
    /// agent, both or neither mean both, so nothing is hidden before the person answers.
    public static func guess(claudeInstalled: Bool, codexInstalled: Bool) -> AgentChoice {
        switch (claudeInstalled, codexInstalled) {
        case (true, false): return .claude
        case (false, true): return .codex
        default: return .both
        }
    }

    /// Earlier versions had a toggle per agent, both on until turned off. Exactly one left on
    /// says which agent is used; anything else (never touched, both on, both off) says nothing.
    /// The old toggle only hid sessions: an agent whose accounts still switch automatically
    /// (`claudeAuto`, `codexAuto`) is still in use, so then the person is asked instead.
    public static func migrated(showClaude: Bool?, showCodex: Bool?,
                                claudeAuto: Bool = false, codexAuto: Bool = false) -> AgentChoice? {
        switch (showClaude ?? true, showCodex ?? true) {
        case (true, false): return codexAuto ? nil : .claude
        case (false, true): return claudeAuto ? nil : .codex
        default: return nil
        }
    }
}
