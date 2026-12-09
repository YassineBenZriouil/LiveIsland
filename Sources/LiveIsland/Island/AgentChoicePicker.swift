import LiveIslandCore
import SwiftUI

/// Claude Code | Codex | Both: YBZ's segmented control, for the welcome's question and
/// Settings › AI Agents. Each segment carries its agent's glyph, so it reads at a glance.
struct AgentChoicePicker: View {
    let selection: AgentChoice
    let choose: (AgentChoice) -> Void

    var body: some View {
        HStack(spacing: YBZ.Space.half) {
            ForEach(AgentChoice.allCases) { choice in
                AgentChoiceSegment(choice: choice, selected: choice == selection) { choose(choice) }
            }
        }
        .padding(3) // YBZ's segmented track padding.
        .ybzInset(radius: YBZ.Radius.control, recessed: true)
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Coding agents you use")
    }
}

private struct AgentChoiceSegment: View {
    let choice: AgentChoice
    let selected: Bool
    let action: () -> Void
    @StateObject private var hover = YBZHover()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            HStack(spacing: YBZ.Space.s1) {
                ForEach(choice.kinds, id: \.self) { kind in
                    AgentGlyph(kind: kind, size: 9).frame(width: YBZ.Size.iconSmall, height: YBZ.Size.iconSmall)
                }
                Text(choice.label).ybzText(.tab).lineLimit(1).fixedSize()
            }
            .foregroundStyle(selected ? YBZ.Palette.textPrimary
                             : hover.isHovering ? YBZ.Palette.textSecondary : YBZ.Palette.textMuted)
            .padding(.horizontal, YBZ.Space.s3)
            .padding(.vertical, YBZ.Space.half)
            .background(YBZSegmentFill(isSelected: selected))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover.isHovering = $0 }
        .animation(YBZ.Timing.reduced(YBZ.Timing.tab, reduceMotion), value: selected)
        .accessibilityLabel(choice == .both ? AgentChoice.both.names : choice.label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
