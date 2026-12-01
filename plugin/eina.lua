-- Neovim runs this file at startup. Keep it small: the plugin's code is only
-- loaded (require) the first time the command is used.
if vim.g.loaded_eina then
  return
end
vim.g.loaded_eina = true

-- :Eina              show or hide eina
-- :Eina feed <book>  feed eina a book
vim.api.nvim_create_user_command("Eina", function(opts)
  local title = opts.args:match("^feed%s+(.+)$")
  if title then
    require("eina").feed(title)
  elseif opts.args == "" then
    require("eina").toggle()
  else
    vim.notify("Usage: :Eina  or  :Eina feed <book>", vim.log.levels.WARN)
  end
end, {
  nargs = "*",
  desc = "Show or hide the eina pet, or feed it a book",
  -- Book titles have spaces, so complete against everything typed after
  -- "feed", not just the current word, and hand back the rest of the title.
  complete = function(arg_lead, cmd_line)
    local typed = cmd_line:match("^%S*%s+feed%s+(.*)$")
    if not typed then
      return vim.tbl_filter(function(sub)
        return sub:find(arg_lead, 1, true) == 1
      end, { "feed" })
    end
    local matches = {}
    for _, title in ipairs(require("eina").book_titles()) do
      if title:lower():sub(1, #typed) == typed:lower() then
        -- Only the part from the current word on gets replaced.
        matches[#matches + 1] = title:sub(#typed - #arg_lead + 1)
      end
    end
    return matches
  end,
})
