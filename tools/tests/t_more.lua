-- Migration from "First-Realm", time played, goal beyond the limit, scenarios, tracking, reminders
LegacyManagerDB = { version = 2, chars = { ["Pala-"] = { name = "Pala", class = "PALADIN", level = 40, profs = {} },
  ["Pala-Other"] = { name = "Pala", class = "MAGE", level = 12 } } }
Login()
local chars = ns.db.chars
expect(chars["Pala-"] == nil and chars[ME.guid] ~= nil, "old entry not moved to the GUID")
expect(chars["Pala-Other"] ~= nil, "another character with the same first name was taken")
-- time played: two answers 40 minutes apart, 20000 XP in between -> 30000 XP/h
Fire("TIME_PLAYED_MSG", 297598, 1194)
ME.xp = ME.xp + 20000
CLOCK = CLOCK + 10
Fire("TIME_PLAYED_MSG", 297598 + 2400, 3594)
local rate = ns.Data.XPPerHour(chars[ME.guid])
expect(rate and math.abs(rate - 30000) < 1, "XP per hour: " .. tostring(rate))
-- beyond the spending limit the goal is the next reward
EARNED = 18
local goal = ns.Copilot.Goal("normal")
expect(goal:find("Every character can spend 16 points. Next goal: Spectral Bear Cub %(25%) %– 7 more"), "goal: " .. goal)
EARNED = 14
-- scenario hcnew: the Hardcore shortcut card, only one
ns.Scenarios.Run("hcnew")
local items = ns.Copilot.Suggestions("normal")
local hc = 0
for _, s in ipairs(items) do if s.kind == "hardcore" then hc = hc + 1 expect(s.shortcut and s.ch.level == 10, "shortcut should be level 10") end end
expect(hc == 1, "Hardcore cards: " .. hc)
expect(ns.Copilot.HardcoreTeaser() == nil, "teaser while Hardcore challenges exist")
-- scenario hc: Hardcore view with the current character as Hardcore
ns.Scenarios.Run("hc")
local hv = ns.Copilot.Suggestions("hardcore")
local hcItems = 0
for _, s in ipairs(hv) do if s.kind == "hardcore" then hcItems = hcItems + 1 end end
expect(hcItems == 0, "level 41 Hardcore char has levels 10-30 done") -- all three below 41
expect(not chars[ME.guid].hardcore, "scenario leaked into saved data")
ns.Scenarios.Run("off")
-- tracking and reminder
ns.Tracker.Toggle(62031)
expect(ns.Tracker.IsTracked(62031), "not tracked")
ns.Tracker.Refresh()
expect(ns.Tracker.frame and ns.Tracker.frame:IsShown(), "tracking box not shown")
ns.Tracker.Remember(62031, chars["Pala-Other"])  -- no GUID: nothing
expect(next(ns.db.remind) == nil, "reminder without GUID")
ns.db.remind[ME.guid] = { id = 62031 }
ns.Tracker.RemindOnLogin()
expect(ns.db.remind[ME.guid] == nil, "reminder not used up")
expect(PRINTS[#PRINTS]:find("Novice Spelunker"), "reminder not printed: " .. tostring(PRINTS[#PRINTS]))
-- free points reminder at login
local found = false
for _, l in ipairs(PRINTS) do if l:find("free Legacy points") then found = true end end
expect(found, "no free points reminder")
-- copilot panel refresh in copilot mode
ns.UICopilot.Attach()
ns.db.panelMode = "copilot"
ns.UICopilot.Refresh()
local p = ns.UICopilot.panel
expect(p.cards[1]:IsShown() and p.cards[1].time:GetText(), "first card without time")
expect(#ns.db.errors == 0, "errors: " .. (ns.db.errors[1] and ns.db.errors[1].where .. " " .. ns.db.errors[1].msg or ""))
return Done("more ok · goal: " .. goal)
