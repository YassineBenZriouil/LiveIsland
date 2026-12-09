import LiveIslandCore
import SwiftUI

/// The first launch's note in the open island: on a Mac with a notch the idle island is the
/// notch itself, so this is the one moment that shows LiveIsland is there and how to reach it.
/// It also asks which coding agents the person uses (with a guess from what's installed
/// picked); after an update that added the question, it only asks. Closed unanswered, it asks
/// again at the next launch.
struct WelcomeHint: View {
    @EnvironmentObject private var model: IslandModel
    let layout: IslandLayout

    var body: some View {
        HStack(alignment: .top, spacing: YBZ.Space.s3) {
            // A grey glass well with a white outline icon: no colour, no gradient.
            Image(systemName: model.welcomesFirstRun ? "cursorarrow.motionlines" : IslandTab.agents.symbol)
                .font(.system(size: YBZ.Size.iconMedium, weight: .semibold))
                .foregroundStyle(YBZ.Palette.iconActive)
                .frame(width: YBZ.Size.control, height: YBZ.Size.control)
                .background(RoundedRectangle(cornerRadius: YBZ.Radius.control, style: .continuous).fill(YBZ.Glass.active))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: YBZ.Space.s1) {
                Text(model.welcomesFirstRun ? "LiveIsland is running" : "Which coding agents do you use?")
                    .ybzText(.title)
                    .foregroundStyle(YBZ.Palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                if model.welcomesFirstRun {
                    Text(pointingHint)
                        .ybzText(.caption)
                        .foregroundStyle(YBZ.Palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if model.welcomeAsksAgents {
                    HStack(spacing: YBZ.Space.s3) {
                        if model.welcomesFirstRun {
                            Text("You use").ybzText(.caption).foregroundStyle(YBZ.Palette.textSecondary)
                        }
                        AgentChoicePicker(selection: model.agentChoice) { model.chooseAgents($0) }
                    }
                    .padding(.top, YBZ.Space.s1)
                    Text("LiveIsland shows only these. Change it anytime in Settings › AI Agents.")
                        .ybzText(.caption)
                        .foregroundStyle(YBZ.Palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // One primary action; the rest are ghost buttons.
                HStack(spacing: YBZ.Space.s2) {
                    // Keeps the picked answer, the guess too, so it isn't asked again.
                    Button(model.welcomesFirstRun ? "Got it" : "Done") {
                        keepAnswer()
                        model.collapse()
                    }
                    .buttonStyle(.ybzPrimary)
                    if model.hasNoSwitcher {
                        Button("Set up account switching") { keepAnswer(); model.openSettings(.accounts) }
                            .buttonStyle(.ybzGhost)
                            .help("\(model.agentChoice.switchers) \(model.agentChoice == .both ? "switch" : "switches") \(model.agentChoice.names) accounts, by hand or before one runs out")
                    }
                    Button("Settings") { keepAnswer(); model.openSettings(.island) }
                        .buttonStyle(.ybzGhost)
                }
                .padding(.top, YBZ.Space.s2)
            }
            Spacer(minLength: 0)
        }
        // A YBZ card on the island's glass: 16pt radius, a hairline, no shadow.
        .ybzGlassCard(padding: YBZ.Space.s4)
    }

    /// Any button that moves on keeps the answer picked, the guess too, so it isn't asked again.
    private func keepAnswer() {
        if model.needsAgentChoice { model.chooseAgents(model.agentChoice) }
    }

    /// Where to point, as the island sits on this display.
    private var pointingHint: String {
        let target = layout.isFloating ? "the island" : layout.hasNotch ? "the notch" : "the top middle of the screen"
        return "Point at \(target) to open it, or click it. It shows what's playing, your \(model.agentChoice.names) sessions, calls and timers, and closes when the pointer leaves."
    }
}
