-- The books eina can eat. Each one moves eina on the compass:
--   econ:   negative = left,    positive = right
--   social: negative = freedom, positive = authority
return {
  { title = "Das Kapital", econ = -2, social = 0 },
  { title = "The Wealth of Nations", econ = 2, social = 0 },
  { title = "Leviathan", econ = 0, social = 2 },
  { title = "On Liberty", econ = 0, social = -2 },
}
