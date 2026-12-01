-- Saves eina's state to a small JSON file, so it remembers what it ate after
-- Neovim restarts. The file lives in Neovim's data folder, usually
-- ~/.local/share/nvim/eina.json.
local M = {}

M.path = vim.fn.stdpath("data") .. "/eina.json"

-- Bump this if the file's shape ever changes, so old files can be upgraded.
local VERSION = 1

-- Returns the saved state, or nil if there's no file yet. A broken file is
-- reported once and treated as no file, so eina starts fresh instead of
-- crashing.
function M.load()
  local file = io.open(M.path, "r")
  if not file then
    return nil
  end
  local text = file:read("*a")
  file:close()

  local ok, data = pcall(vim.json.decode, text)
  if not ok or type(data) ~= "table" then
    vim.notify("eina: couldn't read " .. M.path .. ", starting fresh", vim.log.levels.WARN)
    return nil
  end
  return data
end

-- Writes `data` (a table) to the file, replacing what was there.
function M.save(data)
  data.version = VERSION
  vim.fn.mkdir(vim.fn.fnamemodify(M.path, ":h"), "p") -- the folder may not exist yet
  local file, err = io.open(M.path, "w")
  if not file then
    vim.notify("eina: couldn't save to " .. M.path .. ": " .. err, vim.log.levels.WARN)
    return
  end
  file:write(vim.json.encode(data))
  file:close()
end

return M
