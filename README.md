<p align="center">
  <img src="Resources/AppIcon.png" width="128" alt="Remind Me icon">
</p>

<h1 align="center">Remind Me</h1>

<p align="center">A small macOS menu bar app that pops up your own reminder message on a repeating timer.</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-blue" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-SwiftUI-orange" alt="SwiftUI">
  <img src="https://img.shields.io/badge/Apple%20Silicon-arm64-lightgrey" alt="arm64">
</p>

---

Write a message (posture, eye breaks, water, a habit you're building), choose how often you want to see it, and Remind Me shows it in a popup on top of your other windows. It sits in the menu bar with no Dock icon.

## Features

- **Custom message**: any text up to 2,000 characters.
- **Interval**: presets of 15m, 30m, 45m, 1h and 1.5h, or any value from 1 minute to 24 hours.
- **Countdown**: a progress ring shows the time left and the clock time of the next reminder.
- **Breaks**: up to 8 daily time windows (lunch, prayer, meetings) during which the countdown freezes. It picks up where it left off when the break ends. Windows that cross midnight are supported.
- **Read lock**: the popup's buttons stay disabled for 0 to 120 seconds (default 10) so you actually read the message before dismissing it. Set it to 0 to turn it off.
- **Snooze**: push the reminder back 5 minutes from the popup.
- **Preview popup**: see the reminder right away.
- **Launch at login**: one switch, using `SMAppService`.
- **Sleep safe**: the countdown compares against wall-clock time, so it stays correct after the Mac wakes.
- **Light and dark mode**.
- Settings are saved in `UserDefaults` and restored on launch. If reminders were running when you quit, they start again.

The menu bar icon shows the state: 🔔 running, 🔕 paused, ☕ on a break.

## Install

1. Download `RemindMe.dmg` from the [latest release](https://github.com/habibjh88/remind-me-mac-app/releases/latest).
2. Open it and drag **RemindMe** into **Applications**.
3. Launch it from Applications. The bell appears in the menu bar.

The app is ad-hoc signed, not notarized, so macOS will block the first launch. To allow it, right-click the app and choose **Open**, or go to **System Settings → Privacy & Security** and click **Open Anyway**. You can also clear the quarantine flag in Terminal:

```bash
xattr -dr com.apple.quarantine /Applications/RemindMe.app
```

Launch at login works best when the app is in `/Applications`.

**Requirements:** macOS 14 Sonoma or later. The release build is for Apple Silicon (arm64). On an Intel Mac, build from source.

## Build from source

You need the Xcode Command Line Tools (`xcode-select --install`). No Xcode project is required.

```bash
git clone https://github.com/habibjh88/remind-me-mac-app.git
cd remind-me-mac-app

./build.sh             # builds build/RemindMe.app
./build.sh --install   # builds, copies to ~/Applications and opens it
./build.sh --dmg       # builds and packages build/RemindMe.dmg
```

`build.sh` compiles `Sources/*.swift` with `swiftc` for your Mac's architecture, copies `Info.plist` and the icon into the bundle, and ad-hoc signs it.

To regenerate the app icon after editing `scripts/MakeIcon.swift`:

```bash
./scripts/make-icon.sh
```

## Project layout

```
Sources/
  RemindMeApp.swift     Menu bar app and SwiftUI interface
  ReminderModel.swift   Timer, breaks, persistence and the reminder popup
  TimePicker.swift      Time picker used for break start and end times
Resources/
  AppIcon.icns          App icon
  AppIcon.png           1024px icon source
scripts/
  MakeIcon.swift        Draws the icon
  make-icon.sh          Builds AppIcon.icns from MakeIcon.swift
  SetFileIcon.swift     Gives the .dmg file the app icon in Finder
Info.plist              Bundle settings (LSUIElement hides the Dock icon)
build.sh                Build, install and DMG script
```

## Privacy

Remind Me makes no network requests and collects nothing. Your message and settings stay on your Mac in `UserDefaults`.
