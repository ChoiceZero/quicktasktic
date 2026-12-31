<div align="center">

<img src="assets/icon.svg" width="88" height="88" alt="">

# Quicktasktic

**Tasks in groups, shown as cards. Fully offline.**

Android · Windows · Linux

[Download](../../releases) · [Features](#features) · [Build from source](#development)

<img src="docs/screenshots/desktop-dark.png" width="820" alt="A group of tasks as cards, with priority tags, links, a location and a progress bar">

</div>

No accounts, no Internet access, no telemetry. Everything lives in one file on your device.

## Features

### Capture fast

- Type and press `Enter`. Paste a list, or use `Shift+Enter`, to add one task per line.
- Paste a link, email or phone number and the card takes its colour and icon: YouTube, music, code, maps, documents, email, phone, web or plain note.
- Tap the settings button beside the input to set a day, link, note, priority and more before adding.
- The three dots on a card edit, snooze or trash the task.

### Describe the work

- Notes with highlighted links; long ones fold to two lines.
- A location that opens in the map.
- Progress from 0 to 100%.
- Priority (low, mid, high) as a tag beside the title, and an *optional* mark.

### Stay organised

- Colour-coded groups, with up to two levels of subgroups, added from the button next to the filter. Drag groups and cards to reorder them.
- **Agenda:** every task with a day, overdue ones first.
- **Search** (`Ctrl+K`) across titles, links, places and notes.
- **Filters** by priority, optional or not, and with a day, link or note.

### Nothing gets lost

Each group has its own sections below the pending tasks. Drag a card into any of them, or back out.

| Section | What it holds |
| --- | --- |
| **Snoozed** | Set aside from the card menu or the editor. Comes back after the default time set in Settings, at a date you choose, or stays until you move it. |
| **Completed** | Finished tasks, ready to unarchive. |
| **Trash** | Deleted tasks. Restore them, or delete them for good after a confirmation; emptied after 1, 7, 30 (default) or 90 days, or never. |

<div align="center">
<img src="docs/screenshots/sections.png" width="820" alt="Snoozed, completed and trash sections under a group">
</div>

## Screenshots

<div align="center">
<img src="docs/screenshots/desktop-light.png" width="410" alt="Light theme">
<img src="docs/screenshots/agenda.png" width="410" alt="Agenda grouped by day">
<br>
<img src="docs/screenshots/mobile.png" width="260" alt="A group on a phone">
<img src="docs/screenshots/mobile-agenda.png" width="260" alt="Agenda on a phone, light theme">
</div>

## Download

Get the latest build from [Releases](../../releases).

| Platform | File |
| --- | --- |
| Android | Signed `.apk` (arm64, armv7, x86_64 or universal) |
| Windows | `.zip` |
| Linux | `.AppImage` (`chmod +x` and run; needs GTK 3) or `.tar.gz`, with `install.sh` |

## Your data

- Stored as `quicktasktic.json` in the app's support folder. The app asks for no Internet permission.
- Export everything, or one group, as a `.json` backup or a `.md` checklist. Importing can add to your data or replace it.
- Back up before going back to an older version: it may drop information added by newer ones.

The interface is available in English and Spanish (it follows your system), with light and dark themes.

## Development

Built with [Flutter](https://flutter.dev); CI uses 3.50.3.

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d linux   # or windows, or an Android device
```

### Android signing

Locally, create `android/key.properties` (ignored by git) with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`. Without it, `--release` signs with the debug key.

In CI, set the repository secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`.

### Workflows

All are manual: *Actions → workflow → Run workflow*. Each one analyzes and tests first, and stops there if that fails.

| Workflow | Does |
| --- | --- |
| `ci.yml` | Builds the three platforms without publishing |
| `release.yml` | Publishes a stable `vX.Y.Z` release from the chosen branch |
| `prerelease.yml` | Publishes `vX.Y.Z-pre.N` |

## License

[MIT](LICENSE) © 2026 Unax Martinez Llorente
