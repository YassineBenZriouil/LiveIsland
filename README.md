<div align="center">

<img src="demo/icon.png" alt="LiveIsland icon: a white outline of a laptop screen with a notch, on a black rounded square" width="112" height="112" />

# LiveIsland

**Your coding agents don't stop at a usage limit.**

A Dynamic Island for the Mac's notch. It moves Claude Code and Codex to your next account before the one in use runs out, and shows who's working, what's playing, and how much room every account has left.

**[Website](https://liveisland.benzriouil.com)**

<p>
  <img alt="Swift" src="https://img.shields.io/badge/Swift-111111?style=flat-square" />
  <img alt="SwiftUI and AppKit" src="https://img.shields.io/badge/SwiftUI_·_AppKit-111111?style=flat-square" />
  <img alt="macOS 14 or later" src="https://img.shields.io/badge/macOS-14%2B-111111?style=flat-square" />
  <img alt="Apple silicon and Intel" src="https://img.shields.io/badge/Apple_silicon_·_Intel-111111?style=flat-square" />
  <img alt="Claude Code and Codex" src="https://img.shields.io/badge/Claude_Code_·_Codex-111111?style=flat-square" />
  <img alt="Dark and light settings" src="https://img.shields.io/badge/dark_%26_light-settings-111111?style=flat-square" />
  <img alt="MIT license" src="https://img.shields.io/badge/license-MIT-1d1d1f?style=flat-square" />
</p>

<p>
  <a href="#highlights">Highlights</a> ·
  <a href="#features">Features</a> ·
  <a href="#see-it-in-action">See it in action</a> ·
  <a href="#install">Install</a> ·
  <a href="#how-switching-works">How switching works</a> ·
  <a href="#privacy">Privacy</a> ·
  <a href="#getting-started">Getting started</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="#links">Links</a>
</p>

<br />

<img src="demo/island-accounts.png" alt="The open island on the Accounts tab: claude-swap with Auto on, the Personal account in use at 41% of its 5 hours and 44% of its week, and Studio, with the most room, marked by a Switch button with a star" width="100%" />

</div>

<br />

You hand Claude Code or Codex a long job and walk away. Forty minutes later it has stopped: *You've hit your session limit · resets 3:45pm*. Nothing moves until you come back, sign in to another account and type "continue", while your other accounts sat idle the whole time. And the notch, a black bar in the middle of your screen, told you none of it.

LiveIsland keeps the work going. It lives in the notch, opens when you point at it, and closes when you move away. The island is always dark; Settings and the menu bar panel follow your Mac's appearance. Everything is black, white and grey, following the YBZ Design System.

<br />

## Highlights

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>Switches before the limit</h3>
      With Auto on, the account in use is swapped for the one with the most room before it runs out. Running Claude Code sessions follow within about 30 seconds.
    </td>
    <td width="50%" valign="top">
      <h3>Every account at a glance</h3>
      Each account's 5 hours, week, and a model's own week side by side, with when each resets. One click switches; a star marks the one with the most room.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>Who needs you</h3>
      Every Claude Code and Codex session: working, waiting on you, done. The notch says when one asks for something, and a click jumps to the right window or terminal tab.
    </td>
    <td width="50%" valign="top">
      <h3>Only the agents you use</h3>
      The first launch asks: Claude Code, Codex or both. The one you don't use is gone from everywhere, and its files aren't watched.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>A real Dynamic Island</h3>
      Now playing from any app with a live waveform, calls, microphone and camera, AirPods, battery, timers and your next meeting. The most important thing wins the notch.
    </td>
    <td width="50%" valign="top">
      <h3>Sing With Me</h3>
      The lyrics of the song playing, in time with it, in a small card under the notch. Off until you turn it on.
    </td>
  </tr>
  <tr>
    <td colspan="2" valign="top">
      <h3>Out of the way</h3>
      Clicks pass straight through everywhere outside the island, nothing steals focus, and it uses under 1% of one core while closed.
    </td>
  </tr>
</table>

<br />

## Features

### Agents
- **Every session** of Claude Code and Codex: working (with a timer), needs you (with the command or question it's waiting on), done or idle.
- **The agents you use.** Pick **Claude Code**, **Codex** or **Both** when LiveIsland first opens, or later in **Settings › AI Agents**. The other one disappears everywhere: its sessions, limits, accounts and switcher.
- **Jump to a session** in the app it runs in: VS Code, Cursor, Windsurf or Antigravity (the right window), Terminal or iTerm2 (the exact tab), or copy its resume command.
- **Limits as rings**: 5 hours when the account has that limit, the week, and each model's own week, plus tokens and the estimated cost today. A warning appears when the account in use is on pace to run out before it resets.
- **An optional sound** when an agent finishes or asks you something, and an optional notification when the island is hidden.

### Accounts
- **Automatic switching** with claude-swap (Claude Code) and ccswap (Codex), installed from **Settings › Accounts** in one click.
- **A card per account** with a bar and reset time for each limit, **In use** on the active one and **Switch** on the others.
- **Accounts, Automatic and Console** tabs in Settings: the accounts, each tool's own switch points and waits, and every command LiveIsland ran with its output.
- **Per-account control**: keep one out of automatic rotation, rename it, give it its own switch point, redeem a banked Codex reset, or remove it.

### Now playing
- **Any app** that plays audio or video. Spotify and Music are read directly, so a paused Spotify stays one click away while a video plays.
- **A real waveform** that moves with the music (macOS 14.2 or later), scrubbing, ±15 s, Up Next and Recently Played.
- **System volume and output device** under the player.
- **Sing With Me**: the line being sung fills in white as it's sung. Drag the card anywhere, resize it, and pick its glass, words and shape in **Settings › Media**. Click a line to jump there.

### Messages
- **New messages in the notch**, from the chat apps you connect in **Settings › Messages** (WhatsApp, for now). Off until you connect one.
- **A moment like the iPhone's**: the island opens for 5 seconds with who wrote and a line or two (or "Voice message · 0:12", "Photo"), then shows the sender in the closed notch for a while, until you read it in the app. Click to see the whole message.
- **A Messages tab** with your recent conversations, unread counts and muted chats; a click opens the conversation in its app.
- **Quiet when it should be**: muted and archived chats and groups as you choose, nothing in a Focus (with Stay quiet in Focus), and no message text while the screen is shared.

### Everything else
- **Calls** (FaceTime, Zoom, Teams, Discord, Slack and more), which app uses the microphone, and whether the camera is on.
- **AirPods battery** for left, right and case; your Mac's charge and time left.
- **Quick timers**, your next meetings with a join button, and a heads-up 10 minutes before.
- **Two things at once**: while music plays, an agent or a timer shares the notch with the waveform.

### Everyday
- **Opens on hover or click**, closes when you move away.
- **On the notch**, on any display you pick in **Settings › Island**, or anywhere you like: click the pin in the open island, point, and press ⌘.
- **Your tab order**, a global shortcut, Open at login, a menu bar panel, and Liquid Glass on macOS 26.
- **`liveisland://` links** for Shortcuts, Raycast or a terminal (see [Links](#links)).
- **Software Update** in one click, from **Settings › Software Update**.

<br />

## See it in action

<table>
  <tr>
    <td colspan="2" valign="top" align="center">
      <img src="demo/island-closed.png" alt="The closed island around the notch: the Claude Code mark and a raised hand on the left for a session that needs you, and the waveform of the music playing on the right" width="330" />
      <br /><b>Closed.</b> The notch with an agent that needs you, sharing it with the music.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="demo/island-agents.png" alt="The Agents tab: three sessions, mobile-app waiting for permission to run npm run test, storefront and api working, and a panel with rings for the Claude Code and Codex 5-hour and weekly limits and $18.75 spent today" width="100%" />
      <br /><b>Agents.</b> Who's working, who needs you, and how much is left.
    </td>
    <td width="50%" valign="top">
      <img src="demo/island-accounts-codex.png" alt="The Accounts tab on Codex: ccswap with Auto on, the Personal Pro account in use and the Studio Plus account with a Switch button and a star" width="100%" />
      <br /><b>Accounts.</b> The same list for Codex, with ccswap.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="demo/island-media.png" alt="The Media tab: a grey placeholder cover, the track Placeholder Song by Sample Artist, a scrubber, playback controls, the Sing With Me card, volume on AirPods Pro, and two recently played tracks" width="100%" />
      <br /><b>Media.</b> Any player, a real waveform, and Sing With Me's card.
    </td>
    <td width="50%" valign="top">
      <img src="demo/island-activity.png" alt="The Activity tab: a timer at 17:58, a design review in 40 minutes, the battery at 82%, AirPods Pro at 90%, 85% and 60%, and the microphone and camera off" width="100%" />
      <br /><b>Activity.</b> Timers, calendar, battery and devices.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="demo/welcome.png" alt="The first launch's welcome in the open island: LiveIsland is running, how to open it, a choice between Claude Code, Codex and Both, and the buttons Got it, Set up account switching and Settings" width="100%" />
      <br /><b>Welcome.</b> The first launch asks which agents you use.
    </td>
    <td width="50%" valign="top">
      <img src="demo/sing-with-me.png" alt="Sing With Me's lyrics card: the track name, three lines of sample lyrics with the current one in white, and the tuning and close buttons" width="100%" />
      <br /><b>Sing With Me.</b> The words of the song, in time with it.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="demo/settings-accounts-dark.png" />
        <source media="(prefers-color-scheme: light)" srcset="demo/settings-accounts-light.png" />
        <img src="demo/settings-accounts-dark.png" alt="Settings › Accounts on Claude Code: claude-swap 0.29.0 with Auto on, three account cards with their 5-hour and weekly use, In use on Personal and Switch on the others, and a card to add an account" width="100%" />
      </picture>
      <br /><b>Settings › Accounts.</b> A card per account, its limits, and Switch.
    </td>
    <td width="50%" valign="top">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="demo/settings-agents-dark.png" />
        <source media="(prefers-color-scheme: light)" srcset="demo/settings-agents-light.png" />
        <img src="demo/settings-agents-dark.png" alt="Settings › AI Agents: the agents you use set to Both, sound, notification and Focus options, and shortcuts to the Claude Code and Codex accounts" width="100%" />
      </picture>
      <br /><b>Settings › AI Agents.</b> Claude Code, Codex or both, and how they tell you things.
      <br /><br />
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="demo/menu-bar-dark.png" />
        <source media="(prefers-color-scheme: light)" srcset="demo/menu-bar-light.png" />
        <img src="demo/menu-bar-dark.png" alt="The menu bar panel: two agents working and Spotify playing, a mini player, the account in use with a Switch menu, six quick toggles, a running timer, and Open the island" width="60%" />
      </picture>
      <br /><b>Menu bar.</b> The player, the account in use, quick toggles and timers.
    </td>
  </tr>
  <tr>
    <td colspan="2" valign="top">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="demo/settings-island-dark.png" />
        <source media="(prefers-color-scheme: light)" srcset="demo/settings-island-light.png" />
        <img src="demo/settings-island-dark.png" alt="Settings › Island: a preview of the closed island, what it shows, the tab order, and which display it lives on" width="60%" />
      </picture>
      <br /><b>Settings › Island.</b> What the island shows, its tabs, and where it lives.
    </td>
  </tr>
</table>

<sub>Screenshots are rendered from LiveIsland's own views with sample data: made-up accounts, sessions and a placeholder track. Liquid Glass is drawn flat in them.</sub>

<br />

## Install

macOS 14 or later, Apple silicon and Intel. One command downloads LiveIsland, puts it in `~/Applications` and opens it:

```bash
curl -fL https://github.com/YassineBenZriouil/LiveIsland/releases/latest/download/LiveIsland.zip -o /tmp/LiveIsland.zip \
  && mkdir -p ~/Applications && ditto -xk /tmp/LiveIsland.zip ~/Applications && open ~/Applications/LiveIsland.app
```

To check the download first, compare it with the release's checksum:

```bash
cd /tmp && curl -fLO https://github.com/YassineBenZriouil/LiveIsland/releases/latest/download/LiveIsland.zip.sha256 \
  && shasum -a 256 -c LiveIsland.zip.sha256
```

LiveIsland isn't notarized by Apple yet. Installed with the command above, it opens right away. From a browser download, unzip it, move it to Applications, open it once, then click **Open Anyway** in **System Settings › Privacy & Security**. After that, new versions install from **Settings › Software Update**.

LiveIsland has no Dock icon. On first launch the island opens once and asks which agents you use; after that, point at the notch, or use the icon in the menu bar.

Or get it from the **[website](https://liveisland.benzriouil.com)**.

### Set up switching

| 1. Install the switcher | 2. Add your accounts | 3. Turn on Auto |
|---|---|---|
| **Settings › Accounts**, pick **Claude Code** or **Codex**, click **Install and set up** | Type a name, click **Sign in…**. The tool's own sign-in opens; the account in use stays as it is | **Auto on**. It switches before the account in use runs out |

<br />

## How switching works

LiveIsland doesn't switch accounts itself. It runs two open-source tools that do: claude-swap for Claude Code and ccswap for Codex. They hold the logins; LiveIsland installs them, keeps them running, and shows everything they do. It never reads a login.

**Settings › Accounts** has a **Claude Code | Codex** switch (only the agents you use). The card at the top shows the tool, its version, the account in use, the last switch and **Auto**. Below it, three tabs:

- **Accounts**: one card per account with a bar and reset time for each limit it has: 5 hours (plans without that limit don't show it), the week, and a model's own week. A star on **Switch** marks the one with the most room. The last card adds an account.
- **Automatic**: the switch, what the last check found, and the tool's own settings. Changing one here is the same as `cswap config set`. claude-swap has a switch point for the 5-hour and the weekly limit, a wait between switches, and a choice between the most room or the soonest weekly reset. ccswap has its switch point, how often it checks, and the wait.
- **Console**: every command LiveIsland ran, with its output and exit code, and every switch, refusal and restart as it happens. Type any other command below it; it runs directly, never through a shell.

The island's **Accounts** tab has the same list, with each tool's **Auto** button and a shortcut to its console.

**Claude Code.** Install runs `uv tool install claude-swap` (with pipx or Homebrew's uv as a fallback). **Sign in…** opens Claude Code's own `claude auth login` in a folder of its own under `~/.claude-accounts`, then adds it with `cswap add`. While Auto is on, LiveIsland runs `cswap auto --json`, restarts it if it stops, and shows each switch in the notch. Running sessions follow a switch within about 30 seconds. Don't sign those folders out later: claude-swap holds the same logins, and signing out cancels them.

**Codex.** ccswap is a fork of claude-swap that adds Codex, and it installs next to claude-swap without changing it. LiveIsland runs only its Codex commands, with its data in LiveIsland's own folder, so claude-swap's accounts and settings stay as they are. **Sign in…** opens `codex login` in a temporary folder, adds the account, then deletes the folder. Codex reads its login when it starts, so restart a running session (`codex resume`) after a switch. Avoid `codex logout` on an account ccswap holds.

### Claude Code's limits

Claude Code shares its limit percentages (the week, and 5 hours on plans that have that limit) only with its status line. In **Settings › AI Agents**, click **Add to my status line**. LiveIsland adds three lines to your status line script, after it reads its input, and keeps a copy of the original next to it (`*.liveisland-backup`). The lines save the percentages to `~/.claude/liveisland-limits.json`, which the island reads. To add them yourself, copy them from `Sources/LiveIsland/Support/ClaudeStatusLine.swift`. Without them, the island still counts Claude Code's tokens from its transcripts.

> [!NOTE]
> Neither Anthropic nor OpenAI says whether switching your own accounts automatically is allowed. Anthropic's Consumer Terms forbid "bypassing any of our systems or protective measures", and Claude Code's limits assume "ordinary, individual usage". Auto stays off until you turn it on, and accounts that bill an API key stay out of rotation.

<br />

## Privacy

- **No analytics, no accounts.** Transcripts, calendar events and everything else stay on your Mac.
- **No logins.** claude-swap keeps the Claude logins in your Keychain, and ccswap keeps the Codex logins as private files in LiveIsland's folder. LiveIsland only shows what they say, and keeps the console in memory.
- **The waveform only listens.** It measures the sound in memory, only while music plays and the bars are on screen, and never changes, records or keeps it.
- **Few network requests.** LiveIsland downloads Spotify's cover art and checks for a new version once a day, which you can turn off. claude-swap and ccswap ask Anthropic and OpenAI for each account's use, as they do on their own.
- **Sing With Me is the one feature that talks to a third party.** It's off until you turn it on. Then, to find lyrics, it sends [LRCLIB](https://lrclib.net) the song's title, artist, album and length (nothing else, and no identifier of you or your Mac), only while a song plays and you're looking at the Media tab or the lyrics. Each answer is kept in `~/Library/Application Support/LiveIsland/lyrics`, so a song is asked for once.
- **Hide details while sharing.** Titles, project names and emails blur while the screen looks shared or recorded, or all the time if you ask.
- **Messages are read, never stored.** Only once you connect WhatsApp in **Settings › Messages**, LiveIsland reads the WhatsApp app's own database on your Mac, read-only. Message text and names stay in memory: they're never saved, logged or sent anywhere, and LiveIsland never writes to WhatsApp or opens it unless you click Open in WhatsApp. Disconnect it and LiveIsland stops looking.

macOS asks for **Calendar**, **Bluetooth** (AirPods), **Automation** (Spotify, Music, and Terminal or iTerm2 when you jump to a session) and **System audio recording** (the waveform). Messages from WhatsApp need **Full Disk Access**, which macOS never asks for: you turn it on in System Settings › Privacy & Security, and Settings › Messages has the button. Everything works without them; that feature just stays empty.

<br />

## Getting started

Build LiveIsland from source.

### Prerequisites

- macOS 14 or later
- Xcode Command Line Tools: `xcode-select --install`
- CMake, for the bundled now-playing adapter: `brew install cmake`

### Set up

```bash
git clone https://github.com/YassineBenZriouil/LiveIsland.git
cd LiveIsland
```

There are no package dependencies and no configuration.

### Build

```bash
INSTALL=0 ./scripts/BUILD.sh   # builds build/LiveIsland.app only
./scripts/BUILD.sh             # builds, then replaces the copy in /Applications (or ~/Applications) and reopens it
UNIVERSAL=1 ./scripts/BUILD.sh # adds Intel
```

`BUILD.sh` quits a running LiveIsland before it replaces it. Each ad-hoc signed build may ask for Calendar, Bluetooth, Automation and system audio recording again.

### Run

```bash
open build/LiveIsland.app
open "liveisland://open"       # open the island without the mouse
```

### Check

```bash
swift build                    # quick compile check
./scripts/TEST.sh              # all tests (Swift Testing)
./scripts/TEST.sh --filter DisplayChoiceTests
```

### Release

```bash
./scripts/RELEASE.sh           # dist/LiveIsland.zip (Apple silicon and Intel) and dist/LiveIsland.zip.sha256
```

Bump `CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist` first, then attach both files to a GitHub release under exactly those names: the install command and Software Update look for them.

<br />

## Architecture

A SwiftPM package with three targets: `LiveIslandCore` (parsers and decisions with no UI or system access, the only tested code), the `LiveIsland` app on top of it, and `LiveIslandCoreTests`. All of the app's state lives in one `IslandModel`; what the closed notch shows comes from `IslandModel.activities` and `IslandActivity.mostImportant`, whose priorities are in Core so they're tested. The island is a fixed transparent panel above the menu bar that never takes focus; the island's shape animates inside it.

| What | Where it comes from |
|---|---|
| Now playing | MediaRemote through the bundled mediaremote-adapter, run inside `/usr/bin/perl` since macOS 15.4 allows only Apple-signed readers; Spotify and Music via their notifications and AppleScript, never scripting an app that isn't running |
| Agents | `~/.claude/projects` and `~/.codex/sessions`, watched with FSEvents. Transcripts can be gigabytes, so only new bytes are read |
| Accounts | `cswap list --json`, `cswap auto --json`, `ccswap codex list`, `usage` and `auto --json`, each run directly, never through a shell |
| Mic, camera, calls | Core Audio's process list and CoreMediaIO: only *whether* they're in use |
| Waveform | A read-only Core Audio process tap, drawn by Core Animation 30 times a second |
| Battery, AirPods, calendar | IOKit, IOBluetooth and EventKit (read only) |
| Messages | Only for a connected service. WhatsApp: its Mac app's `ChatStorage.sqlite`, opened read-only (SQLite, `mode=ro`, `query_only`) when FSEvents says it changed; never polled |
| Updates | The latest release, which must match its SHA-256, be LiveIsland at the promised version, and pass `codesign --verify` |

Measured on an M4 Pro with Claude Code and Codex running and Spotify playing: under 1% of one core with the island closed, about 9% while it's open, and about 3 s once (in the background) to read 460 transcripts totalling 2 GB.

### Project structure

```
LiveIsland/
├── Package.swift
├── Sources/
│   ├── LiveIslandCore/     # transcripts, usage ledgers, limits, accounts, switcher output, priorities, lyrics, links, messages
│   └── LiveIsland/
│       ├── App/            # IslandModel (all state and settings), app entry, liveisland:// links
│       ├── Island/         # the panel, closed and open island, Accounts and Messages tabs, waveform, YBZ tokens, welcome
│       ├── Providers/      # now playing, volume, audio tap, agent sessions, system, calendar, message sources (WhatsApp)
│       ├── Accounts/       # claude-swap and ccswap controllers, the accounts monitor
│       ├── Lyrics/         # Sing With Me: provider, window, lyrics view, card
│       ├── Settings/       # Settings window, Accounts and Messages pages, diagnostics, menu bar panel
│       └── Support/        # processes, updater, hot key, status line, notifications
├── Tests/LiveIslandCoreTests/
├── Resources/              # Info.plist, entitlements, AppIcon.icns
├── scripts/                # BUILD.sh, TEST.sh, RELEASE.sh, MAKE-ICON.sh
├── ThirdParty/             # mediaremote-adapter (BSD-3-Clause)
└── demo/                   # README images and the icon
```

<br />

## Links

| Link | Does |
|---|---|
| `liveisland://open` · `close` | Open or close the island; `open/media`, `agents`, `activity`, `accounts`, `accounts/codex` pick a page |
| `liveisland://settings/accounts/codex/console` | Open Settings on a page: `general`, `island`, `media`, `agents`, `accounts` (then `claude` or `codex`, and `automatic` or `console`), `updates`, `about` |
| `liveisland://timer/5` | Start a 5-minute timer |
| `liveisland://switch/best` · `switch/codex/best` | Switch to the account with the most room |
| `liveisland://lyrics` · `lyrics/open` · `lyrics/close` | Show or hide Sing With Me's lyrics (while it's off, it asks first) |
| `liveisland://move` · `move/top` | Move the island: it follows the pointer until you press ⌘; or put it back on the top edge |
| `liveisland://update` · `update/install` | Check for a new version and open Software Update |

Links about an agent you turned off do nothing, or show the agent you use instead.

<br />

## Tech stack

- **Swift** with **SwiftUI** and **AppKit**, built with **SwiftPM** (tools 5.10), no package dependencies
- **Liquid Glass** on macOS 26, with a material fallback down to macOS 14
- **Core Audio** and **Core Animation** for the waveform; **CoreMediaIO**, **IOKit**, **IOBluetooth**, **EventKit**
- **FSEvents** for agent transcripts
- **Swift Testing** for `LiveIslandCore`
- **YBZ Design System** for the interface

<br />

## Credits

Now playing uses mediaremote-adapter by ungive (BSD-3-Clause), vendored in `ThirdParty/`. Account switching is claude-swap by realiti4 (MIT) and ccswap by errhythm (MIT), each installed separately. Lyrics come from [LRCLIB](https://lrclib.net). Claude Code, Codex, Spotify and the other apps named here belong to their owners; LiveIsland isn't affiliated with them.

<br />

## License

MIT, © 2026 Yassine Ben Zriouil. See [LICENSE](LICENSE).

<br />

## Author

Made by **Yassine Ben Zriouil**: [yassine.benzriouil.com](https://yassine.benzriouil.com) · [GitHub @YassineBenZriouil](https://github.com/YassineBenZriouil)

---

<div align="center"><sub>Made with care by <a href="https://yassine.benzriouil.com">YBZ</a>.</sub></div>
