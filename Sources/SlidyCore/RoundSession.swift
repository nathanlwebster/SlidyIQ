import Foundation

/// The rules of playing one round. The UI feeds it moves and shows its state.
///
/// An attempt ends when the board is solved, or when the player has used `par` moves
/// without solving it. Starting over, whether forced or by choice, counts as a new attempt.
public struct RoundSession: Sendable {
    public enum Status: Equatable, Sendable {
        case playing
        case solved(RoundScore)
        case outOfMoves
    }

    public let round: Round
    public private(set) var grid: Grid
    public private(set) var moves: [Move] = []
    public private(set) var attempt = 1
    public private(set) var status: Status = .playing
    private var attemptStartedAt: Date

    /// - Parameter attempt: Pass a saved attempt number to resume a round after the app
    ///   was closed, so quitting mid-round doesn't give a free retry.
    public init(round: Round, attempt: Int = 1, now: Date = Date()) {
        precondition(attempt >= 1)
        self.round = round
        self.grid = round.start
        self.attempt = attempt
        self.attemptStartedAt = now
    }

    public var movesRemaining: Int { round.par - moves.count }

    @discardableResult
    public mutating func play(_ move: Move, now: Date = Date()) -> Status {
        guard status == .playing else { return status }
        grid.apply(move)
        moves.append(move)
        if grid.isSolved {
            let seconds = now.timeIntervalSince(attemptStartedAt)
            status = .solved(Scoring.score(round: round.number, attempt: attempt, seconds: seconds))
        } else if movesRemaining == 0 {
            status = .outOfMoves
        }
        return status
    }

    /// Puts the board back to the start of the round. Does nothing once solved.
    public mutating func retry(now: Date = Date()) {
        if case .solved = status { return }
        grid = round.start
        moves = []
        attempt += 1
        status = .playing
        attemptStartedAt = now
    }
}
