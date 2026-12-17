# SlidyIQ

A daily sliding color puzzle for iPhone. A 7x7 board of colors is scrambled; slide whole
rows or columns (they wrap around) until every column is a single color. Each day has five
rounds, and round N needs exactly N moves.

## SlidyCore

The Swift package in this folder is the game engine, with no UI.

- `Grid`, `Move`: the board, wrapping row and column slides, and the win check
  (any column order counts).
- `Solver`: exact fewest-move search, used to prove each round has no shortcut.
- `PuzzleGenerator`: builds the day's five rounds from the UTC date, the same on every device.
- `Scoring`: round N is worth N x 100. First try earns full points, each retry takes off 25%
  (floor 25%), and a fast solve adds up to 10%.
- `RoundSession`: the rules of playing one round (moves left, out of moves, retry, score).

Run the tests with `swift test` in this folder, or open `Package.swift` in Xcode.
