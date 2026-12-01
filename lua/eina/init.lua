local books = require("eina.books")
local compass = require("eina.compass")
local habitat = require("eina.habitat")
local highlight = require("eina.highlight")
local needs = require("eina.needs")
local render = require("eina.render")
local sprite = require("eina.sprite")
local storage = require("eina.storage")

local M = {}

local saved = storage.load() or {}

local PET_MS = 1000 -- how long the marker stays red after a pet

local state = {
  buf = nil,
  win = nil,
  width = 0,
  height = 0,
  -- Bar values from 0 to 100, as they were at `updated_at` (a time in
  -- seconds). They drain from there; catch_up() brings them to now.
  status = needs.restore(saved.status),
  -- An old save file without a time starts draining from now.
  updated_at = type(saved.updated_at) == "number" and saved.updated_at or os.time(),
  petted = false, -- whether the marker is red right now, after a pet
  pet_id = 0, -- counts pets, so only the latest pet's timer ends the red
  -- Where eina is on the compass: picked up from the saved file, or the
  -- middle the very first time.
  compass = compass.restore(saved.compass),
  timer = nil, -- plays the animation while the window is open
  step = 1, -- which step of sprite.animation is showing
  frame = "idle", -- the face showing right now
  shift = 0, -- how far eina is from the middle right now
  -- What the habitat shows: "pet" (eina), "feed" (the book list to pick
  -- from), "books" (each book with its direction) or "stats" (the compass map).
  screen = "pet",
  selected = 1, -- the highlighted book in the feed list
  books_top = 1, -- the first book shown on the Books screen, for scrolling
  prev_win = nil, -- where your cursor was before entering eina, to go back
}

-- Drains the bars for the time that passed since they were last updated,
-- including while Neovim was closed.
local function catch_up()
  local now = os.time()
  state.status = needs.drain(state.status, now - state.updated_at)
  state.updated_at = now
end

-- Writes everything eina remembers to the save file, with the time, so the
-- bars can keep draining from there next time.
local function save()
  storage.save({ compass = state.compass, status = state.status, updated_at = state.updated_at })
end

local BORDER = 2 -- the border adds one cell on each side

-- Center of the screen. `width` and `height` are the inside of the box;
-- the border comes on top.
local function position(width, height)
  return {
    relative = "editor",
    row = math.max(0, math.floor((vim.o.lines - (height + BORDER)) / 2)),
    col = math.max(0, math.floor((vim.o.columns - (width + BORDER)) / 2)),
  }
end

local function window_config(width, height)
  return vim.tbl_extend("force", position(width, height), {
    width = width,
    height = height,
    border = "rounded",
    title = " eina ",
    title_pos = "left",
    style = "minimal",
    noautocmd = true,
    zindex = 50,
  })
end

function M.is_open()
  return state.win ~= nil and vim.api.nvim_win_is_valid(state.win)
end

local function is_inside()
  return M.is_open() and vim.api.nvim_get_current_win() == state.win
end

-- The cursor would sit on top of eina, so it's hidden while it's in eina's
-- window: 'guicursor' is pointed at a see-through color, and put back after.
local saved_guicursor = nil

local function hide_cursor()
  if saved_guicursor == nil then
    saved_guicursor = vim.o.guicursor
    vim.o.guicursor = "a:EinaHiddenCursor"
  end
end

local function show_cursor()
  if saved_guicursor ~= nil then
    vim.o.guicursor = saved_guicursor
    saved_guicursor = nil
  end
end

-- Fills the buffer with the whole habitat, showing the current screen.
local function draw()
  catch_up() -- so the bars on screen are up to date
  local scene_lines, scene_marks, cursor_row
  if state.screen == "feed" then
    local titles = M.book_titles()
    scene_lines, scene_marks, cursor_row =
      habitat.list_scene(titles, state.selected, "j/k move · Enter feed · Esc back")
  elseif state.screen == "books" then
    scene_lines, scene_marks = habitat.books_scene(books, state.books_top)
  elseif state.screen == "stats" then
    scene_lines, scene_marks = habitat.stats_scene(state.compass)
  else
    -- Add the headroom above eina's head, where the marker goes.
    local frame = sprite.frames[state.frame]
    local rows = {}
    for _ = 1, sprite.headroom do
      rows[#rows + 1] = string.rep(".", #frame[1])
    end
    vim.list_extend(rows, frame)
    -- The marker on eina's ears: red right after a pet, otherwise the colour
    -- of eina's form (moderate has none, so no marker).
    local color = state.petted and sprite.marker_colors.petted
      or sprite.marker_colors[compass.form(state.compass)]
    if color then
      local marker = vim.tbl_map(function(row)
        return (row:gsub("o", color))
      end, sprite.marker)
      rows = render.overlay(rows, marker)
    end
    local sprite_lines, sprite_marks = render.to_lines(rows)
    local sprite_width = vim.fn.strdisplaywidth(sprite_lines[1])
    local x = math.floor((habitat.width - sprite_width) / 2) + state.shift
    x = math.max(0, math.min(x, habitat.width - sprite_width)) -- stay inside the box
    scene_lines, scene_marks = habitat.pet_scene(sprite_lines, sprite_marks, x)
  end
  -- The Books and Stats screens use the whole box, without the bars.
  local full = state.screen == "books" or state.screen == "stats"
  local lines, marks = habitat.build(scene_lines, scene_marks, state.status, full)

  vim.bo[state.buf].modifiable = true
  vim.api.nvim_buf_set_lines(state.buf, 0, -1, false, lines)
  vim.bo[state.buf].modifiable = false
  highlight.apply(state.buf, marks, sprite.palette)

  -- Park the cursor on the picked book, or on the actions row. It's hidden,
  -- but this keeps it from landing somewhere odd if hiding isn't supported.
  local row = cursor_row and (cursor_row + 2) or 1 -- +1 for the actions row, +1 because rows count from 1
  vim.api.nvim_win_set_cursor(state.win, { row, 0 })
end

local function stop_animation()
  if state.timer then
    state.timer:stop()
    state.timer:close()
    state.timer = nil
  end
end

-- Shows the current step of the animation, then sets the timer to show the
-- next one after this step's `ms`. The timer fires once per step, because
-- each step can last a different time.
local function play()
  if not M.is_open() then
    stop_animation() -- the window was closed some other way (e.g. :only)
    return
  end
  local step = sprite.animation[state.step]
  state.frame, state.shift = step.frame, step.shift or 0
  draw()
  state.step = state.step % #sprite.animation + 1 -- after the last, back to 1
  -- The timer calls back from outside Neovim's main loop, where most of
  -- Neovim's functions can't be used; schedule_wrap moves the call back in.
  state.timer:start(step.ms, 0, vim.schedule_wrap(play))
end

local function show(screen)
  state.screen = screen
  draw()
end

-- The action keys. They only exist in eina's buffer, so they never get in
-- the way of your normal editing.
local function set_keys()
  local function map(key, action)
    vim.keymap.set("n", key, action, { buffer = state.buf, nowait = true, silent = true })
  end
  local function move(by)
    return function()
      if state.screen == "feed" then
        state.selected = math.max(1, math.min(#books, state.selected + by))
        draw()
      elseif state.screen == "books" then
        local rows = habitat.books_rows() -- as many books as the Books screen shows
        state.books_top = math.max(1, math.min(#books - rows + 1, state.books_top + by))
        draw()
      end
    end
  end

  map("f", function()
    state.selected = 1
    show("feed")
  end)
  map("p", function()
    M.pet()
  end)
  map("b", function()
    state.books_top = 1
    show(state.screen == "books" and "pet" or "books")
  end)
  map("s", function()
    show(state.screen == "stats" and "pet" or "stats")
  end)
  map("q", M.close)
  map("<Esc>", function()
    if state.screen ~= "pet" then
      show("pet")
    else
      M.close()
    end
  end)
  map("j", move(1))
  map("<Down>", move(1))
  map("k", move(-1))
  map("<Up>", move(-1))
  map("<CR>", function()
    if state.screen == "feed" then
      M.feed(books[state.selected].title)
      show("pet")
    end
  end)
end

-- Opens eina and puts your cursor in it.
function M.open()
  if M.is_open() then
    return
  end

  state.prev_win = vim.api.nvim_get_current_win()
  state.width = habitat.width
  state.height = habitat.height
  state.screen = "pet"
  state.buf = vim.api.nvim_create_buf(false, true) -- unlisted scratch buffer
  vim.bo[state.buf].bufhidden = "wipe"

  state.win = vim.api.nvim_open_win(state.buf, true, window_config(state.width, state.height))
  -- Use the editor background instead of the float's, so the pet blends in.
  vim.wo[state.win].winhighlight = "NormalFloat:Normal"
  -- A line that's ever too long gets cut at the edge instead of wrapping onto
  -- the next row and pushing the layout down.
  vim.wo[state.win].wrap = false

  set_keys()
  -- Hide the cursor while it's in eina's window, show it again when it
  -- leaves (by closing eina, or jumping to another window with <C-w>).
  hide_cursor()
  vim.api.nvim_create_autocmd("WinEnter", { buffer = state.buf, callback = hide_cursor })
  vim.api.nvim_create_autocmd({ "WinLeave", "BufWipeout" }, { buffer = state.buf, callback = show_cursor })

  stop_animation() -- in case a timer from a window closed with :only is left
  state.timer = vim.uv.new_timer()
  state.step = 1
  play()
end

-- Closes eina and puts your cursor back where it was.
function M.close()
  stop_animation()
  show_cursor()
  state.petted = false
  if is_inside() and state.prev_win and vim.api.nvim_win_is_valid(state.prev_win) then
    vim.api.nvim_set_current_win(state.prev_win)
  end
  if M.is_open() then
    vim.api.nvim_win_close(state.win, true)
  end
  state.win, state.buf = nil, nil
end

-- Closed: open it. Open but you're elsewhere: jump into it. Inside: close it.
function M.toggle()
  if not M.is_open() then
    M.open()
  elseif not is_inside() then
    state.prev_win = vim.api.nvim_get_current_win()
    vim.api.nvim_set_current_win(state.win)
  else
    M.close()
  end
end

-- Pets eina: raises mood and turns the marker on its ears red for a moment.
-- Petting again while it's red keeps it red for another PET_MS.
function M.pet()
  catch_up()
  state.status = needs.pet(state.status)
  save()
  if not M.is_open() then
    return
  end
  state.screen = "pet" -- petting from the book list or Stats goes back to eina
  state.petted = true
  state.pet_id = state.pet_id + 1
  local id = state.pet_id
  draw()
  vim.defer_fn(function()
    if id == state.pet_id and M.is_open() then -- skip if petted again since
      state.petted = false
      draw()
    end
  end, PET_MS)
end

-- Titles of every book eina can eat, for completing `:Eina feed`.
function M.book_titles()
  return vim.tbl_map(function(book)
    return book.title
  end, books)
end

-- "+2", "-4" or "0", for messages.
local function signed(n)
  return n == 0 and "0" or ("%+d"):format(n)
end

-- Feeds eina the book with this title (any capitalization): it fills
-- satiety and moves eina on the compass, then says where it landed. A full
-- eina refuses the book. Used by the [f] Feed list and by `:Eina feed`.
function M.feed(title)
  for _, book in ipairs(books) do
    if book.title:lower() == vim.trim(title):lower() then
      catch_up()
      if needs.is_full(state.status) then
        vim.notify(("eina is full and won't eat %s"):format(book.title))
        return
      end
      state.compass = compass.feed(state.compass, book)
      state.status = needs.feed(state.status)
      save()
      if M.is_open() then
        draw() -- show the fuller satiety bar right away
      end
      vim.notify(("eina ate %s → econ %s, social %s (%s)"):format(
        book.title,
        signed(state.compass.econ),
        signed(state.compass.social),
        compass.form(state.compass)
      ))
      return
    end
  end
  vim.notify(
    ("eina doesn't know %q. Books: %s"):format(title, table.concat(M.book_titles(), ", ")),
    vim.log.levels.WARN
  )
end

-- Stay centered when the terminal is resized. Registered once, when the
-- module loads, so it can't pile up; it does nothing while the pet is closed.
vim.api.nvim_create_autocmd("VimResized", {
  group = vim.api.nvim_create_augroup("eina_window", { clear = true }),
  callback = function()
    if M.is_open() then
      vim.api.nvim_win_set_config(state.win, position(state.width, state.height))
    end
  end,
})

return M
