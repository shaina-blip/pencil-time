# Pencil Time for iPhone

A stopwatch and journal for paper puzzles. You solve in your book; the app times the solve, lets you rate how hard it felt, and shows your patterns over time.

Native SwiftUI. Everything stays on the phone: no account, no network, no analytics, works fully offline.

- **Timer** – opens straight to the timer, remembers your last puzzle type (Murdoku, Sudoku, Crossword, Logic Grid, Word Search, plus your own). One big Start / Pause / Resume button, plus Finish. The time is worked out from saved timestamps, so it stays right through screen lock, backgrounding, or the app being closed.
- **Save** – optional one-tap difficulty (1 Breezy … 5 Brutal), optional book / puzzle # and note. Reset asks first and never touches the journal.
- **Next puzzle** – after saving “Color Murdoku #12”, one tap starts timing “Color Murdoku #13”. If there’s no clear number, it isn’t offered.
- **Journal** – newest first, filter by type, tap to correct, swipe to delete (with confirmation). Export CSV via the share sheet; import a Pencil Time CSV with a preview first. Duplicates are skipped and unrated solves stay unrated.
- **Patterns** – solves, median, fastest, a chart of recent times and a plain-language trend, filtered by type *and* felt difficulty. No trend is claimed until there are at least 6 matching solves.

![Timer, Next puzzle, Journal and Patterns on an iPhone simulator](docs/screenshots.jpg)

Requires **iOS 17** or later (iPhone). Built with **Xcode 16** or later.

## Try it on your iPhone (shortest path)

You need a Mac with Xcode (free from the Mac App Store) and a USB cable.

1. Open `PencilTime.xcodeproj` in Xcode.
2. Click the **PencilTime** project → **PencilTime** target → **Signing & Capabilities**. Under **Team**, choose **Add an Account…** and sign in with your Apple ID, then pick your “(Personal Team)”.
   - If Xcode says the bundle identifier is unavailable, change `com.penciltime.PencilTime` to something unique, e.g. `com.yourname.penciltime`.
3. Plug in your iPhone, unlock it, and tap **Trust**. Pick your iPhone from the device menu at the top of Xcode.
4. On the iPhone: **Settings → Privacy & Security → Developer Mode → On** (it restarts).
5. Press **Run** (▶) in Xcode. The first time, the iPhone may ask you to trust the developer: **Settings → General → VPN & Device Management** → your Apple ID → **Trust**.

With a free Apple ID the app keeps working for 7 days; press Run again to refresh it. To keep it permanently and install without a cable, join the Apple Developer Program ($99/year) and use TestFlight (see below).

## Simulator

Open the project, pick any iPhone simulator, press Run.

Tests live in the `PencilTimeCore` package: open `PencilTimeCore/Package.swift` in Xcode and press ⌘U, or from Terminal:

```sh
swift test --package-path PencilTimeCore
```

## Moving your existing solves over

In the Pencil Time website (https://shaina-blip.github.io/pencil-time/), use **Export CSV**. Send the file to your iPhone (AirDrop, Files, email). In the app: **Journal → Import Pencil Time CSV…**, check the preview, tap **Import**. Re-importing the same file adds nothing.

## How it’s built

```
PencilTime.xcodeproj      Xcode project (app target + shared scheme)
PencilTime/               SwiftUI app: screens, theme, icon
PencilTimeCore/           All timer/journal/CSV/stats rules, no UI. Unit-tested.
docs/                     The original web prototype, live on GitHub Pages (plus screenshots)
reference/                The original build brief
.github/workflows/ios.yml Builds and tests on a GitHub Mac on every push
```

- Timer logic lives in `SolveEngine` with an injectable clock (`ManualTimeSource` in tests). The active solve stores banked seconds plus a “running since” timestamp, saved on every change; elapsed time is always computed, never counted.
- Data is one JSON file in the app’s Application Support folder. If it ever can’t be read, it’s kept as a backup rather than overwritten.
- CSV format matches the website’s export exactly (same columns, quoting and formula guard).

## TestFlight (later)

1. Join the Apple Developer Program, then in Xcode set your paid team under Signing.
2. Create the app in App Store Connect with the same bundle ID.
3. **Product → Archive → Distribute App → TestFlight & App Store**.
4. Install the TestFlight app on your iPhone and accept the invite.

The project already declares it uses no non-exempt encryption, so there’s no export-compliance question per build.
