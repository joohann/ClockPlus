# Clock Plus

A small native macOS menu bar app for your other time zones. Click the clock for their times. Clock Plus can show its own clock, like the macOS one (`Sat 21 Nov 21:45:03`), or open from a click on the time of the macOS clock. No Dock icon; everything else is in a settings window.

## Features

- **Menu bar clock** with fixed-width digits, so the text never shifts. It ticks exactly on the second (or the minute with seconds off) and keeps running while a menu is open.
- **Time zones** in a native menu: city and time, right-aligned. Hover a city for the full date, the IANA zone, its abbreviation and UTC offset, and the difference with your local time.
- **Tomorrow and yesterday** next to a city that is already a day ahead or still a day behind (Settings › General).
- **Add Time Zone** panel: search all IANA zones plus well-known cities and aliases ("New York", "NYC", "Bali", "Bombay"), regardless of case or accents. Enter adds, Esc cancels.
- **Order, rename, remove** in Settings › Time Zones: drag to reorder, double-click to rename. Zones are stored by IANA id, so daylight saving time is always right.
- **First-run setup**: language, time zones, and how to open Clock Plus.
- **Settings window** with General, Time Zones and Updates; also opened by ⌥-clicking the time, by clicking the Clock Plus icon, or by opening Clock Plus again from Spotlight or Applications.
- **11 languages**, switched in the app without a restart.
- **Updates** through [Sparkle](https://sparkle-project.org), checked automatically.
- Light and dark follow the system.

## Requirements

macOS 13 or later, Apple silicon or Intel.

## Using it

The menu:

```
Jakarta                  03:45
New York                 15:45
──────────────────────────────
Settings…
──────────────────────────────
Quit Clock Plus
```

Settings… opens the settings window: General (how to open Clock Plus, clock format, language, open at login, quit), Time Zones (order, rename, add, remove) and Updates.

An app cannot place itself to the right of the macOS clock or take it over. Two ways to use Clock Plus:

- **Its own clock** (default): Clock Plus shows the date and time. Hold ⌘ and drag it next to Control Centre once; macOS remembers the spot.
- **Open via System Clock** (Settings): keep the macOS clock and click its *time* to open Clock Plus. A click on the *date* still opens Notification Center. Clock Plus then shows a small clock-with-plus icon as a fallback. This works with a nearly invisible window over the time of the macOS clock, on every screen, left out of full-screen apps and of a menu bar that hides itself. macOS does not tell apps where its clock is, so Clock Plus works it out from the clock's own settings; if the area is off on your Mac, see the click area settings below.

**Hidden Bar.** Hidden Bar (a menu bar manager) catches clicks on the macOS clock while its bar is collapsed: it expands, repeats the click and comes to the front, which closes an ordinary menu. When Hidden Bar runs, Clock Plus shows its menu in a panel that stays open (default), or opens the ordinary menu once Hidden Bar is done (Settings › General › Hidden Bar). Clicks posted by another app never open anything.

## Settings storage

Everything you set in the app is stored in the app's user defaults (domain: the bundle id from `config.json`). Zones are kept in menu order, by IANA id, with an optional custom name. Two settings have no switch in the app; they help when the click area over the macOS clock is off. Quit Clock Plus, then:

```bash
defaults write <bundleId> showClickArea -bool true      # tints the click area red
defaults write <bundleId> systemClockInset -float 20    # points between the time and the screen edge
```

A wrong value falls back to its default; an unknown time zone is skipped and logged.

Logs: `log stream --predicate 'subsystem == "<bundleId>"'`.

## Languages

English (source) and Nederlands are written by hand. The others are machine-assisted translations and **still to be reviewed by a native speaker**:

| Language | File | Status |
|---|---|---|
| English | `en.json` | source |
| Nederlands | `nl.json` | reviewed |
| 中文 | `zh.json` | to be reviewed by a native speaker |
| हिन्दी | `hi.json` | to be reviewed by a native speaker |
| Español | `es.json` | to be reviewed by a native speaker |
| العربية | `ar.json` | to be reviewed by a native speaker |
| Français | `fr.json` | to be reviewed by a native speaker |
| বাংলা | `bn.json` | to be reviewed by a native speaker |
| Português | `pt.json` | to be reviewed by a native speaker |
| Русский | `ru.json` | to be reviewed by a native speaker |
| Bahasa Indonesia | `id.json` | to be reviewed by a native speaker |

Adding a language is adding one file, no code change:

```bash
scripts/i18n.sh new de      # creates Resources/lang/de.json with every key empty
scripts/i18n.sh             # lists missing and empty keys per language
scripts/i18n.sh fill de     # adds only keys that are new in en.json, empty
```

Set `"_name"` to the language's own name (`"Deutsch"`); that is what the Language menu shows. Empty keys fall back to English. `{name}` placeholders stay as they are. The `.one`/`.other` keys are for 1 hour versus more; languages with more plural forms should pick wording that works for both. Day and month names in the menu bar come from macOS for the chosen language.

## Building

```bash
scripts/build.sh            # build/Clock Plus.app (universal: Apple silicon + Intel)
scripts/build.sh install    # also copies it to /Applications and launches it
```

Needs the Xcode Command Line Tools. `config.json` is the only place for the name, executable, bundle id, version, repository, signing and update settings; the build writes them into `Info.plist` and derives `.env` from it. Sparkle is downloaded once (pinned version, checked against its SHA-256) into `build/vendor`.

## Releasing

One-time setup:

1. **Sparkle key.** Set `update.keyAccount` in `config.json` (for example the bundle id), then run `scripts/sparkle-key.sh`. It creates the EdDSA key pair in your login Keychain and prints the public key; put that in `update.publicKey`. Back up the private key: without it, installed apps can no longer be updated.
2. **Signing.** `signing.identity` is `-` (ad hoc) by default. For a stable signature without an Apple Developer ID, choose a name there and run `scripts/signing-identity.sh` once. With a Developer ID, put its full name there (`Developer ID Application: …`) and a `notarytool` keychain profile in `signing.notaryProfile` (`xcrun notarytool store-credentials`); the release is then notarised and stapled.
3. **GitHub.** Set `repository` (`owner/name`) and log in with `gh auth login`.

Each release:

1. Raise `version` in `config.json` and add a `## <version>` section to `CHANGELOG.md`.
2. Commit on `main`.
3. Run `scripts/release.sh`. It builds and signs the app, notarises it when set up, makes `build/ClockPlus-<version>.dmg`, writes and signs `appcast.xml`, and asks before publishing. Then it creates the GitHub release `v<version>` with the DMG and the changelog section, and commits and pushes `appcast.xml`.

Installed apps read the appcast from `https://raw.githubusercontent.com/<repository>/main/appcast.xml` and only accept updates signed with the key. `scripts/package.sh` alone makes the DMG and appcast without publishing.

## Project layout

```
config.json          name, bundle id, version, repository, signing, updates
Resources/lang/      one flat JSON file per language
Resources/cities.json  well-known cities and aliases for the search
Sources/             the app (AppKit)
scripts/             build, package, release, i18n, keys, signing
```

## License

MIT, see [LICENSE](LICENSE).
