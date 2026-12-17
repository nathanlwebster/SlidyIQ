import Foundation

/// Points for one round.
///
/// - Round N is worth N x 100, so a perfect day is 1,500 before speed bonuses.
/// - A solve on the first attempt earns the full value. Each retry takes off 25%,
///   down to a floor of 25%.
/// - Solving faster than the round's target time adds up to 10% on top, which mostly
///   breaks ties on the leaderboard.
public struct RoundScore: Hashable, Codable, Sendable {
    public let round: Int
    public let attempt: Int
    public let basePoints: Int
    public let attemptPoints: Int
    public let speedBonus: Int
    public var total: Int { attemptPoints + speedBonus }
}

public enum Scoring {
    public static let pointsPerRound = 100
    public static let retryPenalty = 0.25
    public static let minimumMultiplier = 0.25
    public static let maxSpeedBonus = 0.10
    /// Target time per move of par. Round 3 has a 45 second target.
    public static let targetSecondsPerMove: TimeInterval = 15

    public static func basePoints(round: Int) -> Int { pointsPerRound * round }

    public static func targetTime(round: Int) -> TimeInterval {
        targetSecondsPerMove * Double(round)
    }

    public static func multiplier(attempt: Int) -> Double {
        precondition(attempt >= 1)
        return max(minimumMultiplier, 1 - retryPenalty * Double(attempt - 1))
    }

    /// - Parameters:
    ///   - attempt: 1 for a first-try solve, 2 after one retry, and so on.
    ///   - seconds: Time spent on the successful attempt.
    public static func score(round: Int, attempt: Int, seconds: TimeInterval) -> RoundScore {
        let base = basePoints(round: round)
        let attemptPoints = Int((Double(base) * multiplier(attempt: attempt)).rounded())
        let speedFraction = max(0, 1 - max(0, seconds) / targetTime(round: round))
        let bonus = Int((Double(attemptPoints) * maxSpeedBonus * speedFraction).rounded())
        return RoundScore(round: round, attempt: attempt, basePoints: base,
                          attemptPoints: attemptPoints, speedBonus: bonus)
    }
}
