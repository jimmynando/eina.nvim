-- The box eina lives in, top to bottom:
--   actions row   [f] Feed   [b] Books ...
--   scene         eina standing on the floor, or a list (like the books)
--   the floor     ▔▔▔▔▔▔▔▔
--   status bars   mood and satiety
-- The box is wider than the pet so it has room to move later.
local M = {}

M.width = 44 -- inside the border, in columns
M.height = 14
M.scene_height = M.height - 5 -- minus actions, floor, 2 bars and the gap between them

-- Shown above eina. The keys work while your cursor is in eina's window.
-- q (and Esc) also close eina, but there's no room to show it here.
M.actions = {
  { key = "f", label = "Feed" },
  { key = "p", label = "Pet" },
  { key = "b", label = "Books" },
  { key = "s", label = "Stats" },
}

local FLOOR = "▔"
local LOW = 30 -- bars turn red below this percentage
local LABEL_WIDTH = 8 -- "Satiety" plus a space
-- What's left after " " + label and a 1-column right margin.
local BAR_WIDTH = M.width - 1 - LABEL_WIDTH - 1

-- Joins text pieces into one line. Each piece is { text, group }; pieces with
-- a group get a mark so they're colored. Returns the line and its marks.
local function join(row, pieces)
  local texts, marks, col = {}, {}, 0
  for _, piece in ipairs(pieces) do
    local text, group = piece[1], piece[2]
    texts[#texts + 1] = text
    if group then
      marks[#marks + 1] = { row = row, col = col, end_col = col + #text, group = group }
    end
    col = col + #text -- in bytes, since block characters take 3
  end
  return table.concat(texts), marks
end

local function actions_pieces()
  local pieces = { { " " } }
  for i, action in ipairs(M.actions) do
    if i > 1 then
      pieces[#pieces + 1] = { "  " }
    end
    pieces[#pieces + 1] = { "[" .. action.key .. "]", "EinaKey" }
    pieces[#pieces + 1] = { " " .. action.label }
  end
  return pieces
end

-- A bar like " Mood    ████████████░░░░░░". `percent` goes from 0 to 100.
local function bar_pieces(label, percent, group)
  percent = math.max(0, math.min(100, percent))
  local filled = math.floor(percent / 100 * BAR_WIDTH + 0.5)
  return {
    { " " .. label .. string.rep(" ", LABEL_WIDTH - #label) },
    { string.rep("█", filled), percent < LOW and "EinaLow" or group },
    { string.rep("░", BAR_WIDTH - filled), "EinaBarEmpty" },
  }
end

-- The scene with eina in it. `sprite_lines` and `sprite_marks` come from
-- render.to_lines; `x` is how many columns from the left edge it stands.
-- Whatever height is left over becomes air above it, so eina always stands
-- on the floor. Returns the scene's lines and marks.
function M.pet_scene(sprite_lines, sprite_marks, x)
  local lines = {}
  for _ = 1, M.scene_height - #sprite_lines do
    lines[#lines + 1] = ""
  end

  -- Shift the sprite's colors by the same amount as its text:
  -- down past the air, and `x` bytes right (the padding spaces).
  local top = #lines
  for _, line in ipairs(sprite_lines) do
    lines[#lines + 1] = string.rep(" ", x) .. line
  end
  local marks = {}
  for _, mark in ipairs(sprite_marks) do
    marks[#marks + 1] = {
      row = mark.row + top,
      col = mark.col + x,
      end_col = mark.end_col + x,
      fg = mark.fg,
      bg = mark.bg,
    }
  end
  return lines, marks
end

-- A scene with a list to pick from, like:
--
--     > Das Kapital
--       The Wealth of Nations
--   ...
--    j/k move · Enter feed · Esc back
--
-- `items` are the texts, `selected` the index of the highlighted one, `hint`
-- the help line at the bottom. If the list is too long, it scrolls so the
-- selected item is always visible. Returns the scene's lines and marks, and
-- the row the selected item is on.
function M.list_scene(items, selected, hint)
  local slots = M.scene_height - 3 -- a gap on top, a gap and the hint at the bottom
  local first = math.max(1, math.min(selected - slots + 1, #items - slots + 1))

  local lines, marks = { "" }, {}
  local selected_row = 0
  for i = first, math.min(#items, first + slots - 1) do
    local row = #lines
    if i == selected then
      local line, line_marks = join(row, { { "   " }, { "> " .. items[i], "EinaSelected" } })
      lines[#lines + 1] = line
      vim.list_extend(marks, line_marks)
      selected_row = row
    else
      lines[#lines + 1] = "     " .. items[i]
    end
  end
  while #lines < M.scene_height - 1 do
    lines[#lines + 1] = ""
  end
  local line, line_marks = join(#lines, { { " " .. hint, "EinaHint" } })
  lines[#lines + 1] = line
  vim.list_extend(marks, line_marks)
  return lines, marks, selected_row
end

-- Which corner a push goes toward, as a form name, or nil if it's straight
-- along one axis (then it doesn't point at any corner).
local function corner(econ, social)
  if econ == 0 or social == 0 then
    return nil
  end
  return (social > 0 and "authoritarian" or "libertarian") .. "-" .. (econ < 0 and "left" or "right")
end

-- A book's push as arrows, one per step: left/right first, then up/down.
-- e.g. econ -3, social 1 → "←←←↑" (3 left, 1 up toward authority).
local function arrows(book)
  return string.rep(book.econ < 0 and "←" or "→", math.abs(book.econ))
    .. string.rep(book.social > 0 and "↑" or "↓", math.abs(book.social))
end

-- The Books screen: every book with the direction it pushes eina, as arrows
-- coloured like the corner they point to. It takes the whole box below the
-- actions (see `full` in M.build).
--
--   ←←←↑ The Communist Manifesto
--   →↑↑↑ The Conservative Mind
--    b/Esc back
--
-- `books` is the book list; `top` is the first one to show, for scrolling
-- when there are more books than rows. Returns the scene's lines and marks.
-- How many books the Books screen shows at once: the whole box below the
-- actions, minus an empty row on top and the hint at the bottom.
function M.books_rows()
  return M.height - 1 - 2
end

function M.books_scene(books, top)
  local sprite = require("eina.sprite")
  local rows = M.books_rows()
  local width = 0 -- arrows are padded to the same width so the titles line up
  for _, book in ipairs(books) do
    width = math.max(width, vim.fn.strchars(arrows(book)))
  end

  -- A title too long for what's left of the row is shortened with "…".
  local room = M.width - 1 - width - 1 -- minus the margin, the arrows and a space
  local function fit(title)
    if vim.fn.strchars(title) <= room then
      return title
    end
    return vim.fn.strcharpart(title, 0, room - 1) .. "…"
  end

  local lines, marks = { "" }, {}
  for i = top, math.min(#books, top + rows - 1) do
    local book = books[i]
    local text = arrows(book)
    local pad = string.rep(" ", width - vim.fn.strchars(text))
    local color = sprite.marker_colors[corner(book.econ, book.social)]
    local line, line_marks = join(#lines, { { " " }, { text, nil }, { pad .. " " .. fit(book.title) } })
    if color then
      line_marks[#line_marks + 1] = { row = #lines, col = 1, end_col = 1 + #text, fg = color }
    end
    lines[#lines + 1] = line
    vim.list_extend(marks, line_marks)
  end
  while #lines < M.height - 2 do
    lines[#lines + 1] = ""
  end
  local hint = #books > rows and " j/k scroll · b/Esc back" or " b/Esc back"
  local line, line_marks = join(#lines, { { hint, "EinaHint" } })
  lines[#lines + 1] = line
  vim.list_extend(marks, line_marks)
  return lines, marks
end

-- Stats grid sizes: each corner (a form) is CORNER_COLS x CORNER_ROWS cells,
-- and the moderate plus between them is BAND_COLS wide and BAND_ROWS tall.
-- Up/down, eina's dot is half a row tall (it can sit in the top or bottom half
-- of a row), so each zone has twice as many places as it has rows: enough
-- that every possible meal visibly moves the dot.
local CORNER_COLS, BAND_COLS = 9, 11
local CORNER_ROWS, BAND_ROWS = 4, 4

-- Which cell a compass value falls in, counting from the negative end (left,
-- or freedom). The values in each zone are spread over that zone's cells, so
-- a cell is always in the same zone as the value it shows.
local function place(value, corner_cells, band_cells)
  local compass = require("eina.compass")
  local limit, moderate = compass.LIMIT, compass.MODERATE
  local corner_span = limit - moderate - 1 -- e.g. -10..-4 is 6 steps
  local function spread(steps, span, cells)
    return span == 0 and 0 or math.floor(steps * (cells - 1) / span + 0.5)
  end
  if value < -moderate then
    return spread(value + limit, corner_span, corner_cells)
  elseif value <= moderate then
    return corner_cells + spread(value + moderate, 2 * moderate, band_cells)
  else
    return corner_cells + band_cells + spread(value - moderate - 1, corner_span, corner_cells)
  end
end

-- Which grid row a social value is on, and whether it's the top half of that
-- row. Rows count from the top, and the top is authority (+), so it's flipped.
local function vertical(social)
  local grid_rows = 2 * CORNER_ROWS + BAND_ROWS
  local half = 2 * grid_rows - 1 - place(social, 2 * CORNER_ROWS, 2 * BAND_ROWS)
  return math.floor(half / 2), half % 2 == 0
end

-- The Stats screen: a map of the compass with eina as a dot. The shaded
-- corners are the 4 forms; the blank plus between them is moderate. It takes
-- the whole box below the actions (see `full` in M.build).
--
--          ▒▒▒▒▒▒▒▒▒ authority ▒▒▒▀▒▒▒▒▒
--    left               ·                     right
--          ▒▒▒▒▒▒▒▒▒  freedom  ▒▒▒▒▒▒▒▒▒
--
-- `position` is eina's compass position. Returns the scene's lines and marks.
function M.stats_scene(position)
  local grid_cols = 2 * CORNER_COLS + BAND_COLS
  local grid_rows = 2 * CORNER_ROWS + BAND_ROWS
  local left = math.floor((M.width - grid_cols) / 2) -- where the grid starts

  local dot_col = place(position.econ, CORNER_COLS, BAND_COLS)
  local dot_row, dot_on_top = vertical(position.social)
  -- The center (0, 0), where the "left" and "right" labels go too.
  local center_col = place(0, CORNER_COLS, BAND_COLS)
  local center_row = vertical(0)

  local lines, marks = {}, {}
  local function add(pieces)
    local line, line_marks = join(#lines, pieces)
    lines[#lines + 1] = line
    vim.list_extend(marks, line_marks)
  end

  -- "authority" and "freedom" go inside the blank plus, in its top and
  -- bottom rows, so the map doesn't need extra rows for them.
  local labels = { [0] = "authority", [grid_rows - 1] = "freedom" }

  -- Any rows the map doesn't need go on top, as space below the actions row.
  for _ = 1, M.height - 1 - grid_rows do
    add({})
  end
  for row = 0, grid_rows - 1 do
    local label = labels[row]
    local label_start = label and CORNER_COLS + math.floor((BAND_COLS - #label) / 2)
    local in_band_row = row >= CORNER_ROWS and row < CORNER_ROWS + BAND_ROWS
    local pieces = {}
    if row == center_row then
      pieces[1] = { string.rep(" ", left - 6) .. "left  ", "EinaHint" }
    else
      pieces[1] = { string.rep(" ", left) }
    end
    for col = 0, grid_cols - 1 do
      local in_band_col = col >= CORNER_COLS and col < CORNER_COLS + BAND_COLS
      if row == dot_row and col == dot_col then
        pieces[#pieces + 1] = { dot_on_top and "▀" or "▄", "EinaDot" }
      elseif row == center_row and col == center_col then
        pieces[#pieces + 1] = { "·", "EinaHint" }
      elseif label and col >= label_start and col < label_start + #label then
        pieces[#pieces + 1] = { label:sub(col - label_start + 1, col - label_start + 1), "EinaHint" }
      elseif in_band_row or in_band_col then
        pieces[#pieces + 1] = { " " }
      else
        pieces[#pieces + 1] = { "▒", "EinaZone" }
      end
    end
    if row == center_row then
      pieces[#pieces + 1] = { "  right", "EinaHint" }
    end
    add(pieces)
  end

  return lines, marks
end

-- Lays out the whole habitat around a scene (from pet_scene, list_scene or
-- stats_scene).
-- `status` holds the bar values, e.g. { mood = 100, satiety = 80 }.
-- With `full`, the scene takes the whole box below the actions, and the floor
-- and bars aren't drawn (the Stats map uses this to be taller).
-- Returns the habitat's lines and marks.
function M.build(scene_lines, scene_marks, status, full)
  local lines, marks = {}, {}
  local function add(pieces)
    local line, line_marks = join(#lines, pieces)
    lines[#lines + 1] = line
    vim.list_extend(marks, line_marks)
  end

  add(actions_pieces())

  local top = #lines
  vim.list_extend(lines, scene_lines)
  for _, mark in ipairs(scene_marks) do
    local moved = vim.deepcopy(mark)
    moved.row = mark.row + top
    marks[#marks + 1] = moved
  end

  if full then
    return lines, marks
  end

  add({ { string.rep(FLOOR, M.width), "EinaFloor" } })
  add(bar_pieces("Mood", status.mood, "EinaMood"))
  add({}) -- gap between the bars
  add(bar_pieces("Satiety", status.satiety, "EinaSatiety"))

  return lines, marks
end

return M
