import AppKit
import LiveIslandCore
import SwiftUI

// The Messages tab, the card a new message opens the island with, and their pieces. In YBZ's
// greys only: no service's brand colour comes in, and a service is named in grey text where
// there's more than one connected. Names and text are `privacySensitive` (blurred while the
// screen is shared), and the text itself is replaced by its kind through `MessageText`.

/// A conversation's picture in a circle; without one, its initials (or a person) on grey.
struct MessageAvatar: View {
    let name: String
    let image: NSImage?
    var isGroup = false
    var size: CGFloat = YBZ.Space.s8

    var body: some View {
        ZStack {
            if let image {
                // A face says who as much as a name: blurred while the screen is shared.
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fill).privacySensitive()
            } else {
                Circle().fill(YBZ.Glass.active)
                if let initials = MessageText.initials(name) {
                    Text(initials)
                        .font(.system(size: size * 0.38, weight: .semibold))
                        .foregroundStyle(YBZ.Palette.textSecondary)
                        .privacySensitive()
                } else {
                    Image(systemName: isGroup ? "person.2" : "person")
                        .font(.system(size: size * 0.42, weight: .medium))
                        .foregroundStyle(YBZ.Palette.textSecondary)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(YBZ.Glass.hairline, lineWidth: YBZ.Size.hairline))
        .accessibilityHidden(true)
    }
}

/// A message's preview with its kind's symbol: "Voice message · 0:12" with a microphone.
private struct PreviewLine: View {
    let text: String
    let symbol: String?
    var lines = 1

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: YBZ.Space.s1) {
            if let symbol { Image(systemName: symbol).imageScale(.small) }
            Text(text).lineLimit(lines).truncationMode(.tail).privacySensitive()
        }
    }
}

/// Unread messages: a white pill with the count in black, YBZ's strong mark.
private struct UnreadBadge: View {
    let count: Int

    var body: some View {
        Text(count > 99 ? "99+" : "\(count)")
            .ybzText(.micro, numbers: true)
            .foregroundStyle(YBZ.Palette.actionText)
            .padding(.horizontal, YBZ.Space.s1 + YBZ.Space.half)
            .frame(minWidth: YBZ.Space.s4 + YBZ.Space.half, minHeight: YBZ.Space.s4 + YBZ.Space.half)
            .background(Capsule().fill(YBZ.Palette.actionBackground))
            .accessibilityHidden(true)
    }
}

// MARK: - The card

/// The card a new message opens the island with for a moment: who, and a line or two. A
/// click shows the whole message in the Messages tab.
struct MessageCard: View {
    @EnvironmentObject private var model: IslandModel
    let message: IncomingMessage

    var body: some View {
        let options = model.options(for: message.service)
        let shape = RoundedRectangle(cornerRadius: YBZ.Radius.card, style: .continuous)
        HStack(alignment: .top, spacing: YBZ.Space.s3) {
            MessageAvatar(name: message.conversation.name,
                          image: model.avatar(for: message.picture, service: message.service),
                          isGroup: message.isGroup, size: YBZ.Space.s10)
            VStack(alignment: .leading, spacing: YBZ.Space.half) {
                HStack(spacing: YBZ.Space.s2) {
                    Text(MessageText.title(message)).ybzText(.title).lineLimit(1).privacySensitive()
                    Spacer(minLength: YBZ.Space.s2)
                    Text(model.messageTime.text(message.date)).ybzText(.caption, numbers: true)
                        .foregroundStyle(YBZ.Palette.textMuted)
                }
                PreviewLine(text: MessageText.preview(message, showText: options.showText, hidingDetails: model.hidesDetails),
                            symbol: message.kind.symbol, lines: 2)
                    .ybzText(.body)
                    .foregroundStyle(YBZ.Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if model.connectedServices.count > 1 {
                    Text(message.service.displayName).ybzText(.caption).foregroundStyle(YBZ.Palette.textMuted)
                }
            }
        }
        .padding(YBZ.Space.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(YBZ.Glass.hover, in: shape)
        .overlay(shape.strokeBorder(YBZ.Glass.hairline, lineWidth: YBZ.Size.hairline))
        .contentShape(shape)
        .onTapGesture { model.showMessage(message) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(MessageText.spoken(message, showText: options.showText, hidingDetails: model.hidesDetails))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: "Show the message") { model.showMessage(message) }
        .accessibilityAction(named: "Open in \(message.service.displayName)") { model.openConversation(message.conversation) }
        .help("Show the whole message")
    }
}

// MARK: - The tab

struct MessagesPage: View {
    @EnvironmentObject private var model: IslandModel

    var body: some View {
        if let message = model.messageFocus {
            MessageDetail(message: message)
        } else {
            ConversationList()
        }
    }
}

private struct ConversationList: View {
    @EnvironmentObject private var model: IslandModel

    var body: some View {
        let conversations = model.conversations
        VStack(alignment: .leading, spacing: YBZ.Space.s2) {
            HStack(spacing: YBZ.Space.s2) {
                Text("Conversations").ybzText(.label).foregroundStyle(YBZ.Palette.textMuted).accessibilityAddTraits(.isHeader)
                let unread = model.unreadConversations
                if unread > 0 {
                    Chip(text: Spoken.plural(unread, one: "1 unread", other: "\(unread) unread"), tone: .strong, numbers: true)
                }
                Spacer()
            }
            if conversations.isEmpty {
                EmptyMessages()
            } else {
                ScrollView {
                    VStack(spacing: YBZ.Space.s1) {
                        ForEach(conversations) { conversation in
                            ConversationRow(conversation: conversation)
                        }
                    }
                }
                .scrollIndicators(.never)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// Nothing to list: why (no access, not set up) and the way there, or just quiet.
private struct EmptyMessages: View {
    @EnvironmentObject private var model: IslandModel

    var body: some View {
        // The first connected service that isn't ready speaks for the tab.
        let problem = model.connectedServices.lazy.map { ($0, model.status(of: $0)) }.first { !$0.1.isReady && $0.1 != .starting }
        VStack(spacing: YBZ.Space.s2) {
            IconBadge(symbol: IslandTab.messages.symbol, size: YBZ.Space.s8 + YBZ.Space.s1)
            if let (service, status) = problem {
                Text(status == .needsAccess ? "Full Disk Access needed" : "Can't read \(service.displayName)").ybzText(.title)
                Text(status.summary(service))
                    .ybzText(.caption).foregroundStyle(YBZ.Palette.textMuted).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if status == .needsAccess {
                    Button("Open Privacy settings") { MessagesAccess.openPrivacySettings() }.buttonStyle(.ybzGhost)
                }
            } else {
                Text("No recent conversations").ybzText(.title)
                Text("New messages from \(model.connectedServices.map(\.displayName).joined(separator: " and ")) show up here.")
                    .ybzText(.caption).foregroundStyle(YBZ.Palette.textMuted).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct ConversationRow: View {
    @EnvironmentObject private var model: IslandModel
    @StateObject private var hover = YBZHover()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let conversation: Conversation

    var body: some View {
        let options = model.options(for: conversation.service)
        let shape = RoundedRectangle(cornerRadius: YBZ.Radius.control, style: .continuous)
        HStack(spacing: YBZ.Space.s3) {
            MessageAvatar(name: conversation.name, image: model.avatar(for: conversation.picture, service: conversation.service),
                          isGroup: conversation.isGroup)
            VStack(alignment: .leading, spacing: YBZ.Space.half) {
                HStack(spacing: YBZ.Space.s1) {
                    Text(conversation.name).ybzText(.tab).lineLimit(1).privacySensitive()
                        .foregroundStyle(YBZ.Palette.textPrimary)
                    if conversation.isMuted {
                        Image(systemName: "bell.slash").imageScale(.small).foregroundStyle(YBZ.Palette.textMuted)
                    }
                    // With more than one service connected, each row says which it's from.
                    if model.connectedServices.count > 1 {
                        Text(conversation.service.displayName).ybzText(.caption).foregroundStyle(YBZ.Palette.textGhost)
                    }
                }
                PreviewLine(text: MessageText.preview(conversation, showText: options.showText, hidingDetails: model.hidesDetails),
                            symbol: conversation.lastKind.symbol)
                    .ybzText(.caption)
                    .foregroundStyle(conversation.unread > 0 ? YBZ.Palette.textSecondary : YBZ.Palette.textMuted)
            }
            Spacer(minLength: YBZ.Space.s2)
            VStack(alignment: .trailing, spacing: YBZ.Space.s1) {
                if let date = conversation.lastDate {
                    Text(model.messageTime.text(date)).ybzText(.caption, numbers: true)
                        .foregroundStyle(conversation.unread > 0 ? YBZ.Palette.textPrimary : YBZ.Palette.textMuted)
                }
                if conversation.unread > 0 { UnreadBadge(count: conversation.unread) }
            }
        }
        .padding(.horizontal, YBZ.Space.s2)
        .padding(.vertical, YBZ.Space.s1 + YBZ.Space.half)
        .background(hover.isHovering ? YBZ.Glass.hover : .clear, in: shape)
        .contentShape(shape)
        .onHover { hovering in hover.isHovering = hovering }
        .animation(YBZ.Timing.reduced(YBZ.Timing.hover, reduceMotion), value: hover.isHovering)
        .onTapGesture { model.openConversation(conversation.ref) }
        .help("Open in \(conversation.service.displayName)")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(MessageText.spoken(conversation, showText: options.showText, hidingDetails: model.hidesDetails))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: "Open in \(conversation.service.displayName)") { model.openConversation(conversation.ref) }
    }
}

/// One message whole: who, when, everything it says, and the way to its conversation.
private struct MessageDetail: View {
    @EnvironmentObject private var model: IslandModel
    let message: IncomingMessage

    var body: some View {
        let options = model.options(for: message.service)
        VStack(alignment: .leading, spacing: YBZ.Space.s3) {
            HStack(spacing: YBZ.Space.s3) {
                Button {
                    withAnimation(YBZ.Timing.reduced(YBZ.Timing.tab, NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)) {
                        model.messageFocus = nil
                    }
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.ybzIcon)
                .help("Back to the conversations")
                .accessibilityLabel("Back to the conversations")
                MessageAvatar(name: message.conversation.name, image: model.avatar(for: message.picture, service: message.service),
                              isGroup: message.isGroup, size: YBZ.Space.s10)
                VStack(alignment: .leading, spacing: YBZ.Space.half) {
                    Text(message.conversation.name).ybzText(.title).lineLimit(1).privacySensitive()
                    Text(([message.sender, message.service.displayName].compactMap { $0 } + [model.messageTime.text(message.date)])
                        .joined(separator: " · "))
                        .ybzText(.caption, numbers: true).foregroundStyle(YBZ.Palette.textMuted).lineLimit(1).privacySensitive()
                }
                Spacer(minLength: YBZ.Space.s2)
                if MessageCapabilities.canReply(message.service) {
                    Button { model.beginReply(to: message.conversation) } label: { Label("Reply", systemImage: "arrowshape.turn.up.left") }
                        .buttonStyle(.ybzGhost)
                }
                Button { model.openConversation(message.conversation) } label: {
                    Label("Open in \(message.service.displayName)", systemImage: "arrow.up.forward.app")
                }
                .buttonStyle(.ybzPrimary)
            }
            ScrollView {
                HStack(alignment: .firstTextBaseline, spacing: YBZ.Space.s2) {
                    if let symbol = message.kind.symbol {
                        Image(systemName: symbol).foregroundStyle(YBZ.Palette.textMuted)
                    }
                    Text(MessageText.body(message, showText: options.showText, hidingDetails: model.hidesDetails))
                        .ybzText(.value)
                        .foregroundStyle(YBZ.Palette.textPrimary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .privacySensitive()
                    Spacer(minLength: 0)
                }
                .padding(YBZ.Space.s3)
            }
            .scrollIndicators(.never)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .ybzInset(radius: YBZ.Radius.card)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(MessageText.spoken(message, showText: options.showText, hidingDetails: model.hidesDetails))
    }
}

// MARK: - Closed island

/// The closed island's left wing for a message: who sent it, as their picture.
struct MessageWingAvatar: View {
    @EnvironmentObject private var model: IslandModel
    let message: IncomingMessage
    let size: CGFloat

    var body: some View {
        MessageAvatar(name: message.conversation.name, image: model.avatar(for: message.picture, service: message.service),
                      isGroup: message.isGroup, size: size)
    }
}

/// Full Disk Access: macOS never asks for it, so the person turns it on in System Settings.
enum MessagesAccess {
    static let privacyURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!

    static func openPrivacySettings() {
        NSWorkspace.shared.open(privacyURL, configuration: NSWorkspace.OpenConfiguration())
    }
}
