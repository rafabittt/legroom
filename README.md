<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="Legroom icon">
</p>

<h1 align="center">Legroom</h1>

<p align="center">
  A free, open-source Mac cleaner and storage manager — a free alternative to CleanMyMac.<br>
  Free up disk space on your Mac: see where it went, clean caches safely and uninstall apps completely. Everything goes to the Trash, never deleted for good.
</p>

<p align="center">
  <a href="../../releases/latest"><b>Download the latest release</b></a> ·
  <a href="https://rafabittt.github.io/legroom/">Website</a> ·
  <a href="https://rafabittt.github.io/legroom/pt/">Em português</a> ·
  macOS 14 Sonoma or later · Apple silicon and Intel · English and Brazilian Portuguese
</p>

<p align="center">
  <a href="../../releases/latest"><img src="https://img.shields.io/github/v/release/rafabittt/legroom?label=release" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/rafabittt/legroom" alt="MIT license"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-blue" alt="macOS 14 or later">
  <img src="https://img.shields.io/badge/Swift-SwiftUI-orange" alt="Swift and SwiftUI">
</p>

<p align="center">
  <img src="docs/screenshots/overview.png" width="860" alt="Legroom Overview screen: disk health, memory, CPU, network and space freed">
</p>

## Why

Most Mac "cleaners" are subscriptions wrapped in scare tactics: red warnings, a "junk" score, a big button that deletes things you never looked at. Legroom is the opposite:

- **Nothing runs on its own.** Every scan starts when you ask for it. The main scan even needs a press-and-hold.
- **Nothing is deleted permanently.** Every removal goes to the Trash, so you can put it back. Legroom never empties the Trash.
- **Everything is explained.** Each item shows its full path, size on disk, logical size, dates and, for well-known folders, what it is and whether it's safe to remove.
- **No accounts, no telemetry, no subscription.** Legroom goes online only for the optional speed test, when you click it, and to check for updates (Sparkle; you choose whether it checks automatically).

## A free alternative to CleanMyMac

Looking for a free alternative to CleanMyMac? Legroom brings a disk map, safe cleanup, complete app uninstall, duplicates and large-file finding together in one free, open-source app — no subscription, no account, no telemetry. CleanMyMac is a paid app from MacPaw sold with subscription plans ([MacPaw store](https://macpaw.com/store/cleanmymac), checked December 2026). Legroom focuses on disk space; it is not an antivirus.

Em português: o Legroom é um **limpador de Mac grátis e open source, uma alternativa gratuita ao CleanMyMac**, para liberar espaço no Mac, limpar caches e desinstalar apps por completo, com o app e o [site](https://rafabittt.github.io/legroom/pt/) em português do Brasil.

### How it compares

| | Legroom | Disk-map-only tools |
|---|---|---|
| Treemap of your disk | ✓ | ✓ |
| Cleanup rules you can read ([`cleanup-rules.json`](Lupa/Resources/cleanup-rules.json)) | ✓ | — |
| Complete app uninstall (leftovers found by bundle ID) | ✓ | — |

If you use a disk visualizer like DaisyDisk together with an uninstaller like AppCleaner, Legroom does both jobs in one app, and you can read every cleanup rule it uses.

<sub>CleanMyMac is a trademark of MacPaw; DaisyDisk and AppCleaner belong to their developers. Legroom is an independent project and is not affiliated with any of them. Names are used only to describe what Legroom is an alternative to.</sub>

## Features

| | |
|---|---|
| **Overview** | Disk health at a glance, memory, CPU (with chip, battery and SSD temperatures), network, and how much Legroom has freed so far. **Lock Keyboard** ignores every key press while you clean the keyboard (needs the Accessibility permission; unlocks with a click or after 3 minutes). |
| **Map** | A full scan of a volume or folder as a treemap plus a sortable list. The last scan is saved and reopens instantly, and it also fills in the other tabs. |
| **Cleanup** | Caches, logs, Xcode DerivedData and archives, iOS device support, iPhone backups, Mail downloads and developer tool caches. The rules are plain JSON ([`cleanup-rules.json`](Lupa/Resources/cleanup-rules.json)), each with an explanation. A conservative selection is pre-checked: only safe groups, only items untouched for days, never caches of apps that are open. Not sure? **Select Everything and Ask a Coding Agent…** writes a prompt with each item's path, size, date and what it is, for Claude Code, Codex or another coding agent on your Mac; it checks read-only whether anything matters to your apps, projects or automations, and pasting its answer back only unchecks what it says to keep. Legroom itself sends nothing (your agent may send the prompt, file paths included, to its AI service). |
| **Large & Forgotten** | Files and packages over 50 MB, filterable by size, age and type. |
| **Apps** | Every app with its real size, version and last opened date. **Uninstall** finds what the app left behind — app support data, containers, caches, preferences, logs, launch agents, hidden folders in your home, even the installer DMG in Downloads — and lets you review it before anything moves. |
| **Clutter** | Duplicates confirmed by content (SHA-256), downloads you haven't opened in 90 days, leftover installers and screenshots. |
| **Check-up** | Your Mac's built-in defenses (System Integrity, Gatekeeper, FileVault, firewall, XProtect, security updates), the result of Apple's own background malware checks (XProtect Remediator), and everything that opens on its own, grouped by who signed it. Items worth a look say why (a script, unsigned, a hidden or temporary folder, a name imitating Apple's, added in the last week); leftovers point to programs that no longer exist. Turn an item off (its file goes to the Trash), uninstall the app that owns it, or show it in Finder. It's a transparent look, not an antivirus. |
| **Menu bar & widgets** | A compact Overview in the menu bar, and Desktop / Notification Center widgets in three sizes. |

<p align="center">
  <img src="docs/screenshots/map.png" width="860" alt="Legroom Map: treemap and list of what takes up disk space">
</p>
<p align="center">
  <img src="docs/screenshots/cleanup.png" width="860" alt="Legroom Cleanup: caches, logs and developer leftovers with explanations">
</p>

## Install

1. Download `Legroom-<version>.dmg` from [Releases](../../releases/latest). It's signed with a Developer ID and notarized, so macOS opens it without a warning.
2. Drag Legroom to Applications and open it.
3. Optional but recommended: give Legroom **Full Disk Access** in System Settings › Privacy & Security › Full Disk Access. Without it, macOS hides some folders (Mail, Messages, some app containers) and the scan will be incomplete. Legroom tells you when that happens. On macOS 27.3 and later you can also allow only some folders; Legroom measures everything it can open and marks the rest as No Access.

Updates are delivered with [Sparkle](https://sparkle-project.org): use **Legroom › Check for Updates…**, or let Legroom check automatically (it asks first). Every update is the same notarized DMG published under Releases, signed with the project's update key.

Legroom is distributed outside the Mac App Store on purpose: the App Store requires the sandbox, which would make a full disk scan, the process list and complete uninstalls impossible.

## How it works

- **Scanning.** The disk is walked with `fts(3)` (`FTS_PHYSICAL | FTS_NOCHDIR`), the same way `du` does it. Sizes are **allocated** sizes (`st_blocks × 512`), which is what you actually get back when a file is removed; the logical size (`st_size`) is shown alongside, so sparse files, compression and APFS clones are visible. Hard links count once. A full scan of a 500 GB disk with ~3 million files takes about 2–3 minutes.
- **Saved map.** The last full scan is stored as a compact pre-order binary tree (varints, LZFSE-compressed; ~35 MB for 4 million nodes) in `~/Library/Application Support/Legroom/maps`. Reopening it doesn't touch the disk; items you send to the Trash afterwards are recorded and removed from the saved tree.
- **Uninstall.** Leftovers are matched by the app's bundle identifier (and those of the helpers, extensions and XPC services inside it) and by the app's exact name — never by substring, so uninstalling "Nod" finds `~/.nod-desktop` but not `chronod`. Names and identifiers belonging to other installed apps are excluded, and hidden folders that only match by name are left unchecked, since they're often command-line tools with the same name. Items owned by the system (apps installed by a `.pkg`) are moved by Finder, which asks for your administrator password in its own dialog; Legroom never sees it.
- **Temperatures** are read from the sensors macOS publishes through IOHID (the same approach as tools like [Stats](https://github.com/exelban/stats)). There's no public API for this, so the functions are resolved at runtime; if they're unavailable, the temperature simply isn't shown.
- **Check-up** runs the same tools you could run in Terminal (`csrutil`, `spctl`, `fdesetup`, `socketfilterfw`, `xprotect`), reads XProtect Remediator's results from the unified log, and checks each launch agent's program with the Security framework (`SecStaticCode`: Apple anchor, Developer ID, notarization). No administrator password and no network.
- **Memory** uses `host_statistics64`; **CPU** uses `host_cpu_load_info`; **network** uses `getifaddrs`. Readings run only while the Overview or the menu bar panel is visible.

## Build from source

Requirements: Xcode 16 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`). The Xcode project is generated from [`project.yml`](project.yml); edit that, not the `.xcodeproj`.

```bash
git clone https://github.com/rafabittt/legroom.git
cd legroom
LEGROOM_ADHOC=1 tools/build.sh      # Debug build, signed ad hoc, in build.noindex/
open build.noindex/Build/Products/Debug/Legroom.app
```

Or run `xcodegen generate` and open `Legroom.xcodeproj` in Xcode (set your own team under Signing & Capabilities).

Tests (Swift Testing) cover what may go to the Trash and how macOS tools are run: `xcodebuild test -project Legroom.xcodeproj -scheme Legroom -destination 'platform=macOS'`.

With ad hoc signing the app works fully; only the widget can't read the shared App Group, so it shows disk, memory and CPU but not "freed" totals. `tools/install.sh` builds Release and installs into `/Applications`, and `tools/release.sh` produces a notarized DMG (it needs a Developer ID certificate and notarization credentials; see the comments at the top of the script).

### Project layout

```
Lupa/                  The app (the folder kept the project's working name)
  App/                 Entry point, AppState (state, navigation, actions), App Intents, debug launch flags
  Models/              Volumes, file tree, goals, cleanup rules, clutter, app leftovers, saved map,
                       memory / CPU / network / temperature readings, Check-up, formatting
  Scanner/             FTSScanner: background fts(3) walk with progress and cancellation
  Views/               SwiftUI views: Overview, Map (treemap + list), goal screens, Check-up, sidebar, menu bar, uninstall sheet
  Resources/           Localizable.xcstrings (pt-BR), cleanup-rules.json, App Shortcuts strings
LegroomWidget/         WidgetKit extension (sandboxed; reads shared totals through an App Group)
Tests/                 Swift Testing checks (Trash safety guard, system tool runner)
tools/                 build, install, release and widget snapshot scripts
```

## Translations

English is the development language. Brazilian Portuguese lives in [`Lupa/Resources/Localizable.xcstrings`](Lupa/Resources/Localizable.xcstrings) (and [`LegroomWidget/Localizable.xcstrings`](LegroomWidget/Localizable.xcstrings)). To add a language, open the String Catalogs in Xcode and add a localization — contributions are very welcome.

## Contributing

Issues and pull requests are welcome. A few principles the app sticks to, so PRs fit in:

1. Nothing scans or removes anything without the user asking.
2. Removals go to the Trash. No permanent deletion, no emptying the Trash.
3. Calm, plain language. No fear, no "threats", no fake urgency.
4. One process, no privileged helper, no login items.

## More free apps

Legroom is one of the free, open-source Mac apps at [rafabittt.github.io](https://rafabittt.github.io/).

## License

[MIT](LICENSE) © 2026 Rafael Bittencourt
