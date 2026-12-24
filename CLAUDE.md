# CLAUDE.md

Guidance for Claude Code when working in this repository. The detailed engineering rules (hard rules, layout table, demo media recipes, style) are in `AGENTS.md`, imported below; this file is the summary and the project rules.

@AGENTS.md

## What it is

LiveIsland is a macOS menu bar app (`LSUIElement`, no Dock icon) that turns the notch into a Dynamic Island: now playing from any app (with an optional live waveform and Sing With Me lyrics), Claude Code and Codex sessions with their usage limits and account switching, new messages from connected chat apps (WhatsApp, opt-in), calls, microphone and camera, AirPods and battery, timers and the calendar.

- Swift with SwiftUI and AppKit, built with SwiftPM (`// swift-tools-version:5.10`). No Xcode project and no package dependencies; the only third-party code is the vendored `ThirdParty/mediaremote-adapter` (BSD-3-Clause, built with CMake).
- Minimum macOS 14 (`platforms: [.macOS(.v14)]`, `LSMinimumSystemVersion` 14.0). Liquid Glass needs the macOS 26 SDK: every glass call sits behind `#available(macOS 26, *)` (`Island/Glass.swift`, plus the lyrics card and tuning panel in `Lyrics/`), with a material, `NSVisualEffectView` or plain-tint fallback before it.
- Three targets in `Package.swift`: `LiveIslandCore` (parsers and decisions, no UI or system access, the only tested code), the `LiveIsland` executable on top of it, and `LiveIslandCoreTests` (Swift Testing).
- Bundle id `com.ybz.liveisland`, URL scheme `liveisland://`, version in `Resources/Info.plist` (`CFBundleShortVersionString`, `CFBundleVersion`). Logs use the subsystem `com.ybz.liveisland`.

## Commands

Builds need only the Command Line Tools and CMake (`brew install cmake`).

- `swift build`: the quick compile check. Trust it over SourceKit's single-file "Cannot find … in scope" noise.
- `./scripts/TEST.sh`: all tests. It adds the Swift Testing plugin, framework and library paths the Command Line Tools leave out, and passes extra arguments to `swift test`. Filter by Swift type and function name, not the `@Suite` title: `./scripts/TEST.sh --filter DisplayChoiceTests` or `--filter "DisplayChoiceTests/goesWhereThePersonPicked"`.
- `./scripts/BUILD.sh`: builds the adapter (once, for macOS 14) and `build/LiveIsland.app` (ad-hoc signed, hardened runtime, `Resources/LiveIsland.entitlements`), then quits the running copy and replaces the one in `~/Documents/App` (where the user keeps every app they run; elsewhere `/Applications` or `~/Applications`) and opens it. **This restarts the user's live app.** `INSTALL=0 ./scripts/BUILD.sh` only builds; `UNIVERSAL=1` adds Intel; CI never installs.
- `./scripts/RELEASE.sh`: universal build into `dist/LiveIsland.zip` plus `dist/LiveIsland.zip.sha256`. With `LIVEISLAND_IDENTITY` (Developer ID) and `LIVEISLAND_NOTARY_PROFILE` it also signs for distribution and notarizes. It prints each binary's architectures and minimum macOS: both must say `macOS 14.0+`.
- `./scripts/MAKE-ICON.sh`: redraws the app icon (see below).
- CI (`.github/workflows/build.yml`) runs `TEST.sh` and `BUILD.sh` on `macos-26` for pushes to `main`, `v*` tags and pull requests, and uploads the zipped app as an artifact.

Gates before a commit: `swift build` with 0 warnings and `./scripts/TEST.sh` passing. Every change to `LiveIslandCore` comes with tests.

## Architecture

- `Sources/LiveIslandCore/`: everything testable: transcript and rollout parsing (`JSONLScanner`, `ClaudeTranscript`, `CodexRollout`), incremental usage ledgers and cost, limits, accounts and the two switchers' JSON and commands, what wins the notch (`IslandActivity`, `IslandMoments`, `Ordering`), placement and display choice, update versions and release answers, lyrics (LRC, LRCLIB, panel layout, appearance), `AgentChoice`, links, formatting and VoiceOver words, Messages (the neutral message model, when a message pops, and WhatsApp's rows, schema check, SQL and links).
- `Sources/LiveIsland/App/`: `IslandModel` (all state and settings, `@Published`; what the notch shows comes from `IslandModel.activities` → `IslandActivity.mostImportant`) and `LiveIslandApp` (entry point, `liveisland://` links).
- `Island/`: the fixed transparent panel (`IslandWindow`), compact and expanded views (`IslandView`, `ExpandedIsland`), `AccountsPage`, `MessagesPage` (the Messages tab and the new-message card), `LevelBars`, `Glass`, `YBZ`, `Motion`, `WelcomeHint`, `AgentChoicePicker`.
- `Providers/`: live sources: now playing (media adapter, Spotify and Music scripting), output volume, the waveform's audio tap, `AgentMonitor` (FSEvents and a worker queue), session hosts, system (mic, camera, calls, battery, Bluetooth), microphone mute, screen state, calendar, and message sources (`MessageSource`, `WhatsAppMonitor`).
- `Accounts/`: claude-swap and ccswap controllers, `AccountsMonitor`, who Claude Code and Codex are logged in as, finding `claude` and the Python installers.
- `Lyrics/`: Sing With Me (settings, provider and disk cache, its own window, the lyrics view, the Media tab's card, the tuning panel).
- `Settings/`: the Settings window (General, Island, Media, AI Agents, Accounts, Messages, Software Update, About), the Accounts and Messages pages, diagnostics, Sing With Me settings and the menu bar panel.
- `Support/`: process running, login item, artwork colours, Claude Code status line setup, `Updater`, the global hot key, the AppleScript queue, notifications, Focus status.

`AGENTS.md` has the file-by-file table.

## Agent choice

`AgentChoice` (in `LiveIslandCore/AgentChoice.swift`) is `.claude`, `.codex` or `.both`, saved under the `agentChoice` user default. `WelcomeHint` asks on first launch (pre-set from `AgentChoice.guess`, from whether `~/.claude` and `~/.codex` exist); Settings › AI Agents changes it. Older versions' per-agent toggles are migrated by `AgentChoice.migrated`.

A turned-off agent is gone, not hidden: no sessions, limits, accounts, switcher, copy or links. `AgentMonitor` stops watching its folder, `AccountsMonitor` stops reading its login and its swap controller is stopped (`IslandModel.applyAgentChoice`). Name agents in copy through `AgentChoice.names`, `eitherName` and `switchers`, never "Claude Code and Codex" by hand.

## Messages

Messages is provider-neutral: `MessageService` (only `.whatsApp` today), `Conversation`, `IncomingMessage`, `ConversationRef` (service + the service's own id, plus a handle such as a phone number) and `MessageKind` live in `LiveIslandCore/Messages.swift`; `MessagePop` (when a message opens the island) and `MessageReadWatch` in `MessageMoments.swift`. Each service is a `MessageSource` (`Providers/MessageSource.swift`) that maps its own data into those types; WhatsApp's is `WhatsAppMonitor`, with its rows, links and SQL in `LiveIslandCore/WhatsApp.swift` and `WhatsAppStore.swift`. Add a service by adding a case, a source and its Settings row: nothing else names WhatsApp.

- **Opt-in per service.** Settings › Messages lists the connected services with Connect and Disconnect, saved under `messages.<service>.connected` (off by default) with the service's options (`showText`, `popMuted`, `popGroups`). With none connected the Messages tab doesn't exist, no source runs and nothing about messages shows (`IslandModel.applyMessages`), like a turned-off agent.
- **WhatsApp** reads the WhatsApp Mac app's `ChatStorage.sqlite` in `~/Library/Group Containers/group.net.whatsapp.WhatsApp.shared` (`LIVEISLAND_WHATSAPP_CONTAINER` points it at a folder of example data instead). It needs **Full Disk Access**, which macOS never prompts for; Settings › Messages detects it by opening the store and links to `x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles`. An ad-hoc rebuild may lose the grant.
- **A new message** (`IslandActivity.message`, priority 89: below calls, a finished timer and an agent that needs you, above everything ongoing) opens the island for 5 s with its card, then shows in the closed notch for 12 s more, or until the conversation is read in the app. Not in a Focus with Stay quiet in Focus on, not while the service's app is in front, not for muted, archived or group chats unless their settings say so, never for a message older than 10 minutes.
- Opening a conversation (`whatsapp://send?phone=…`, `?jid=…` for groups) happens only on the person's click. Replies come in the next phase: `MessageCapabilities.canReply` is false and `IslandModel.beginReply(to:)` is the seam.
- Verify against the real store with the debug line (counts only): `/usr/bin/log show --last 10m --predicate 'subsystem == "com.ybz.liveisland" AND category == "whatsapp"'`.

## Accounts and switchers

- **claude-swap** (`cswap`, realiti4/claude-swap) holds and switches Claude Code logins; LiveIsland never reads, copies or writes one.
- **ccswap** (errhythm/ccswap, a claude-swap fork) does the same for Codex only, always run with its own `HOME` under `~/Library/Application Support/LiveIsland/ccswap` so it never touches claude-swap's data.
- Both are installed through uv, pipx or Homebrew (`PythonTools`), run directly (never through a shell), and their automatic `auto` loops stay off until the user turns them on. Test with stand-ins via `LIVEISLAND_CSWAP` and `LIVEISLAND_CCSWAP`, never real accounts, and never print a token. Details are in `AGENTS.md`.

## Updater

`Support/Updater.swift` reads `https://api.github.com/repos/YassineBenZriouil/LiveIsland/releases/latest` at most once a day (if allowed) and installs only when the person taps Update now in Settings › Software Update. The release asset names are fixed and must not change: **`LiveIsland.zip`** and **`LiveIsland.zip.sha256`** (`Updates.archiveName`). A download must match its checksum, carry the bundle id `com.ybz.liveisland` at the promised version and pass `codesign --verify` before it replaces the app. To release: bump both versions in `Resources/Info.plist`, run `./scripts/RELEASE.sh`, and attach both files from `dist/` to the GitHub release.

## UI rules

- The look is the **YBZ Design System** (`~/Documents/Pro/YBZ-Design-System`, its `DESIGN.md`) on Liquid Glass. Draw only with the tokens and components in `Island/YBZ.swift`: `YBZ.Palette`, `YBZ.Glass`, `YBZ.TextRole` (`.ybzText`), `YBZ.Radius`, `YBZ.Space`, `YBZ.Size`, `YBZ.Opacity`, `YBZ.Timing`, and `ybzGlassCard`, `ybzInset`, `ybzField`, `YBZButtonStyle` (`.ybzPrimary`, `.ybzGhost`, `.ybzDestructive`, `.ybzIcon`), `YBZProgressBar`, `YBZBadge`, `YBZDivider`, `YBZToggleStyle` (`.ybz`), `YBZSegmentedPicker`. Never a one-off colour, font size, radius or duration.
- Black, white and grey only; `#ff3b30` means an error or a limit that has run out. The artwork's colour appears only as a faint glass tint.
- Toggles are YBZ's On | Off segmented control; two to five short options use `YBZSegmentedPicker`, never `.pickerStyle(.segmented)`.
- Presses only dim (`YBZ.Opacity`), never scale. No shadows or glows (Sing With Me's optional shadow under the words is the person's choice).
- UI state changes take 300 ms at most and never bounce (`YBZ.Timing`). The one exception is the island's own open, close and reshape spring (`Motion.island`), YBZ's named motion exception; under Reduce Motion it becomes a short ease.
- The island is always dark; Settings and the menu bar panel follow the system appearance.
- Copy: sentence case everywhere, buttons included ("Update now", "Sign in…"), British spelling, " · " rather than an em dash, SF Symbols rather than Unicode symbols or emoji.

## App icon

`scripts/MAKE-ICON.swift` draws the icon in code (a flat black body, a white line-drawn MacBook whose screen carries a white island with a black live dot). `./scripts/MAKE-ICON.sh` renders it at 1024 px and writes `Resources/AppIcon.icns` and `demo/icon.png`. Change the icon only through the script. The landing page's brand files come from this icon.

## Landing page

The landing page lives in its own private repo, `YassineBenZriouil/LiveIsland-Landing`. There is no website in this repo (the old `docs/` site was removed).

## Testing notes

- Terminal usually can't take screenshots (no Screen Recording permission); ask the user for one to check the UI.
- Your own session shows up in the island while you work on it: a "working" Claude Code session is expected, not a bug.
- Each new ad-hoc-signed build may need Calendar, Bluetooth, Automation and system audio recording permissions granted again.
- `open "liveisland://…"` goes to whichever copy macOS picks, often the installed `~/Documents/App/LiveIsland.app`, which then runs next to your build. Test links with `open -a "$PWD/build/LiveIsland.app" "liveisland://…"`.
- `pkill -x LiveIsland` quits it cleanly (it handles SIGTERM and stops the media adapter); a leftover adapter from a crash is cleaned up at the next launch.
- Terminal has no Full Disk Access: never try to read WhatsApp's data from it, and never work around that. Test Messages with synthetic stores (`WhatsAppTests`) or `LIVEISLAND_WHATSAPP_CONTAINER`.
- Demo captures use example data only: stand-ins via `LIVEISLAND_CSWAP`, `LIVEISLAND_CCSWAP` and `LIVEISLAND_AGENT_HOME` (see "Demo media" in `AGENTS.md`), and never show a window that steals focus.

## Rules

- Work directly on `main`. Never create branches or worktrees.
- Commit messages never mention Claude or AI, and never include a `Co-Authored-By` trailer.
- Never put an email address anywhere: code, docs, commits or scripts. The author is Yassine Ben Zriouil.
- No GitHub or repo links in the app UI; credit links go only to https://yassine.benzriouil.com.
- Markdown filenames are uppercase (`README.md`, `CLAUDE.md`, `AGENTS.md`).
- Never reintroduce the original fork's author or links. `LICENSE` keeps the original MIT copyright line next to Yassine's because the license requires it; nothing else credits the original project.
- No new third-party dependencies.
