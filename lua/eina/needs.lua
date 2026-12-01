-- eina's two bars, mood and satiety, from 0 to 100. Both drain over time,
-- even while Neovim is closed; petting raises mood and books raise satiety.
-- Pure logic, no windows: bar values in, bar values out.
local M = {}

M.DRAIN_SECONDS = 24 * 60 * 60 -- a full bar empties in one day (~4% an hour)
M.PET = 10 -- how much one pet raises mood
M.FEED = 25 -- how much one book raises satiety

local function clamp(n)
  return math.max(0, math.min(100, n))
end

-- Turns saved bar values back into valid ones: anything missing or odd
-- becomes 100 (full), and everything stays between 0 and 100.
function M.restore(saved)
  saved = type(saved) == "table" and saved or {}
  local function percent(n)
    return type(n) == "number" and clamp(n) or 100
  end
  return { mood = percent(saved.mood), satiety = percent(saved.satiety) }
end

-- Returns the bars after `seconds` have passed. Going back in time (e.g. the
-- computer's clock was changed) drains nothing.
function M.drain(status, seconds)
  local lost = math.max(0, seconds) * 100 / M.DRAIN_SECONDS
  return { mood = clamp(status.mood - lost), satiety = clamp(status.satiety - lost) }
end

-- Full means the satiety bar shows 100%. The bars keep draining, so an
-- exact 100 would only last a split second after a meal.
function M.is_full(status)
  return status.satiety >= 99.5
end

function M.pet(status)
  return { mood = clamp(status.mood + M.PET), satiety = status.satiety }
end

function M.feed(status)
  return { mood = status.mood, satiety = clamp(status.satiety + M.FEED) }
end

return M
