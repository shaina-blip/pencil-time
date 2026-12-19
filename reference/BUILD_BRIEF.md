# Pencil Time: native iPhone build brief

I want to turn my paper-puzzle stopwatch and journal into a real iPhone app. I solve the puzzle in my book; the app is just there to time the solve, let me rate how hard it felt, and show me patterns over time.

## Start here

Read this brief, then inspect and run the working prototype in `prototype/`. The HTML/CSS/JS are a reference for the flow and look, not a request to wrap the website in a WebView. Build a native SwiftUI app. Default to on-device persistence, no account, and full offline use. Pick an iOS deployment target supported by the installed Xcode and document it. Aim for an Xcode-buildable MVP first, with TestFlight as a later step after I can try it.

## The MVP

1. **Timer.** Open straight to the timer. Remember the last puzzle type. Offer Murdoku, Sudoku, Crossword, Logic Grid and Word Search, plus custom types. One big Start button; Pause, Resume and Finish as appropriate. The puzzle type stays fixed during a solve. The display may stop updating off-screen, but the timer must recover the correct elapsed time after screen lock, backgrounding or relaunch. Persist the active session and derive elapsed time from timestamps and accumulated active time, not a ticking counter. Paused time does not count.
2. **Finish and save.** Show the elapsed time and an optional one-tap difficulty rating: 1 Breezy, 2 Easy, 3 Some thinking, 4 Tricky, 5 Brutal. Keep elapsed time and felt difficulty independent. Book/puzzle number and notes are optional. Use separate book and puzzle number fields if that makes the flow cleaner, but keep starting and saving frictionless. Reset to zero only after a clear confirmation; reset discards only the unsaved solve and never touches the journal.
3. **Next puzzle.** After saving “Color Murdoku #12,” one tap starts the timer for “Color Murdoku #13.” Carry over the book and puzzle type, not the rating or note. If there’s no unambiguous number, don’t invent one. Keep a regular Start button for a different puzzle.
4. **Journal.** Newest first, filter by puzzle type, show date, elapsed time, rating, book/number and notes. Let me correct an entry or delete it with confirmation. Include CSV export through the iOS share sheet and an explicit, previewed import of existing Pencil Time CSVs. Don’t assume the app can read Safari’s saved data. Preserve unrated entries as unrated, and avoid duplicate imports.
5. **Patterns.** Show solve count, median, fastest and a recent trend. Let me filter by type and felt difficulty so I can compare tricky Murdokus with other tricky Murdokus, not with easy crosswords. Show sample sizes; don’t call it improvement from one or two solves. Use accessible charts with a readable text summary.

## Look and feel

A paper puzzle journal, not a stopwatch for workouts. Lavender graph paper, bright yellow pencil sticker, deep plum accents, bold serif titles and a big time display. Preserve Timer / Journal / Patterns. Use large controls that work one-handed, support Dynamic Type and VoiceOver, and respect Reduce Motion. No streak pressure, paywall, social feed, puzzle generator, required account or third-party analytics for v1.

## Build and verify

Keep timer logic separate from the UI and test it with an injectable clock. Test start/pause/resume, lock/background/relaunch recovery, reset and cancellation, optional ratings, repeated Next puzzle (#12 → #13 → #14), import/export and duplicate handling, and journal/stats persistence. Build and run the app on an iPhone simulator if available; report what was and was not verified. Include a README with build/run steps and the shortest path to try it on my iPhone. If this machine lacks Xcode, still leave a self-contained project and tests, and be explicit about what requires a Mac. Don’t publish or change the existing prototype.

