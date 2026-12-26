import Foundation

/// One round of the day: a scrambled board whose fewest-move solution is exactly `par` moves.
public struct Round: Hashable, Sendable {
    /// 1...5
    public let number: Int
    /// Exact minimum number of moves needed, equal to `number`.
    public var par: Int { number }
    public let start: Grid
    /// The moves that produced `start` from a solved board. Not shown to players;
    /// kept for tests and for the server's own checks.
    let scramble: [Move]
}

public struct DailyPuzzle: Hashable, Sendable {
    /// "yyyy-MM-dd" in UTC, so every player worldwide gets the same puzzle on the same day.
    public let dateKey: String
    public let rounds: [Round]
}

public enum PuzzleGenerator {
    public static let roundCount = 5
    /// Bump this to change every future puzzle (old dates would change too).
    public static let version = "v1"

    /// The puzzle for the current UTC day.
    public static func today(now: Date = Date()) -> DailyPuzzle {
        daily(for: dateKey(for: now))
    }

    public static func dateKey(for date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    /// Same dateKey always gives the same puzzle, on every device.
    public static func daily(for dateKey: String) -> DailyPuzzle {
        DailyPuzzle(dateKey: dateKey, rounds: (1...roundCount).map { round($0, dateKey: dateKey) })
    }

    /// A single round of a day's puzzle, identical to `daily(for:).rounds[number - 1]`.
    /// Lets the app show round 1 right away while the harder rounds generate.
    public static func round(_ number: Int, dateKey: String) -> Round {
        precondition((1...roundCount).contains(number))
        var rng = SplitMix64(seed: fnv1a("slidyiq-\(version)|\(dateKey)|round\(number)"))
        return makeRound(number: number, rng: &rng)
    }

    /// Scrambles a solved board with `number` random moves, then keeps it only if the
    /// solver proves no shorter solution exists. Harder rounds must also mix in column
    /// slides, which break up the rows and force the player to plan the wraparound.
    static func makeRound(number: Int, rng: inout SplitMix64) -> Round {
        precondition(number >= 1)
        let minColumnMoves = number / 2
        while true {
            var colors: [UInt8] = Array(0..<UInt8(Grid.colorCount))
            rng.shuffle(&colors)
            var grid = Grid.solved(columnColors: colors)
            var scramble: [Move] = []

            for i in 0..<number {
                var move: Move
                repeat {
                    // From a solved board a column slide changes nothing, so start with a row.
                    let axis: Move.Axis = (i == 0 || rng.next(below: 2) == 0) ? .row : .column
                    move = Move(axis: axis,
                                index: rng.next(below: Grid.size),
                                by: 1 + rng.next(below: Grid.size - 1))
                } while scramble.last.map { $0.axis == move.axis && $0.index == move.index } ?? false
                scramble.append(move)
                grid.apply(move)
            }

            let columnMoves = scramble.filter { $0.axis == .column }.count
            guard columnMoves >= minColumnMoves, !grid.isSolved else { continue }
            guard !Solver.isSolvable(grid, within: number - 1) else { continue }
            return Round(number: number, start: grid, scramble: scramble)
        }
    }

    static func fnv1a(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return hash
    }
}

/// Small deterministic random generator. The standard library's random helpers may change
/// between Swift versions, so the puzzle code only uses the methods defined here.
struct SplitMix64 {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9e37_79b9_7f4a_7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
        z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
        return z ^ (z >> 31)
    }

    /// Uniform-enough integer in 0..<bound.
    mutating func next(below bound: Int) -> Int {
        Int(next() % UInt64(bound))
    }

    mutating func shuffle<T>(_ array: inout [T]) {
        guard array.count > 1 else { return }
        for i in stride(from: array.count - 1, to: 0, by: -1) {
            array.swapAt(i, next(below: i + 1))
        }
    }
}
