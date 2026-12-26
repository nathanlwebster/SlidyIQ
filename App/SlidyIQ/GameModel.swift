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
    private(set) var dateKey: String?
    /// Filled in as each round finishes generating. Round 1 is ready almost at once;
    /// round 5 takes longest, so it generates while you play the earlier rounds.
    private(set) var rounds: [Round?] = Array(repeating: nil, count: PuzzleGenerator.roundCount)
    private(set) var session: RoundSession?
    private(set) var scores: [RoundScore] = []
    /// Goes up each time an attempt runs out of moves, to drive the shake animation.
    private(set) var failCount = 0

    private let store = ProgressStore()

    var roundIndex: Int { scores.count }
    var roundCount: Int { PuzzleGenerator.roundCount }
    private var pendingAttempt = 1
    private var generation: Task<Void, Never>?
    var totalScore: Int { scores.reduce(0) { $0 + $1.total } }

    /// Loads the puzzle for the current UTC day, unless it's already loaded.
    func loadToday(now: Date = Date()) async {
        let key = PuzzleGenerator.dateKey(for: now)
        guard dateKey != key else { return }

        generation?.cancel()
        dateKey = key
        rounds = Array(repeating: nil, count: roundCount)
        let saved = store.load(dateKey: key)
        scores = saved.scores
        session = nil
        phase = .loading
        startCurrentRound(attempt: saved.currentAttempt)

        // Generate from the current round onward, off the main thread. Generation is
        // milliseconds in release builds but much slower in debug builds.
        let first = roundIndex + 1
        guard first <= roundCount else { return }
        generation = Task { [weak self] in
            for number in first...PuzzleGenerator.roundCount {
                let round = await Task.detached(priority: .userInitiated) {
                    PuzzleGenerator.round(number, dateKey: key)
                }.value
                guard let self, !Task.isCancelled, self.dateKey == key else { return }
                self.rounds[number - 1] = round
                if self.phase == .loading { self.startCurrentRound(attempt: self.pendingAttempt) }
            }
        }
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
        guard let key = dateKey else { return }
        store.clear(dateKey: key)
        dateKey = nil
        Task { await loadToday() }
    }
    #endif

    /// Opens the current round, or waits on the loading screen until it has generated.
    private func startCurrentRound(attempt: Int) {
        if roundIndex >= roundCount {
            session = nil
            phase = .dayComplete
        } else if let round = rounds[roundIndex] {
            session = RoundSession(round: round, attempt: attempt)
            phase = .playing
        } else {
            pendingAttempt = attempt
            session = nil
            phase = .loading
        }
    }

    private func saveProgress(currentAttempt: Int) {
        guard let key = dateKey else { return }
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
