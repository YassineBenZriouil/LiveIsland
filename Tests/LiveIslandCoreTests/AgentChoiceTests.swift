import Foundation
import Testing
@testable import LiveIslandCore

@Suite("Agents in use")
struct AgentChoiceTests {
    @Test func eachChoiceKeepsItsAgents() {
        #expect(AgentChoice.claude.kinds == [.claude])
        #expect(AgentChoice.codex.kinds == [.codex])
        #expect(AgentChoice.both.kinds == [.claude, .codex])
        #expect(AgentChoice.claude.includes(.claude) && !AgentChoice.claude.includes(.codex))
        #expect(AgentChoice.codex.includes(.codex) && !AgentChoice.codex.includes(.claude))
        #expect(AgentChoice.both.includes(.claude) && AgentChoice.both.includes(.codex))
        #expect(AgentChoice.claude.only == .claude)
        #expect(AgentChoice.codex.only == .codex)
        #expect(AgentChoice.both.only == nil)
    }

    @Test func savesAsText() {
        #expect(AgentChoice(saved: nil) == nil)
        #expect(AgentChoice(saved: "") == nil)
        #expect(AgentChoice(saved: "gemini") == nil)
        for choice in AgentChoice.allCases {
            #expect(AgentChoice(saved: choice.saved) == choice)
        }
    }

    @Test func guessesFromWhatIsInstalled() {
        #expect(AgentChoice.guess(claudeInstalled: true, codexInstalled: false) == .claude)
        #expect(AgentChoice.guess(claudeInstalled: false, codexInstalled: true) == .codex)
        #expect(AgentChoice.guess(claudeInstalled: true, codexInstalled: true) == .both)
        // Nothing installed yet: hide nothing until the person says.
        #expect(AgentChoice.guess(claudeInstalled: false, codexInstalled: false) == .both)
    }

    @Test func adoptsTheOldTogglesOnlyWhenExactlyOneWasOn() {
        #expect(AgentChoice.migrated(showClaude: true, showCodex: false) == .claude)
        #expect(AgentChoice.migrated(showClaude: nil, showCodex: false) == .claude)
        #expect(AgentChoice.migrated(showClaude: false, showCodex: true) == .codex)
        #expect(AgentChoice.migrated(showClaude: false, showCodex: nil) == .codex)
        #expect(AgentChoice.migrated(showClaude: nil, showCodex: nil) == nil)
        #expect(AgentChoice.migrated(showClaude: true, showCodex: true) == nil)
        #expect(AgentChoice.migrated(showClaude: false, showCodex: false) == nil)
    }

    @Test func asksInsteadWhenTheHiddenAgentStillSwitchesAutomatically() {
        // Codex's sessions were hidden, but ccswap still switched its accounts: it's in use.
        #expect(AgentChoice.migrated(showClaude: true, showCodex: false, codexAuto: true) == nil)
        #expect(AgentChoice.migrated(showClaude: false, showCodex: true, claudeAuto: true) == nil)
        // Automatic switching for the agent that stays doesn't matter.
        #expect(AgentChoice.migrated(showClaude: true, showCodex: false, claudeAuto: true) == .claude)
        #expect(AgentChoice.migrated(showClaude: false, showCodex: true, codexAuto: true) == .codex)
    }

    @Test func picksOnlyAnAgentInUse() {
        #expect(AgentChoice.claude.pick(.codex) == .claude)
        #expect(AgentChoice.claude.pick(.claude) == .claude)
        #expect(AgentChoice.codex.pick(.claude) == .codex)
        #expect(AgentChoice.both.pick(.codex) == .codex)
        #expect(AgentChoice.both.pick(.claude) == .claude)
    }

    @Test func filtersSessions() {
        let now = Date()
        let sessions = [
            AgentSession(id: "/a.jsonl", kind: .claude, project: "app", state: .working, lastActivity: now),
            AgentSession(id: "/b.jsonl", kind: .codex, project: "api", state: .done, lastActivity: now),
        ]
        #expect(AgentChoice.claude.filter(sessions).map(\.id) == ["/a.jsonl"])
        #expect(AgentChoice.codex.filter(sessions).map(\.id) == ["/b.jsonl"])
        #expect(AgentChoice.both.filter(sessions).count == 2)
    }

    @Test func namesOnlyTheAgentsInUse() {
        #expect(AgentChoice.claude.names == "Claude Code")
        #expect(AgentChoice.codex.names == "Codex")
        #expect(AgentChoice.both.names == "Claude Code and Codex")
        #expect(AgentChoice.claude.eitherName == "Claude Code")
        #expect(AgentChoice.both.eitherName == "Claude Code or Codex")
        #expect(AgentChoice.claude.switchers == "claude-swap")
        #expect(AgentChoice.codex.switchers == "ccswap")
        #expect(AgentChoice.both.switchers == "claude-swap and ccswap")
        #expect(AgentChoice.both.label == "Both")
        #expect(AgentChoice.codex.label == "Codex")
    }
}
