-- The books eina can eat. Each one moves eina on the compass:
--   econ:   negative = left,    positive = right
--   social: negative = freedom, positive = authority
-- Every book moves eina 4 steps in total: 3 on the axis it's mostly about,
-- and 1 on the other.
return {
  -- Left
  { title = "The Communist Manifesto", econ = -3, social = 1 },
  { title = "Capital in the Twenty-First Century", econ = -3, social = 1 },
  { title = "The Shock Doctrine", econ = -3, social = -1 },

  -- Right (conservative)
  { title = "Reflections on the Revolution in France", econ = 1, social = 3 },
  { title = "The Conservative Mind", econ = 1, social = 3 },
  { title = "How to Be a Conservative", econ = 1, social = 3 },

  -- Libertarian / classical liberal
  { title = "The Law", econ = 3, social = -1 },
  { title = "The Road to Serfdom", econ = 1, social = -3 },
  { title = "Capitalism and Freedom", econ = 3, social = -1 },

  -- Center / liberal
  { title = "On Liberty", econ = 1, social = -3 },
  { title = "Liberalism and Its Discontents", econ = -1, social = -3 },
  { title = "The Righteous Mind", econ = 1, social = -3 },
}
