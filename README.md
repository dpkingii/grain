<img src="Grain/Assets.xcassets/AppIcon.appiconset/icon_256.png" alt="Grain app icon" width="96">

# Grain

A study stopwatch that lives in your Mac's menu bar.

Pick a subject, press start, and get back to work. Grain keeps the time and shows where your week went.

<p>
  <img src="Grain/Assets.xcassets/ViewGlass.imageset/ViewGlass@2x.png" alt="Glass view: a 24:30 timer for Algorithms with 1h 36m today" width="240">
  <img src="Grain/Assets.xcassets/ViewClassic.imageset/ViewClassic@2x.png" alt="Classic view: the timer with totals for today, this week and each subject" width="220">
  <img src="Grain/Assets.xcassets/ViewCompact.imageset/ViewCompact@2x.png" alt="Compact view: the timer and its buttons in one row" width="280">
</p>

## Features

- **Start or pause from anywhere** with Control-Option-S, or a shortcut you choose.
- **Pauses when you leave.** Grain stops counting after 5 minutes without input, or when your Mac sleeps or locks. If you were reading, you can add idle time back.
- **Weekly history.** See each week as a chart by subject, and add, edit or delete sessions.
- **Three views:** Glass, Classic and Compact.
- **Private.** No account and no sync. Your sessions stay in a JSON file on your Mac.

## Install

Grain needs macOS 26 or later. There's no download yet, so build it with Xcode 26:

```sh
git clone https://github.com/dpkingii/grain.git
cd grain
xcodebuild -project Grain.xcodeproj -scheme Grain -configuration Release -derivedDataPath build build
cp -R build/Build/Products/Release/Grain.app /Applications/
```

Built with SwiftUI and [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts).

## License

[MIT](LICENSE)
