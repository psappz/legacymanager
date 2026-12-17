-- Copilot 1.3.0: sorted by effort (no playing time shown), dungeons, raids, goal line, Hardcore teaser before 4 February
RANK[110298], RANK[110301] = 5, 5     -- Talented 5, Well Rested 5 (as on the test paladin)
ME.profs = { [171] = { 220, 225 } }    -- Alchemy 220/225
Login()
local chars = ns.db.chars
chars["Player-6943-0000BBBB"] = { guid = "Player-6943-0000BBBB", name = "Mira Frost", class = "MAGE", level = 24, xp = 30000, xpMax = 34000, rested = 0 }
chars["Player-6943-0000CCCC"] = { guid = "Player-6943-0000CCCC", name = "Brak Ironhide", class = "WARRIOR", level = 60, xp = 0, xpMax = 0 }
ns.Challenges.Invalidate()
local items = ns.Copilot.Suggestions("normal")
local lines = {}
for i, s in ipairs(items) do
  lines[#lines + 1] = string.format("%d %-28s %-10s %-9s %s | %s", i, s.ch.name, s.kind or "?", ns.Copilot.EffortLabel(s.effort), s.who or "", s.detail or "")
end
-- smallest effort first; every card has an effort class
local lastEffort = 0
for _, s in ipairs(items) do
  expect(s.effort and s.effort >= 1 and s.effort <= 3, "no effort class: " .. s.ch.name)
  expect((s.effort or 0) >= lastEffort, "not sorted by effort: " .. s.ch.name)
  lastEffort = s.effort or lastEffort
end
local byName = {}
for _, s in ipairs(items) do byName[s.ch.name] = s end
expect(byName["Novice Mage"] and byName["Novice Mage"].minutes, "mage 24 -> 25 missing")
expect(byName["Expert Alchemist"] and byName["Expert Alchemist"].minutes == 6, "alchemy 220 -> 225: 5 points x 1.2 min")
expect(byName["Novice Spelunker"] and byName["Novice Spelunker"].kind == "dungeon", "Spelunker card missing")
expect(byName["Novice Spelunker"].detail:find("Deadmines"), "Deadmines not named: " .. tostring(byName["Novice Spelunker"].detail))
expect(byName["Novice Spelunker"].who:find("Mira Frost"), "character not named: " .. tostring(byName["Novice Spelunker"].who))
expect(byName["Conqueror of the Lair"] and byName["Conqueror of the Lair"].effort == 2, "Onyxia card (medium effort) with a level-60 character")
expect(byName["Experienced Paladin"] and byName["Experienced Paladin"].minutes, "paladin 41 -> 45")
local goal = ns.Copilot.Goal("normal")
expect(goal:find("2 more points until every character can spend 16"), "goal: " .. goal)
expect(goal:find("smallest next step"), "goal without next step: " .. goal)
expect(not goal:find("≈"), "goal shows a time: " .. goal)
expect(ns.Copilot.HardcoreTeaser() ~= nil, "no Hardcore hint before 4 February")
expect(#ns.db.errors == 0, "errors: " .. (ns.db.errors[1] and ns.db.errors[1].msg or ""))
return Done(table.concat(lines, "\n") .. "\nGOAL: " .. goal)
