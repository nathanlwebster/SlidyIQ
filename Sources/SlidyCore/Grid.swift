/// A 7x7 board of colors. Each color is an index 0...6 and appears exactly 7 times.
/// The board is solved when every column holds a single color, in any column order.
public struct Grid: Hashable, Sendable, CustomStringConvertible {
    public static let size = 7
    public static let colorCount = 7
    public static let cellCount = size * size

    /// Row-major: cells[row * size + column].
    public private(set) var cells: [UInt8]

    public init(cells: [UInt8]) {
        precondition(cells.count == Grid.cellCount, "a grid has 49 cells")
        precondition(cells.allSatisfy { Int($0) < Grid.colorCount }, "color out of range")
        self.cells = cells
    }

    /// A solved board where column c is filled with columnColors[c].
    public static func solved(columnColors: [UInt8]) -> Grid {
        precondition(columnColors.count == size)
        precondition(Set(columnColors).count == size, "each column needs a different color")
        var cells = [UInt8](repeating: 0, count: cellCount)
        for r in 0..<size {
            for c in 0..<size {
                cells[r * size + c] = columnColors[c]
            }
        }
        return Grid(cells: cells)
    }

    public subscript(row: Int, column: Int) -> UInt8 {
        cells[row * Grid.size + column]
    }

    public var isSolved: Bool {
        cells.withUnsafeBufferPointer { Grid.columnsUniform($0) }
    }

    public mutating func apply(_ move: Move) {
        cells.withUnsafeMutableBufferPointer { Grid.apply(move.axis, move.index, move.shift, to: $0) }
    }

    public func applying(_ move: Move) -> Grid {
        var copy = self
        copy.apply(move)
        return copy
    }

    public func applying<S: Sequence>(_ moves: S) -> Grid where S.Element == Move {
        var copy = self
        for m in moves { copy.apply(m) }
        return copy
    }

    public var description: String {
        (0..<Grid.size).map { r in
            (0..<Grid.size).map { c in String(self[r, c]) }.joined(separator: " ")
        }.joined(separator: "\n")
    }

    // MARK: - Low-level helpers shared with the solver

    /// Rotates one line in place. Rows move right by `shift`, columns move down.
    @inline(__always)
    static func apply(_ axis: Move.Axis, _ index: Int, _ shift: Int,
                      to cells: UnsafeMutableBufferPointer<UInt8>) {
        let n = size
        let start: Int, stride: Int
        switch axis {
        case .row: start = index * n; stride = 1
        case .column: start = index; stride = n
        }
        withUnsafeTemporaryAllocation(of: UInt8.self, capacity: n) { tmp in
            for i in 0..<n { tmp[i] = cells[start + i * stride] }
            for i in 0..<n {
                // new[i] = old[i - shift], wrapping
                cells[start + i * stride] = tmp[(i - shift + n) % n]
            }
        }
    }

    @inline(__always)
    static func columnsUniform(_ cells: UnsafeBufferPointer<UInt8>) -> Bool {
        let n = size
        for c in 0..<n {
            let color = cells[c]
            var r = 1
            while r < n {
                if cells[r * n + c] != color { return false }
                r += 1
            }
        }
        return true
    }

    /// True when every row holds 7 different colors, which every solved board has.
    @inline(__always)
    static func rowsDistinct(_ cells: UnsafeBufferPointer<UInt8>) -> Bool {
        let n = size
        for r in 0..<n {
            var seen: UInt16 = 0
            for c in 0..<n {
                let bit: UInt16 = 1 << UInt16(cells[r * n + c])
                if seen & bit != 0 { return false }
                seen |= bit
            }
        }
        return true
    }
}
