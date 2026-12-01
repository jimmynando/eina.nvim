-- Where eina stands politically: two numbers from -10 to 10.
--   econ:   left (-10) to right (10)
--   social: freedom (-10) to authority (10)
-- Pure logic, no windows: positions in, positions and form names out.
local M = {}

M.LIMIT = 10 -- each axis stops here, so eina can't drift off forever
M.MODERATE = 3 -- within this distance of 0 on an axis counts as the middle

local function clamp(n)
  return math.max(-M.LIMIT, math.min(M.LIMIT, n))
end

M.start = { econ = 0, social = 0 }

-- Returns where eina ends up after eating `book`.
function M.feed(position, book)
  return {
    econ = clamp(position.econ + book.econ),
    social = clamp(position.social + book.social),
  }
end

-- Returns one of: "moderate", "authoritarian-left", "authoritarian-right",
-- "libertarian-left", "libertarian-right".
-- eina only takes a corner form once BOTH axes are past the middle; if
-- either one is still within MODERATE of 0, it stays moderate. That way
-- landing on a line (say econ 0, social 6) never has to pick a side.
function M.form(position)
  local econ, social = position.econ, position.social
  if math.abs(econ) <= M.MODERATE or math.abs(social) <= M.MODERATE then
    return "moderate"
  end
  local vertical = social > 0 and "authoritarian" or "libertarian"
  local horizontal = econ < 0 and "left" or "right"
  return vertical .. "-" .. horizontal
end

return M
