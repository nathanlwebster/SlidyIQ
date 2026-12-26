import XCTest
@testable import SlidyCore

final class GridTests: XCTestCase {
    let rainbow: [UInt8] = [0, 1, 2, 3, 4, 5, 6]

    func testRowSlideWrapsAround() {
        let g = Grid.solved(columnColors: rainbow).applying(.row(2, by: 2))
        XCTAssertEqual((0..<7).map { g[2, $0] }, [5, 6, 0, 1, 2, 3, 4])
        XCTAssertEqual((0..<7).map { g[1, $0] }, rainbow, "other rows untouched")
    }

    func testLeftSlideEqualsRightSlideTheOtherWay() {
        let g = Grid.solved(columnColors: rainbow)
        XCTAssertEqual(g.applying(.row(0, by: -1)), g.applying(.row(0, by: 6)))
        XCTAssertEqual(Move.row(0, by: -1).signedShift, -1)
    }

    func testColumnSlideWrapsAround() {
        var g = Grid.solved(columnColors: rainbow).applying(.row(0, by: 1))
        // Column 3 now reads top to bottom: 2,3,3,3,3,3,3
        g.apply(.column(3, by: -1))
        XCTAssertEqual((0..<7).map { g[$0, 3] }, [3, 3, 3, 3, 3, 3, 2])
    }

    func testInverseUndoes() {
        let start = Grid.solved(columnColors: rainbow)
            .applying([.row(1, by: 3), .column(4, by: 2), .row(6, by: -2)])
        for m in [Move.row(3, by: 4), .column(0, by: -3), .column(6, by: 1)] {
            XCTAssertEqual(start.applying(m).applying(m.inverse), start)
        }
    }

    func testAnyColumnOrderCountsAsSolved() {
        XCTAssertTrue(Grid.solved(columnColors: [6, 2, 4, 0, 1, 5, 3]).isSolved)
        XCTAssertFalse(Grid.solved(columnColors: rainbow).applying(.row(0, by: 1)).isSolved)
    }

    func testColumnSlideOnSolvedBoardChangesNothing() {
        let g = Grid.solved(columnColors: rainbow)
        XCTAssertEqual(g.applying(.column(2, by: 3)), g)
    }

    func testMoveCodableRoundTrip() throws {
        let moves: [Move] = [.row(1, by: -2), .column(5, by: 3)]
        let data = try JSONEncoder().encode(moves)
        XCTAssertEqual(try JSONDecoder().decode([Move].self, from: data), moves)
        let bad = #"[{"axis":"row","index":9,"shift":1}]"#.data(using: .utf8)!
        XCTAssertThrowsError(try JSONDecoder().decode([Move].self, from: bad))
    }
}

final class SolverTests: XCTestCase {
    let solved = Grid.solved(columnColors: [3, 0, 6, 1, 5, 2, 4])

    func testSolvedBoardNeedsZeroMoves() {
        XCTAssertEqual(Solver.minimumMoves(solved, limit: 3), 0)
    }

    func testSingleRowSlide() {
        let g = solved.applying(.row(4, by: 3))
        let solution = Solver.solution(for: g, maxMoves: 3)
        XCTAssertEqual(solution?.count, 1)
        XCTAssertTrue(g.applying(solution!).isSolved)
    }

    func testFindsShortcutThroughADifferentColorOrder() {
        // Sliding every row the same way is still solved, just with columns reordered,
        // but it takes 7 moves to do it. A 2-move scramble must be found as 2 moves.
        let g = solved.applying([.row(0, by: 2), .column(1, by: 1)])
        XCTAssertEqual(Solver.minimumMoves(g, limit: 3), 2)
    }

    func testRowMovesAloneCommute() {
        let g = solved.applying([.row(5, by: 1), .row(2, by: 4), .row(0, by: -1)])
        XCTAssertEqual(Solver.minimumMoves(g, limit: 3), 3)
    }

    func testSolutionActuallySolves() {
        let g = solved.applying([.row(1, by: 2), .column(3, by: -2), .row(5, by: 1)])
        let solution = Solver.solution(for: g, maxMoves: 3)
        XCTAssertNotNil(solution)
        XCTAssertTrue(g.applying(solution!).isSolved)
    }

    func testNotSolvableBelowLimit() {
        let g = solved.applying([.row(1, by: 2), .column(3, by: -2)])
        XCTAssertFalse(Solver.isSolvable(g, within: 1))
    }
}

final class GeneratorTests: XCTestCase {
    func testSameDateSamePuzzle() {
        XCTAssertEqual(PuzzleGenerator.daily(for: "2026-12-17"),
                       PuzzleGenerator.daily(for: "2026-12-17"))
    }

    func testSingleRoundMatchesDaily() {
        let key = "2026-12-26"
        XCTAssertEqual(PuzzleGenerator.round(3, dateKey: key), PuzzleGenerator.daily(for: key).rounds[2])
    }

    func testDifferentDatesDiffer() {
        XCTAssertNotEqual(PuzzleGenerator.daily(for: "2026-12-17").rounds[0].start,
                          PuzzleGenerator.daily(for: "2026-12-18").rounds[0].start)
    }

    func testDateKeyIsUTC() {
        // 2026-12-17 23:30 in Phoenix (UTC-7) is already the 18th in UTC.
        let date = Date(timeIntervalSince1970: 1_797_575_400) // 2026-12-18T06:30:00Z
        XCTAssertEqual(PuzzleGenerator.dateKey(for: date), "2026-12-18")
    }

    /// The core promise: round N can be solved in N moves and not in fewer.
    func testEveryRoundNeedsExactlyItsNumberOfMoves() {
        for key in ["2026-12-17", "2026-12-18", "2027-01-01"] {
            let puzzle = PuzzleGenerator.daily(for: key)
            XCTAssertEqual(puzzle.rounds.map(\.number), [1, 2, 3, 4, 5])
            for round in puzzle.rounds {
                let undo = round.scramble.reversed().map(\.inverse)
                XCTAssertTrue(round.start.applying(undo).isSolved, "\(key) round \(round.number)")
                XCTAssertFalse(round.start.isSolved)
                XCTAssertFalse(Solver.isSolvable(round.start, within: round.number - 1),
                               "\(key) round \(round.number) has a shortcut")
                XCTAssertEqual(Array(round.start.cells).reduce(into: [UInt8: Int]()) { $0[$1, default: 0] += 1 }.values.sorted(),
                               Array(repeating: 7, count: 7), "7 of each color")
            }
        }
    }

    func testHarderRoundsMixInColumnSlides() {
        let puzzle = PuzzleGenerator.daily(for: "2026-12-17")
        for round in puzzle.rounds where round.number >= 2 {
            let columns = round.scramble.filter { $0.axis == .column }.count
            XCTAssertGreaterThanOrEqual(columns, round.number / 2)
        }
    }

    func testFiveRoundGenerationIsFastEnough() {
        // Generation runs on the phone, so keep an eye on it.
        measure { _ = PuzzleGenerator.daily(for: "2027-03-09") }
    }
}

final class ScoringTests: XCTestCase {
    func testFirstTryFullPoints() {
        let s = Scoring.score(round: 3, attempt: 1, seconds: 999)
        XCTAssertEqual(s.attemptPoints, 300)
        XCTAssertEqual(s.speedBonus, 0)
        XCTAssertEqual(s.total, 300)
    }

    func testRetriesLoseQuarterDownToFloor() {
        XCTAssertEqual(Scoring.score(round: 4, attempt: 2, seconds: 999).total, 300)
        XCTAssertEqual(Scoring.score(round: 4, attempt: 3, seconds: 999).total, 200)
        XCTAssertEqual(Scoring.score(round: 4, attempt: 4, seconds: 999).total, 100)
        XCTAssertEqual(Scoring.score(round: 4, attempt: 9, seconds: 999).total, 100)
    }

    func testSpeedBonus() {
        // Round 2 target is 30 s. Instant solve earns the whole 10%, halfway earns 5%.
        XCTAssertEqual(Scoring.score(round: 2, attempt: 1, seconds: 0).total, 220)
        XCTAssertEqual(Scoring.score(round: 2, attempt: 1, seconds: 15).total, 210)
    }

    func testPerfectDayIsAtLeast1500() {
        let total = (1...5).map { Scoring.score(round: $0, attempt: 1, seconds: 1_000).total }.reduce(0, +)
        XCTAssertEqual(total, 1_500)
    }
}

final class RoundSessionTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 0)

    func round(_ scramble: [Move]) -> Round {
        let start = Grid.solved(columnColors: [0, 1, 2, 3, 4, 5, 6]).applying(scramble)
        return Round(number: scramble.count, start: start, scramble: scramble)
    }

    func testSolveOnFirstTry() {
        var s = RoundSession(round: round([.row(2, by: 1), .column(0, by: 2)]), now: t0)
        XCTAssertEqual(s.play(.column(0, by: -2), now: t0), .playing)
        guard case .solved(let score) = s.play(.row(2, by: -1), now: t0.addingTimeInterval(60)) else {
            return XCTFail("should be solved")
        }
        XCTAssertEqual(score.total, 200)
    }

    func testRunningOutOfMovesThenRetry() {
        var s = RoundSession(round: round([.row(2, by: 1), .column(0, by: 2)]), now: t0)
        s.play(.row(5, by: 1), now: t0)
        XCTAssertEqual(s.play(.row(5, by: -1), now: t0), .outOfMoves)
        XCTAssertEqual(s.play(.row(1, by: 1), now: t0), .outOfMoves, "no moves after the attempt ends")
        s.retry(now: t0)
        XCTAssertEqual(s.attempt, 2)
        XCTAssertEqual(s.grid, s.round.start)
        s.play(.column(0, by: -2), now: t0)
        guard case .solved(let score) = s.play(.row(2, by: -1), now: t0.addingTimeInterval(60)) else {
            return XCTFail("should be solved")
        }
        XCTAssertEqual(score.total, 150)
    }

    func testResumedAttemptScoresLower() {
        var s = RoundSession(round: round([.row(2, by: 1)]), attempt: 3, now: t0)
        guard case .solved(let score) = s.play(.row(2, by: -1), now: t0.addingTimeInterval(60)) else {
            return XCTFail("should be solved")
        }
        XCTAssertEqual(score.total, 50)
    }
}
