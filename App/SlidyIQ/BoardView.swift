import SwiftUI
import SlidyCore

/// The 7x7 board. Drag a row sideways or a column up and down; it follows your finger,
/// wraps around the edges, and snaps to the nearest cell when you let go.
struct BoardView: View {
    let grid: SlidyCore.Grid
    var isEnabled: Bool = true
    let onMove: (Move) -> Void

    private struct DragState {
        var axis: Move.Axis
        var index: Int
        /// Points moved along the axis. Positive is right or down.
        var offset: CGFloat
        var lastStep: Int = 0
    }

    @State private var drag: DragState?
    @State private var isSettling = false

    private let n = SlidyCore.Grid.size

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cell = side / CGFloat(n)
            let solvedColumns = drag == nil ? uniformColumns() : []

            ZStack(alignment: .topLeading) {
                // Tiles that aren't in the dragged line.
                ForEach(0..<n * n, id: \.self) { i in
                    let r = i / n, c = i % n
                    if !isDragged(row: r, column: c) {
                        TileView(color: Theme.tile(grid[r, c]), size: cell,
                                 glowing: solvedColumns.contains(c))
                            .position(x: (CGFloat(c) + 0.5) * cell, y: (CGFloat(r) + 0.5) * cell)
                    }
                }
                // The dragged line, drawn three times side by side so it wraps seamlessly.
                if let drag {
                    ForEach(0..<n * 3, id: \.self) { k in
                        let i = k % n
                        let copy = CGFloat(k / n - 1) * CGFloat(n)
                        let along = (CGFloat(i) + copy + 0.5) * cell + drag.offset
                        if along > -cell && along < side + cell {
                            let r = drag.axis == .row ? drag.index : i
                            let c = drag.axis == .row ? i : drag.index
                            TileView(color: Theme.tile(grid[r, c]), size: cell, lifted: true)
                                .position(x: drag.axis == .row ? along : (CGFloat(c) + 0.5) * cell,
                                          y: drag.axis == .row ? (CGFloat(r) + 0.5) * cell : along)
                        }
                    }
                }
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: cell * 0.32, style: .continuous))
            .contentShape(Rectangle())
            .gesture(dragGesture(cell: cell))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .animation(.easeInOut(duration: 0.35), value: uniformColumns())
    }

    private func isDragged(row: Int, column: Int) -> Bool {
        guard let drag else { return false }
        return drag.axis == .row ? drag.index == row : drag.index == column
    }

    private func uniformColumns() -> Set<Int> {
        Set((0..<n).filter { c in (1..<n).allSatisfy { grid[$0, c] == grid[0, c] } })
    }

    private func dragGesture(cell: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                guard isEnabled, !isSettling else { return }
                if drag == nil {
                    let dx = value.translation.width, dy = value.translation.height
                    let axis: Move.Axis = abs(dx) >= abs(dy) ? .row : .column
                    let raw = axis == .row ? value.startLocation.y : value.startLocation.x
                    let index = min(n - 1, max(0, Int(raw / cell)))
                    drag = DragState(axis: axis, index: index, offset: 0)
                }
                guard var d = drag else { return }
                d.offset = d.axis == .row ? value.translation.width : value.translation.height
                let step = Int((d.offset / cell).rounded())
                if step != d.lastStep {
                    d.lastStep = step
                    Haptics.tick()
                }
                drag = d
            }
            .onEnded { value in
                guard let d = drag, !isSettling else { return }
                // A quick flick carries a little further, like a real sliding tile.
                let predicted = d.axis == .row ? value.predictedEndTranslation.width
                                               : value.predictedEndTranslation.height
                let target = d.offset + (predicted - d.offset) * 0.25
                let steps = Int((target / cell).rounded())
                isSettling = true
                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    drag?.offset = CGFloat(steps) * cell
                } completion: {
                    var t = Transaction()
                    t.disablesAnimations = true
                    withTransaction(t) {
                        drag = nil
                        isSettling = false
                        if steps % n != 0 {
                            onMove(Move(axis: d.axis, index: d.index, by: steps))
                        }
                    }
                }
            }
    }
}

struct TileView: View {
    let color: Color
    let size: CGFloat
    var glowing = false
    var lifted = false

    var body: some View {
        let inset = size * 0.86
        let radius = size * 0.24
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(color)
            .overlay {
                // Soft light from the top left gives each tile some depth.
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.0), .black.opacity(0.18)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            .overlay(alignment: .top) {
                Capsule()
                    .fill(.white.opacity(0.35))
                    .frame(width: inset * 0.55, height: inset * 0.12)
                    .blur(radius: inset * 0.03)
                    .offset(y: inset * 0.09)
            }
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(.white.opacity(glowing ? 0.7 : 0.18), lineWidth: glowing ? 1.5 : 0.75)
            }
            .frame(width: inset, height: inset)
            .shadow(color: color.opacity(glowing ? 0.85 : 0.35),
                    radius: glowing ? size * 0.32 : size * 0.1,
                    y: lifted ? size * 0.08 : size * 0.03)
            .scaleEffect(lifted ? 1.04 : 1)
            .frame(width: size, height: size)
    }
}

#Preview {
    BoardView(grid: PuzzleGenerator.daily(for: "2026-12-17").rounds[2].start) { _ in }
        .padding()
        .background(Theme.backgroundTop)
}
