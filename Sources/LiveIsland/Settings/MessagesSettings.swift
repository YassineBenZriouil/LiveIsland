import AppKit
import LiveIslandCore
import SwiftUI

/// The WhatsApp check shown under its options, kept while the page is (SwiftUI's @State needs
/// Xcode's plugins here). Run only while WhatsApp is connected.
@MainActor
final class MessagesSettingsState: ObservableObject {
    @Published private(set) var check: WhatsAppCheck?
    @Published private(set) var isChecking = false

    func run(_ monitor: WhatsAppMonitor?) {
        guard let monitor, !isChecking else { return }
        isChecking = true
        Task {
            check = await monitor.check()
            isChecking = false
        }
    }

    func clear() { check = nil }
}

/// Settings › Messages: the connected services, each with its access and options. A service
/// that isn't connected is read by nothing and shows nowhere else.
struct MessagesSettingsPage: View {
    @EnvironmentObject private var model: IslandModel
    @StateObject private var state = MessagesSettingsState()

    var body: some View {
        Form {
            Section {
                PageHeader(section: .messages,
                           detail: "New messages from your chat apps, in the island. Read on this Mac from the apps themselves: nothing is saved, and nothing is sent anywhere.")
            }
            Section {
                ForEach(MessageService.allCases, id: \.self) { service in
                    ServiceRow(service: service)
                }
            } header: {
                SettingsSectionTitle("Connected services")
            } footer: {
                Text("A service that isn't connected is never read, and the island has no Messages tab until one is.")
                    .settingsDetail()
            }
            if model.settings(for: .whatsApp).connected {
                whatsAppSections
            }
        }
        .onAppear(perform: refresh)
        .onChange(of: model.settings(for: .whatsApp).connected) { _, _ in refresh() }
    }

    private var whatsApp: WhatsAppMonitor? {
        model.settings(for: .whatsApp).connected ? model.messageSources[.whatsApp] as? WhatsAppMonitor : nil
    }

    /// Access may have been granted in System Settings since the last look.
    private func refresh() {
        if let whatsApp {
            model.recheckMessages(.whatsApp)
            state.run(whatsApp)
        } else {
            state.clear()
        }
    }

    @ViewBuilder private var whatsAppSections: some View {
        let status = model.status(of: .whatsApp)
        Section {
            LabeledContent {
                HStack(spacing: YBZ.Space.s2) {
                    if status == .needsAccess {
                        Button("Open Privacy settings") { MessagesAccess.openPrivacySettings() }.buttonStyle(.ybzPrimary)
                    }
                    Button("Check again", action: refresh).buttonStyle(.ybzGhost)
                }
            } label: {
                AccessLabel(status: status)
            }
            switch status {
            case .unsupported, .notInstalled, .unavailable:
                SettingsNotice(text: status.summary(.whatsApp), symbol: "exclamationmark.triangle",
                               isError: { if case .unsupported = status { return true } else { return false } }())
            default:
                EmptyView()
            }
            ToggleRow(symbol: "text.bubble", title: "Show message text",
                      detail: "Off: only who wrote and what kind of message (\"Photo\", \"Voice message\"). Text never shows while the screen is shared.",
                      isOn: binding(\.showText))
            ToggleRow(symbol: "bell.slash", title: "Pop for muted and archived chats",
                      detail: "Off: like WhatsApp itself, they stay quiet and only show in the list", isOn: binding(\.popMuted))
            ToggleRow(symbol: "person.2", title: "Pop for group messages", isOn: binding(\.popGroups))
            if let check = state.check {
                ForEach(check.rows, id: \.id) { row in
                    LabeledContent {
                        Text(row.detail).settingsDetail().multilineTextAlignment(.trailing)
                    } label: {
                        Label {
                            Text(row.title).ybzText(.body).foregroundStyle(YBZ.Palette.textPrimary)
                        } icon: {
                            Image(systemName: row.state == .good ? "checkmark.circle.fill"
                                  : row.state == .warning ? "exclamationmark.triangle.fill" : "info.circle")
                                .foregroundStyle(row.state == .warning ? YBZ.Palette.iconActive : YBZ.Palette.iconInactive)
                        }
                    }
                }
            } else if state.isChecking {
                ProgressView().controlSize(.small)
            }
            Text("LiveIsland reads WhatsApp's own database on this Mac, read-only, and only while WhatsApp is connected here. Message text and names stay in memory: they're never saved, logged or sent. It never writes to WhatsApp and never opens it by itself: only your click on Open in WhatsApp does.")
                .settingsDetail().fixedSize(horizontal: false, vertical: true)
        } header: {
            SettingsSectionTitle("WhatsApp")
        }
    }

    private func binding(_ key: WritableKeyPath<MessageOptions, Bool>) -> Binding<Bool> {
        Binding(get: { model.options(for: .whatsApp)[keyPath: key] },
                set: { value in
                    var options = model.options(for: .whatsApp)
                    options[keyPath: key] = value
                    model.setOptions(options, for: .whatsApp)
                })
    }
}

/// A service with Connect or Disconnect: the opt-in.
private struct ServiceRow: View {
    @EnvironmentObject private var model: IslandModel
    let service: MessageService

    var body: some View {
        let connected = model.settings(for: service).connected
        LabeledContent {
            if connected {
                Button("Disconnect") { model.connect(service, false) }.buttonStyle(.ybzGhost)
            } else {
                Button("Connect") { model.connect(service, true) }.buttonStyle(.ybzPrimary)
            }
        } label: {
            HStack(spacing: YBZ.Space.s3) {
                SettingsIcon(symbol: IslandTab.messages.symbol, isOn: connected)
                VStack(alignment: .leading, spacing: YBZ.Space.half) {
                    Text(service.displayName).ybzText(.body).foregroundStyle(YBZ.Palette.textPrimary)
                    Text(connected ? connectedDetail : detail).settingsDetail()
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// Connected: where it stands in a few words (the access row below says the rest).
    private var connectedDetail: String {
        switch model.status(of: service) {
        case .ready: return "Connected"
        case .needsAccess: return "Connected · waiting for Full Disk Access"
        case .starting, .off: return "Connected · looking for \(service.displayName)…"
        case let other: return "Connected · " + other.summary(service)
        }
    }

    private var detail: String {
        switch service {
        case .whatsApp: return "New messages and recent chats from the WhatsApp app on this Mac. Needs Full Disk Access."
        }
    }
}

/// Full Disk Access, as the store answered the last time it was opened.
private struct AccessLabel: View {
    let status: MessageSourceStatus

    var body: some View {
        HStack(spacing: YBZ.Space.s3) {
            SettingsIcon(symbol: "lock.shield", isOn: status != .needsAccess)
            VStack(alignment: .leading, spacing: YBZ.Space.half) {
                Text("Full Disk Access").ybzText(.body).foregroundStyle(YBZ.Palette.textPrimary)
                Text(detail).settingsDetail().fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var detail: String {
        switch status {
        case .needsAccess:
            return "Not allowed. macOS doesn't ask for it: turn on LiveIsland in System Settings › Privacy & Security › Full Disk Access. You may need to quit and reopen LiveIsland afterwards."
        case .ready, .unsupported, .unavailable: return "Allowed"
        case .starting, .off: return "Checking…"
        case .notInstalled: return "Not needed until WhatsApp is set up on this Mac"
        }
    }
}
