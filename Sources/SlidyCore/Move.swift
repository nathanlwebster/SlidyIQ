/// One slide of a whole row or column. Cells pushed off one edge wrap around to the other.
public struct Move: Hashable, Codable, Sendable, CustomStringConvertible {
    public enum Axis: String, Codable, Sendable {
        case row
        case column
    }

    public let axis: Axis
    /// Row index (top = 0) or column index (left = 0).
    public let index: Int
    /// Distance in cells, always 1...6. Rows move right, columns move down.
    /// A slide of 2 to the left is stored as a slide of 5 to the right.
    public let shift: Int

    /// - Parameter delta: Signed distance. Positive is right (rows) or down (columns),
    ///   negative is left or up. Must not be a multiple of the grid size.
    public init(axis: Axis, index: Int, by delta: Int) {
        precondition((0..<Grid.size).contains(index), "index out of range")
        let normalized = ((delta % Grid.size) + Grid.size) % Grid.size
        precondition(normalized != 0, "a move must actually shift the line")
        self.axis = axis
        self.index = index
        self.shift = normalized
    }

    public static func row(_ index: Int, by delta: Int) -> Move {
        Move(axis: .row, index: index, by: delta)
    }

    public static func column(_ index: Int, by delta: Int) -> Move {
        Move(axis: .column, index: index, by: delta)
    }

    /// The move that undoes this one.
    public var inverse: Move {
        Move(axis: axis, index: index, by: -shift)
    }

    /// Shortest signed form of the shift, in -3...3, handy for animation.
    public var signedShift: Int {
        shift > Grid.size / 2 ? shift - Grid.size : shift
    }

    public var description: String {
        let s = signedShift
        switch axis {
        case .row: return "row \(index) \(s > 0 ? "→" : "←")\(abs(s))"
        case .column: return "col \(index) \(s > 0 ? "↓" : "↑")\(abs(s))"
        }
    }

    // Codable through the designated initializer so decoded moves are always valid.
    private enum CodingKeys: String, CodingKey { case axis, index, shift }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let axis = try c.decode(Axis.self, forKey: .axis)
        let index = try c.decode(Int.self, forKey: .index)
        let shift = try c.decode(Int.self, forKey: .shift)
        guard (0..<Grid.size).contains(index), shift % Grid.size != 0 else {
            throw DecodingError.dataCorruptedError(
                forKey: .shift, in: c, debugDescription: "invalid move")
        }
        self.init(axis: axis, index: index, by: shift)
    }
}
