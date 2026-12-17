import SwiftUI
import SlidyCore

/// Shown after round 5: today's total, each round's result, and when the next puzzle drops.
struct DayCompleteView: View {
    let model: GameModel

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            Text("Today's score")
                .font(Theme.bodyFont(18))
                .foregroundStyle(Theme.textSecondary)
            Text("\(model.totalScore)")
                .font(Theme.titleFont(72))
                .foregroundStyle(LinearGradient(colors: [Theme.tileColors[2], Theme.tileColors[0], Theme.tileColors[6]],
                                                startPoint: .topLeading, endPoint: .bottomTrailing))

            VStack(spacing: 10) {
                ForEach(model.scores, id: \.round) { score in
                    HStack {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Theme.tileColors[(score.round - 1) % Theme.tileColors.count])
                            .frame(width: 14, height: 14)
                        Text("Round \(score.round)")
                            .font(Theme.bodyFont(17))
                        Spacer()
                        Text(score.attempt == 1 ? "Perfect" : "\(score.attempt) attempts")
                            .font(Theme.bodyFont(15, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                        Text("\(score.total)")
                            .font(Theme.bodyFont(17, weight: .bold))
                            .frame(minWidth: 50, alignment: .trailing)
                    }
                    .foregroundStyle(Theme.textPrimary)
                }
            }
            .padding(20)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, 20)

            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text("Next puzzle in \(countdown(from: context.date))")
                    .font(Theme.bodyFont(16))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
        }
        #if DEBUG
        .onLongPressGesture { model.resetToday() }
        #endif
    }

    private func countdown(from now: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let startOfToday = calendar.startOfDay(for: now)
        let next = calendar.date(byAdding: .day, value: 1, to: startOfToday)!
        let seconds = max(0, Int(next.timeIntervalSince(now)))
        return String(format: "%d:%02d:%02d", seconds / 3600, (seconds % 3600) / 60, seconds % 60)
    }
}
