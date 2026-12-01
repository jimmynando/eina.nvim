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
M.actions = {
  { key = "f", label = "Feed" },
  { key = "b", label = "Books" },
  { key = "s", label = "Stats" },
  { key = "q", label = "Close" },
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

-- Lays out the whole habitat around a scene (from pet_scene or list_scene).
-- `status` holds the bar values, e.g. { mood = 100, satiety = 80 }.
-- Returns the habitat's lines and marks.
function M.build(scene_lines, scene_marks, status)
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

  add({ { string.rep(FLOOR, M.width), "EinaFloor" } })
  add(bar_pieces("Mood", status.mood, "EinaMood"))
  add({}) -- gap between the bars
  add(bar_pieces("Satiety", status.satiety, "EinaSatiety"))

  return lines, marks
end

return M
