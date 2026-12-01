-- Colors the rendered sprite: one highlight group per fg/bg combination,
-- applied to the buffer with extmarks.
local M = {}

M.ns = vim.api.nvim_create_namespace("eina")

-- Every group we've defined, so we can restore them after :colorscheme
-- (switching colorschemes clears highlight groups it doesn't know about).
local defined = {}

-- Colors for the rest of the habitat, borrowed from the colorscheme so they
-- fit any theme. `default = true` lets users override them with their own
-- highlight of the same name.
local habitat_colors = {
  EinaFloor = "FloatBorder", -- floor matches the border
  EinaKey = "Special", -- the [f] in "[f] Feed"
  EinaMood = "DiagnosticOk", -- green
  EinaSatiety = "DiagnosticInfo", -- blue
  EinaLow = "DiagnosticError", -- red, for bars below 30%
  EinaBarEmpty = "NonText", -- dim, for the empty part of a bar
  EinaSelected = "PmenuSel", -- the picked item in a list
  EinaHint = "Comment", -- the help line under a list, and the Stats labels
  EinaZone = "NonText", -- the shaded corners on the Stats grid
  EinaDot = "Special", -- eina's dot on the Stats grid
}
for name, target in pairs(habitat_colors) do
  defined[name] = { link = target, default = true }
  vim.api.nvim_set_hl(0, name, defined[name])
end

-- A fully see-through cursor, used to hide the cursor while it's in eina's
-- window (see init.lua).
defined.EinaHiddenCursor = { blend = 100, nocombine = true }
vim.api.nvim_set_hl(0, "EinaHiddenCursor", defined.EinaHiddenCursor)

vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("eina_highlight", { clear = true }),
  callback = function()
    for name, spec in pairs(defined) do
      vim.api.nvim_set_hl(0, name, spec)
    end
  end,
})

-- Group names can't contain characters like "#", so use their byte codes:
-- "#" on top of "o" -> EinaFg35Bg111.
local function group_for(palette, fg, bg)
  local name = "EinaFg" .. fg:byte() .. (bg and ("Bg" .. bg:byte()) or "")
  local spec = { fg = palette[fg], bg = bg and palette[bg] or nil }
  defined[name] = spec
  vim.api.nvim_set_hl(0, name, spec)
  return name
end

function M.apply(buf, marks, palette)
  vim.api.nvim_buf_clear_namespace(buf, M.ns, 0, -1)
  for _, mark in ipairs(marks) do
    vim.api.nvim_buf_set_extmark(buf, M.ns, mark.row, mark.col, {
      end_col = mark.end_col,
      -- A mark either names its group directly, or gets one from its colors.
      hl_group = mark.group or group_for(palette, mark.fg, mark.bg),
    })
  end
end

return M
