import SwiftUI

struct RootView: View {
    @State private var tab: AppTab = {
        // `-startTab journal|patterns` is only used for automated screenshots.
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-startTab"), i + 1 < args.count, let t = AppTab(rawValue: args[i + 1]) { return t }
        return .timer
    }()
    enum AppTab: String, Hashable { case timer, journal, patterns }

    var body: some View {
        TabView(selection: $tab) {
            TimerView()
                .tabItem { Label("Timer", systemImage: "stopwatch") }
                .tag(AppTab.timer)
            JournalView()
                .tabItem { Label("Journal", systemImage: "book.closed") }
                .tag(AppTab.journal)
            PatternsView()
                .tabItem { Label("Patterns", systemImage: "chart.xyaxis.line") }
                .tag(AppTab.patterns)
        }
        .tint(Theme.plum)
        .preferredColorScheme(.light)
    }
}
