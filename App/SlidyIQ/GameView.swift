import SwiftUI
import SlidyCore

struct GameView: View {
    @State private var model = GameModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            BackgroundView()

            switch model.phase {
            case .loading:
                LoadingView()
                    .transition(.opacity)
            case .dayComplete:
                DayCompleteView(model: model)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            case .playing, .roundSolved, .outOfMoves:
                PlayView(model: model)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: model.phase)
        .preferredColorScheme(.dark)
        .task { await model.loadToday() }
        .onChange(of: scenePhase) { _, newPhase in
            // Picks up the new puzzle if the app was left open past midnight UTC.
            if newPhase == .active { Task { await model.loadToday() } }
        }
    }
}

struct PlayView: View {
    let model: GameModel

    var body: some View {
        VStack(spacing: 18) {
            header
            if let session = model.session {
                roundTitle(session)
                BoardView(grid: session.grid, isEnabled: model.phase == .playing) { move in
                    model.play(move)
                }
                .padding(.horizontal, 14)
                .modifier(ShakeEffect(trigger: model.failCount))
                MovesLeftView(used: session.moves.count, par: session.round.par)
                footer(session)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 8)
        .overlay(alignment: .bottom) { resultCard }
    }

    private var header: some View {
        HStack {
            Text("SlidyIQ")
                .font(Theme.titleFont(28))
                .foregroundStyle(LinearGradient(colors: [Theme.tileColors[0], Theme.tileColors[6], Theme.tileColors[4]],
                                                startPoint: .leading, endPoint: .trailing))
                #if DEBUG
                .onLongPressGesture { model.resetToday() }
                #endif
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text("SCORE")
                    .font(Theme.bodyFont(11, weight: .bold))
                    .foregroundStyle(Theme.textSecondary)
                Text("\(model.totalScore)")
                    .font(Theme.titleFont(24))
                    .foregroundStyle(Theme.textPrimary)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: model.totalScore)
            }
        }
        .padding(.horizontal, 22)
    }

    private func roundTitle(_ session: RoundSession) -> some View {
        VStack(spacing: 8) {
            RoundPips(current: model.roundIndex, total: model.roundCount)
            Text("Round \(session.round.number)")
                .font(Theme.titleFont(34))
                .foregroundStyle(Theme.textPrimary)
            Text(session.round.par == 1 ? "Line up every column in 1 move"
                                        : "Line up every column in \(session.round.par) moves")
                .font(Theme.bodyFont(15, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private func footer(_ session: RoundSession) -> some View {
        HStack {
            Label("Attempt \(session.attempt)", systemImage: "flag.fill")
                .font(Theme.bodyFont(14))
                .foregroundStyle(Theme.textSecondary)
            Spacer()
            Button {
                model.retry()
            } label: {
                Label("Restart", systemImage: "arrow.counterclockwise")
                    .font(Theme.bodyFont(15))
                    .padding(.horizontal, 16).padding(.vertical, 9)
                    .background(.white.opacity(model.canRetry ? 0.12 : 0.05), in: Capsule())
            }
            .disabled(!model.canRetry || model.phase == .outOfMoves)
            .foregroundStyle(Theme.textPrimary)
        }
        .padding(.horizontal, 22)
    }

    @ViewBuilder
    private var resultCard: some View {
        switch model.phase {
        case .roundSolved(let score):
            ResultCard(
                title: score.attempt == 1 ? "Perfect!" : "Solved!",
                lines: scoreLines(score),
                buttonTitle: model.roundIndex >= model.roundCount ? "See today's score" : "Next round",
                tint: Theme.tileColors[3]
            ) { model.nextRound() }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        case .outOfMoves:
            ResultCard(
                title: "Out of moves",
                lines: ["Try again for \(Int(Scoring.multiplier(attempt: (model.session?.attempt ?? 1) + 1) * 100))% of the points."],
                buttonTitle: "Try again",
                tint: Theme.tileColors[0]
            ) { model.retry() }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        default:
            EmptyView()
        }
    }

    private func scoreLines(_ score: RoundScore) -> [String] {
        var lines = ["+\(score.attemptPoints) points" + (score.attempt > 1 ? " (attempt \(score.attempt))" : "")]
        if score.speedBonus > 0 { lines.append("+\(score.speedBonus) speed bonus") }
        return lines
    }
}

struct RoundPips: View {
    let current: Int
    let total: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<total, id: \.self) { i in
                Capsule()
                    .fill(i < current ? Theme.tileColors[i % Theme.tileColors.count]
                          : i == current ? .white.opacity(0.9) : .white.opacity(0.18))
                    .frame(width: i == current ? 26 : 10, height: 10)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: current)
    }
}

struct MovesLeftView: View {
    let used: Int
    let par: Int

    var body: some View {
        HStack(spacing: 10) {
            ForEach(0..<par, id: \.self) { i in
                Circle()
                    .fill(i < par - used ? Color.white : Color.white.opacity(0.15))
                    .frame(width: 12, height: 12)
                    .shadow(color: .white.opacity(i < par - used ? 0.6 : 0), radius: 4)
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: used)
        .accessibilityElement()
        .accessibilityLabel("\(par - used) moves left")
    }
}

struct ResultCard: View {
    let title: String
    let lines: [String]
    let buttonTitle: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Text(title)
                .font(Theme.titleFont(30))
                .foregroundStyle(tint)
            ForEach(lines, id: \.self) { line in
                Text(line)
                    .font(Theme.bodyFont(17))
                    .foregroundStyle(Theme.textPrimary)
            }
            Button(action: action) {
                Text(buttonTitle)
                    .font(Theme.bodyFont(18, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(tint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .padding(.top, 6)
        }
        .padding(22)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(.white.opacity(0.12)))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}

struct LoadingView: View {
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 6) {
                ForEach(0..<Theme.tileColors.count, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Theme.tileColors[i])
                        .frame(width: 22, height: 22)
                        .offset(y: pulse ? -8 : 8)
                        .animation(.easeInOut(duration: 0.6).repeatForever().delay(Double(i) * 0.08), value: pulse)
                }
            }
            Text("Mixing today's puzzle")
                .font(Theme.bodyFont(16))
                .foregroundStyle(Theme.textSecondary)
        }
        .onAppear { pulse = true }
    }
}

/// Side-to-side wobble when you run out of moves.
struct ShakeEffect: ViewModifier {
    let trigger: Int

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: CGFloat(0), trigger: trigger) { view, x in
            view.offset(x: x)
        } keyframes: { _ in
            KeyframeTrack {
                SpringKeyframe(-14, duration: 0.07)
                SpringKeyframe(12, duration: 0.07)
                SpringKeyframe(-8, duration: 0.07)
                SpringKeyframe(5, duration: 0.07)
                SpringKeyframe(0, duration: 0.1)
            }
        }
    }
}

#Preview {
    GameView()
}
