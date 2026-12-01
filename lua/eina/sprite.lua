-- Sprites are drawn as text: one character per pixel.
-- "." is an empty pixel; any other character is a color from the palette.
-- All frames must have the same size.
local M = {}

M.frames = {
  -- looking straight ahead
  idle = {
    "..##.....##..",
    ".####...####.",
    ".####...####.",
    "..####.####..",
    "..#########..",
    "..#.......#..",
    ".#..#...#..#.",
    ".#.........#.",
    "##.........##",
    "##.........##",
    ".#.........#.",
    "..##.....##..",
    "...#######...",
  },
  -- idle with both eyes one square to the left
  left = {
    "..##.....##..",
    ".####...####.",
    ".####...####.",
    "..####.####..",
    "..#########..",
    "..#.......#..",
    ".#.#...#...#.",
    ".#.........#.",
    "##.........##",
    "##.........##",
    ".#.........#.",
    "..##.....##..",
    "...#######...",
  },
  -- idle with both eyes one square to the right
  right = {
    "..##.....##..",
    ".####...####.",
    ".####...####.",
    "..####.####..",
    "..#########..",
    "..#.......#..",
    ".#...#...#.#.",
    ".#.........#.",
    "##.........##",
    "##.........##",
    ".#.........#.",
    "..##.....##..",
    "...#######...",
  },
  -- idle with the eyes closed: "_" draws a thin line instead of a pixel
  blink = {
    "..##.....##..",
    ".####...####.",
    ".####...####.",
    "..####.####..",
    "..#########..",
    "..#.......#..",
    ".#.._..._..#.",
    ".#.........#.",
    "##.........##",
    "##.........##",
    ".#.........#.",
    "..##.....##..",
    "...#######...",
  },
}

-- Played in a loop while eina is open: show each frame for `ms`
-- milliseconds, then move on to the next. `shift` (optional) moves eina that
-- many columns from the middle: -1 is one column left, 1 one column right.
M.animation = {
  { frame = "idle", ms = 1500 },
  { frame = "blink", ms = 150 },
  { frame = "idle", ms = 1500 },
  { frame = "left", ms = 1000 },
  { frame = "idle", ms = 1500 },
  -- shiver: eyes shut, shaking left and right
  { frame = "blink", ms = 30, shift = -1 },
  { frame = "blink", ms = 30, shift = 0 },
  { frame = "blink", ms = 30, shift = 1 },
  { frame = "blink", ms = 30, shift = 0 },
  { frame = "blink", ms = 30, shift = -1 },
  { frame = "blink", ms = 30, shift = 0 },
  { frame = "blink", ms = 30, shift = 1 },
  { frame = "blink", ms = 30, shift = 0 },
  { frame = "idle", ms = 1500 },
  { frame = "blink", ms = 150 },
  { frame = "idle", ms = 1500 },
  { frame = "right", ms = 1000 },
}

-- Colors are hex codes or color names (see :help gui-colors).
-- Empty pixel rows above eina's head, where symbols like the heart appear.
M.headroom = 4

-- Shown above eina's head for a moment each time you pet it. Drawn on a
-- canvas that starts at the top of the headroom: the first 4 rows are above
-- the head, and row 5 is the top row of eina's ears.
M.heart = {
  "....hh.hh....",
  "...hhhhhhh...",
  "....hhhhh....",
  ".....hhh.....",
  "......h......",
}

-- Shown above eina's head depending on its form, on the same canvas as the
-- heart. Moderate has none. For now each form is a circle in its own colour;
-- replace any of them with a real symbol (same canvas, up to 13 x 8).
M.symbols = {
  ["authoritarian-left"] = {
    ".....rrr.....",
    "....rrrrr....",
    "....rrrrr....",
    ".....rrr.....",
  },
  ["authoritarian-right"] = {
    ".....bbb.....",
    "....bbbbb....",
    "....bbbbb....",
    ".....bbb.....",
  },
  ["libertarian-left"] = {
    ".....ggg.....",
    "....ggggg....",
    "....ggggg....",
    ".....ggg.....",
  },
  ["libertarian-right"] = {
    ".....ppp.....",
    "....ppppp....",
    "....ppppp....",
    ".....ppp.....",
  },
}

M.palette = {
  ["#"] = "#ebdbb2", -- light cream, readable on dark themes
  ["_"] = "#ebdbb2", -- the closed eyes, same cream
  ["h"] = "#b00000", -- the heart, red as blood
  ["r"] = "#fb4934", -- authoritarian-left: red
  ["b"] = "#83a598", -- authoritarian-right: blue
  ["g"] = "#b8bb26", -- libertarian-left: green
  ["p"] = "#d3869b", -- libertarian-right: purple
}

return M
