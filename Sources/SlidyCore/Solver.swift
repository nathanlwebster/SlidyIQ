/// Exact search for the fewest moves that solve a board.
///
/// Iterative deepening with two prunings that never skip a shorter solution:
/// - Moves on different rows commute, as do moves on different columns, so inside a
///   run of same-axis moves only increasing line indexes are tried. Two moves on the
///   same line in a row are never tried either, since they merge into one.
/// - Row slides never change which colors a row holds, and column slides never change
///   which colors a column holds. So a board with a mixed column needs at least one
///   row move, and a board with a repeated color in some row needs at least one column
///   move. That gives a lower bound of 0, 1 or 2 moves.
public enum Solver {
    /// True when the board can be solved in `maxMoves` moves or fewer.
    public static func isSolvable(_ grid: Grid, within maxMoves: Int) -> Bool {
        solution(for: grid, maxMoves: maxMoves) != nil
    }

    /// A shortest solution of at most `maxMoves` moves, or nil if none exists.
    public static func solution(for grid: Grid, maxMoves: Int) -> [Move]? {
        var cells = grid.cells
        return cells.withUnsafeMutableBufferPointer { buf -> [Move]? in
            var path: [Move] = []
            path.reserveCapacity(maxMoves)
            for depth in 0...max(0, maxMoves) {
                if search(buf, remaining: depth, lastAxis: nil, lastIndex: -1, path: &path) {
                    return path
                }
            }
            return nil
        }
    }

    /// Fewest moves needed, searching up to `limit`. Nil if it takes more than `limit`.
    public static func minimumMoves(_ grid: Grid, limit: Int) -> Int? {
        solution(for: grid, maxMoves: limit)?.count
    }

    static func lowerBound(_ cells: UnsafeBufferPointer<UInt8>) -> Int {
        if Grid.columnsUniform(cells) { return 0 }
        return Grid.rowsDistinct(cells) ? 1 : 2
    }

    private static func search(_ cells: UnsafeMutableBufferPointer<UInt8>,
                               remaining: Int,
                               lastAxis: Move.Axis?,
                               lastIndex: Int,
                               path: inout [Move]) -> Bool {
        let bound = lowerBound(UnsafeBufferPointer(cells))
        if bound == 0 { return true }
        if bound > remaining { return false }

        for axis in [Move.Axis.row, .column] {
            let firstIndex = (axis == lastAxis) ? lastIndex + 1 : 0
            guard firstIndex < Grid.size else { continue }
            for index in firstIndex..<Grid.size {
                for shift in 1..<Grid.size {
                    Grid.apply(axis, index, shift, to: cells)
                    path.append(Move(axis: axis, index: index, by: shift))
                    if search(cells, remaining: remaining - 1,
                              lastAxis: axis, lastIndex: index, path: &path) {
                        // Leave the board solved; the caller works on a copy.
                        return true
                    }
                    path.removeLast()
                    Grid.apply(axis, index, Grid.size - shift, to: cells)
                }
            }
        }
        return false
    }
}
