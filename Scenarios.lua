local ADDON, ns = ...
local U, CH = ns.U, ns.Challenges
local SC = {}
ns.Scenarios = SC

-- Test scenarios for in-game checks and screenshots (developer build only: the packager leaves
-- this file out). /lm scenario <name>; /lm scenario off restores the real data.
--   cap   – 18 points earned, 2 free: goal logic beyond the spending limit
--   lvl59 – the character counts as level 59: Talented, its reset deficit, the build view
--   hc    – Hardcore character with three Hardcore challenges (levels 10, 20, 30)
--   hcnew – normal character, Hardcore challenges in the client: the "start a Hardcore character" card

local FAKE_HC = {
  { id = -10, level = 10, name = "[Test] Hardcore: Level 10" },
  { id = -20, level = 20, name = "[Test] Hardcore: Level 20" },
  { id = -30, level = 30, name = "[Test] Hardcore: Level 30" },
}

local origScan = CH.Scan
function CH.Scan()
  local list = origScan()
  local s = ns.scenario
  if s and s.fakeHardcore and #CH.Hardcore() == 0 then
    for _, f in ipairs(FAKE_HC) do
      local ch = { id = f.id, name = f.name, desc = "", level = f.level, points = 1, completed = false,
        kind = "hardcore", hardcore = true, crit = { total = 0, done = 0, missing = {}, items = {} } }
      list[#list + 1] = ch
      CH.byID[ch.id] = ch
    end
  end
  return list
end

local SCENARIOS = {
  cap = { earned = 18, free = 2 },
  lvl59 = { level = 59 },
  hc = { hardcore = true, fakeHardcore = true },
  hcnew = { hardcore = false, fakeHardcore = true },
}

function SC.Run(name)
  name = (name or ""):lower()
  if name == "" or name == "off" then
    ns.scenario = nil
    U.Print("Scenario off – real data again.")
  elseif SCENARIOS[name] then
    ns.scenario = SCENARIOS[name]
    U.Print("Scenario \"" .. name .. "\" active. /lm scenario off ends it.")
  else
    U.Print("Scenarios: cap, lvl59, hc, hcnew, off")
    return
  end
  CH.Invalidate()
  ns.UICopilot.DataChanged()
  ns.UILegacy.RefreshAll()
end
