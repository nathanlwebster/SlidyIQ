import Foundation
import Observation
import SlidyCore

/// Today's game: which round you're on, the live board, and your scores.
@MainActor
@Observable
final class GameModel {
    enum Phase: Equatable {
        case loading
        case playing
        case roundSolved(RoundScore)
        case outOfMoves
        case dayComplete
    }

    private(set) var phase: Phase = .loading
    private(set) var puzzle: DailyPuzzle?
    private(set) var session: RoundSession?
    private(set) var scores: [RoundScore] = []
    /// Goes up each time an attempt runs out of moves, to drive the shake animation.
    private(set) var failCount = 0

    private let store = ProgressStore()

    var roundIndex: Int { scores.count }
    var roundCount: Int { puzzle?.rounds.count ?? PuzzleGenerator.roundCount }
    var totalScore: Int { scores.reduce(0) { $0 + $1.total } }

    /// Loads the puzzle for the current UTC day, unless it's already loaded.
    func loadToday(now: Date = Date()) async {
        let key = PuzzleGenerator.dateKey(for: now)
        guard puzzle?.dateKey != key else { return }

        phase = .loading
        // Generation is instant in release builds but takes a few seconds in debug,
        // so keep it off the main thread either way.
        let generated = await Task.detached(priority: .userInitiated) {
            PuzzleGenerator.daily(for: key)
        }.value

        puzzle = generated
        let saved = store.load(dateKey: key)
        scores = saved.scores
        startCurrentRound(attempt: saved.currentAttempt)
    }

    func play(_ move: Move) {
        guard phase == .playing, var current = session else { return }
        let status = current.play(move)
        session = current

        if current.moves.count == 1 {
            // Once you've touched the board this attempt counts, even if you quit the app.
            saveProgress(currentAttempt: current.attempt + 1)
        }

        switch status {
        case .playing:
            break
        case .solved(let score):
            scores.append(score)
            saveProgress(currentAttempt: 1)
            phase = .roundSolved(score)
            Haptics.success()
        case .outOfMoves:
            phase = .outOfMoves
            failCount += 1
            Haptics.failure()
        }
    }

    var canRetry: Bool {
        guard let session else { return false }
        return (phase == .playing && !session.moves.isEmpty) || phase == .outOfMoves
    }

    func retry() {
        guard canRetry, var current = session else { return }
        current.retry()
        session = current
        saveProgress(currentAttempt: current.attempt)
        phase = .playing
        Haptics.thud()
    }

    func nextRound() {
        guard case .roundSolved = phase else { return }
        startCurrentRound(attempt: 1)
    }

    #if DEBUG
    /// Wipes today's progress so you can replay while testing.
    func resetToday() {
        guard let key = puzzle?.dateKey else { return }
        store.clear(dateKey: key)
        scores = []
        startCurrentRound(attempt: 1)
    }
    #endif

    private func startCurrentRound(attempt: Int) {
        guard let puzzle else { return }
        if roundIndex >= puzzle.rounds.count {
            session = nil
            phase = .dayComplete
        } else {
            session = RoundSession(round: puzzle.rounds[roundIndex], attempt: attempt)
            phase = .playing
        }
    }

    private func saveProgress(currentAttempt: Int) {
        guard let key = puzzle?.dateKey else { return }
        store.save(DayProgress(dateKey: key, scores: scores, currentAttempt: currentAttempt))
    }
}

struct DayProgress: Codable {
    var dateKey: String
    var scores: [RoundScore]
    /// Attempt number to use when the current round is next opened.
    var currentAttempt: Int
}

/// Keeps today's progress on the device. Only the latest day is stored.
struct ProgressStore {
    private let defaults = UserDefaults.standard
    private let key = "slidyiq.progress"

    func load(dateKey: String) -> DayProgress {
        if let data = defaults.data(forKey: key),
           let saved = try? JSONDecoder().decode(DayProgress.self, from: data),
           saved.dateKey == dateKey {
            return saved
        }
        return DayProgress(dateKey: dateKey, scores: [], currentAttempt: 1)
    }

    func save(_ progress: DayProgress) {
        if let data = try? JSONEncoder().encode(progress) {
            defaults.set(data, forKey: key)
        }
    }

    func clear(dateKey: String) {
        defaults.removeObject(forKey: key)
    }
}
