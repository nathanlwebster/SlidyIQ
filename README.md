# SlidyIQ

A daily sliding color puzzle for iPhone. A 7x7 board of colors is scrambled; slide whole
rows or columns (they wrap around) until every column is a single color. Each day has five
rounds, and round N needs exactly N moves.

## Running the app

Open `App/SlidyIQ.xcodeproj` in Xcode 16 or later, pick your team under Signing & Capabilities,
and run the SlidyIQ scheme on a simulator or your iPhone. In debug builds, long-press the
SlidyIQ title (or the day summary screen) to wipe today's progress and replay.

## SlidyCore

The Swift package at the repo root is the game engine, with no UI.

- `Grid`, `Move`: the board, wrapping row and column slides, and the win check
  (any column order counts).
- `Solver`: exact fewest-move search, used to prove each round has no shortcut.
- `PuzzleGenerator`: builds the day's five rounds from the UTC date, the same on every device.
- `Scoring`: round N is worth N x 100. First try earns full points, each retry takes off 25%
  (floor 25%), and a fast solve adds up to 10%.
- `RoundSession`: the rules of playing one round (moves left, out of moves, retry, score).

Run the tests with `swift test` in this folder, or open `Package.swift` in Xcode.
