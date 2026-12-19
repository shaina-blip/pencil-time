import SwiftUI
import Charts
import PencilTimeCore

struct PatternsView: View {
    @Environment(AppModel.self) private var model
    @State private var type: String? = nil
    @State private var difficulty: DifficultyFilter = .all

    private var stats: PatternStats {
        PatternStats(entries: model.data.entries, type: type, difficulty: difficulty)
    }

    var body: some View {
        let stats = self.stats
        ZStack {
            GraphPaper()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ScreenHeader(eyebrow: "LIKE WITH LIKE", title: "Find your patterns")
                    Card {
                        filters
                        if stats.count == 0 {
                            Text(model.data.entries.isEmpty
                                 ? "Save a solve to see your first stats here."
                                 : "No solves match these filters yet.")
                                .foregroundStyle(Theme.soft)
                        } else {
                            metrics(stats)
                            Text(stats.summary)
                                .font(.body)
                                .foregroundStyle(Theme.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            trendChart(stats)
                            difficultyTable(stats)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Compare").font(.headline).foregroundStyle(Theme.ink)
            ViewThatFits(in: .horizontal) {
                HStack { typeMenu; difficultyMenu }
                VStack(alignment: .leading) { typeMenu; difficultyMenu }
            }
            if type == nil {
                Text("Pick a puzzle type and a difficulty to compare like with like — tricky Murdokus with other tricky Murdokus.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.soft)
            }
        }
    }

    private var typeMenu: some View {
        Picker("Puzzle type", selection: $type) {
            Text("All puzzle types").tag(String?.none)
            ForEach(model.data.types, id: \.self) { Text($0).tag(String?.some($0)) }
        }
        .pickerStyle(.menu)
        .tint(Theme.plum)
        .padding(.horizontal, 4)
        .frame(minHeight: 44)
        .background(Theme.chip, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.chipEdge))
    }

    private var difficultyMenu: some View {
        Picker("Felt difficulty", selection: $difficulty) {
            ForEach(DifficultyFilter.allOptions, id: \.self) { Text($0.label).tag($0) }
        }
        .pickerStyle(.menu)
        .tint(Theme.plum)
        .padding(.horizontal, 4)
        .frame(minHeight: 44)
        .background(Theme.chip, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.chipEdge))
    }

    private func metrics(_ s: PatternStats) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { metricTiles(s) }
            VStack(spacing: 6) { metricTiles(s) }
        }
    }

    @ViewBuilder private func metricTiles(_ s: PatternStats) -> some View {
        metric("\(s.count)", "Solves")
        metric(formatDuration(s.median ?? 0), "Median", spoken: spokenDuration(s.median ?? 0))
        metric(formatDuration(s.fastest ?? 0), "Fastest", spoken: spokenDuration(s.fastest ?? 0))
    }

    private func metric(_ value: String, _ label: String, spoken: String? = nil) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(Theme.ink)
            Text(label).font(.caption).foregroundStyle(Theme.soft)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color(hex: 0xEFE5FE), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(spoken ?? value)")
    }

    @ViewBuilder private func trendChart(_ s: PatternStats) -> some View {
        Text("Recent solve times")
            .font(Theme.title(.title3))
            .foregroundStyle(Theme.ink)
            .accessibilityAddTraits(.isHeader)
        if s.recent.count < 2 {
            Text("Log one more solve to see a chart.").foregroundStyle(Theme.soft)
        } else {
            Chart(s.recent) { p in
                LineMark(x: .value("Solve", p.index), y: .value("Minutes", p.duration / 60))
                    .foregroundStyle(Theme.plum)
                    .lineStyle(StrokeStyle(lineWidth: 3))
                PointMark(x: .value("Solve", p.index), y: .value("Minutes", p.duration / 60))
                    .foregroundStyle(Theme.plum)
                    .accessibilityLabel("Solve \(p.index), \(p.type), \(p.date.formatted(date: .abbreviated, time: .omitted))")
                    .accessibilityValue(spokenDuration(p.duration))
            }
            .chartXAxisLabel("Oldest → newest")
            .chartYAxisLabel("Minutes")
            .chartXAxis(.hidden)
            .frame(height: 190)
            .padding(8)
            .background(Color(hex: 0xF6F0FE), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityLabel("Chart of the last \(s.recent.count) solve times, oldest to newest")
            Text("Last \(s.recent.count) matching solves, oldest to newest.")
                .font(.footnote)
                .foregroundStyle(Theme.soft)
        }
    }

    @ViewBuilder private func difficultyTable(_ s: PatternStats) -> some View {
        Text("By felt difficulty")
            .font(Theme.title(.title3))
            .foregroundStyle(Theme.ink)
            .accessibilityAddTraits(.isHeader)
        if s.byDifficulty.isEmpty {
            Text("Add a difficulty rating when you save to compare how long easy and tricky puzzles take.")
                .foregroundStyle(Theme.soft)
        } else {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                GridRow {
                    Text("Difficulty").bold()
                    Text("Solves").bold().gridColumnAlignment(.trailing)
                    Text("Median").bold().gridColumnAlignment(.trailing)
                }
                .font(.subheadline)
                .foregroundStyle(Theme.soft)
                .accessibilityHidden(true)
                Divider()
                ForEach(s.byDifficulty) { row in
                    GridRow {
                        Text("\(row.difficulty.rawValue) · \(row.difficulty.label)")
                        Text("\(row.count)").monospacedDigit()
                        Text(formatDuration(row.median)).monospacedDigit()
                    }
                    .foregroundStyle(Theme.ink)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(row.difficulty.label): \(row.count) solve\(row.count == 1 ? "" : "s"), median \(spokenDuration(row.median))")
                }
            }
            if s.unratedCount > 0 {
                Text("\(s.unratedCount) unrated solve\(s.unratedCount == 1 ? "" : "s") not shown in this table.")
                    .font(.footnote)
                    .foregroundStyle(Theme.soft)
            }
        }
    }
}
