local ADDON, ns = ...
local U, D, CH, LG = ns.U, ns.Data, ns.Challenges, ns.Legacy
local CP = {}
ns.Copilot = CP

-- The copilot ranks open challenges by effort: small, medium or large (1.3.0; before it was the
-- share of the milestone bracket). It shows no playing time: for professions, dungeons, raids and
-- PvP there is no sound basis for one. What is left is shown in its own unit instead (levels and
-- rested XP, skill points, dungeons, raids, weeks). Internally a rough number of minutes still
-- ranks the cards within an effort class: levels from the character's own XP per hour (learned
-- from time played, rested XP counted), the rest from rough values below. Characters are known
-- after one login with LegacyManager.

local MIN_PER_SKILL_POINT = 1.2   -- crafting incl. buying materials, rough (ranking only)
local MIN_PER_DUNGEON = 45        -- a run at the right level
local MIN_PER_DUNGEON_OVER = 20   -- a run 10+ levels above the dungeon
local MIN_PER_RAID = 180
local MIN_PER_ONYXIA = 120       -- a raid is never a small step

-- Points earned on Hardcore also count for normal characters, not the other way round:
-- the normal view uses every character, the Hardcore view only Hardcore characters.
function CP.IsHardcore(c)
  if c.hardcore then return true end
  return ns.scenario and ns.scenario.hardcore and c.guid ~= nil and c.guid == UnitGUID("player") or false
end

function CP.Chars(view)
  local out = {}
  for _, c in pairs(ns.db and ns.db.chars or {}) do
    if view ~= "hardcore" or CP.IsHardcore(c) then out[#out + 1] = c end
  end
  return out
end

local function levelFloat(c)
  local frac = (c.xpMax and c.xpMax > 0) and (c.xp or 0) / c.xpMax or 0
  return (c.level or 1) + frac
end

function CP.RestedPct(c)
  if not c.xpMax or c.xpMax <= 0 then return 0 end
  return math.floor((c.rested or 0) / c.xpMax * 100 + 0.5)
end

function CP.ToLevelUpPct(c)
  if not c.xpMax or c.xpMax <= 0 then return 0 end
  return math.max(0, math.ceil((1 - (c.xp or 0) / c.xpMax) * 100))
end

-- Typical XP per hour at a level when the character has no own measurement yet:
-- about 1 hour per level at 10, 2.8 hours at 40, 3.7 hours at 55.
local function defaultRate(level)
  level = math.max(1, math.min(59, level or 1))
  return (D.XPToLevel(level) or 1000) / (0.4 + level * 0.06)
end

-- Minutes of play for character c to reach `target`, and whether the rate is measured.
function CP.LevelMinutes(c, target)
  local need = D.XPNeeded(c.level or 1, c.xp or 0, target)
  if need <= 0 then return 0, true end
  local rested = math.min(c.rested or 0, need / 2) -- rested XP doubles kill XP until it is used up
  local rate = D.XPPerHour(c)
  local measured = rate ~= nil
  rate = rate or defaultRate(c.level)
  return (need - rested) / rate * 60, measured
end

-- Best character of a class below the target level (least time), or nil.
function CP.BestOfClass(chars, classFile, target)
  local best, bestMin
  for _, c in ipairs(chars) do
    if c.class == classFile and (c.level or 0) < target then
      local m = CP.LevelMinutes(c, target)
      if not bestMin or m < bestMin then best, bestMin = c, m end
    end
  end
  return best, bestMin
end

function CP.BestOfProf(chars, skill, req)
  local best, bestRank
  for _, c in ipairs(chars) do
    local p = c.profs and c.profs[skill]
    if p and p.rank < req and (not bestRank or p.rank > bestRank) then best, bestRank = c, p.rank end
  end
  return best, bestRank
end

local function previousMilestone(list, ch, field, floor)
  local prev = floor
  for _, other in ipairs(list) do
    local v = other[field]
    if v and v < ch[field] and v > prev then prev = v end
  end
  return prev
end

local function profName(skill)
  return (C_TradeSkillUI and U.Try(C_TradeSkillUI.GetTradeSkillDisplayName, skill)) or tostring(skill)
end
CP.ProfName = profName

local function shortName(c) return (c.name or "?") end

-- Dungeon challenge: missing dungeons, and for each the character who can do it soonest.
local function forDungeons(ch, chars)
  local L = ns.L
  local missing, minutes, names, nobody = {}, 0, {}, 0
  for _, it in ipairs(ch.crit.items) do
    if not it.done and it.text then
      local low, high = CH.DungeonLevel(it.text)
      local who
      if low then
        for _, c in ipairs(chars) do
          if (c.level or 0) >= low and (not who or math.abs((c.level or 0) - high) < math.abs((who.level or 0) - high)) then who = c end
        end
      end
      missing[#missing + 1] = { text = it.text, who = who, low = low }
      if who then
        minutes = minutes + (((who.level or 0) >= (high or 60) + 10) and MIN_PER_DUNGEON_OVER or MIN_PER_DUNGEON)
        names[#names + 1] = it.text
      else
        nobody = nobody + 1
      end
    end
  end
  if #missing == 0 then return nil end
  local first = missing[1]
  for _, m in ipairs(missing) do if m.who then first = m break end end
  -- the character goes in the upper line, the dungeons in the lower one (full names are long)
  local who = first.who and L.CP_DUNGEON_WHO:format(shortName(first.who), first.who.level or 0)
    or L.CP_DUNGEON_NOBODY:format(first.low or 60)
  local pct = ch.crit.total > 0 and ch.crit.done / ch.crit.total or 0
  local detail = #missing == 1 and (L.CP_DUNGEON_LEFT_ONE .. ": " .. first.text) or L.CP_DUNGEONS_LEFT:format(#missing)
  if #missing > 1 then
    local shown = {}
    for i = 1, math.min(3, #names) do shown[i] = names[i] end
    detail = detail .. " · " .. L.CP_MISSING:format(table.concat(shown, ", ") .. (#names > 3 and " …" or ""))
  end
  return { ch = ch, pct = pct, who = who, detail = detail,
    minutes = nobody == 0 and minutes or nil, char = first.who, kind = "dungeon" }
end

-- Raid challenge: only with a level-60 character
local function forRaid(ch, chars)
  local L = ns.L
  local best
  for _, c in ipairs(chars) do
    if (c.level or 0) >= D.MAX_LEVEL then best = best or c end
  end
  if not best then return nil end
  local cr = ch.crit
  local left = cr.total > 0 and (cr.total - cr.done) or 1
  local pct = cr.total > 0 and cr.done / cr.total or 0
  local detail = cr.total > 0 and L.CP_RAID_LEFT:format(left, cr.total) or L.CP_RAID_ONE
  return { ch = ch, pct = pct, who = L.CP_RAID_WHO:format(shortName(best)), detail = detail,
    minutes = cr.total > 0 and MIN_PER_RAID or MIN_PER_ONYXIA, char = best, kind = "raid" }
end

-- Hardcore challenge (a level on a Hardcore character)
local function forHardcore(ch, chars, view)
  local L = ns.L
  if not ch.level then return nil end
  local best, bestMin
  for _, c in ipairs(chars) do
    -- a Hardcore character already past the level: the point is on its way, no card
    if CP.IsHardcore(c) and (c.level or 0) >= ch.level then return nil end
  end
  for _, c in ipairs(chars) do
    if CP.IsHardcore(c) and (c.level or 0) < ch.level then
      local m = CP.LevelMinutes(c, ch.level)
      if not bestMin or m < bestMin then best, bestMin = c, m end
    end
  end
  if best then
    return { ch = ch, pct = levelFloat(best) / ch.level, char = best, minutes = bestMin, kind = "hardcore",
      who = shortName(best) .. " · " .. L.CP_LEVEL:format(best.level or 1, ch.level),
      detail = L.CP_HC_ALL }
  end
  -- no Hardcore character yet: the shortcut "start one"
  local m = D.XPNeeded(1, 0, ch.level) / defaultRate(math.max(1, math.floor(ch.level / 2))) * 60
  return { ch = ch, pct = 0, minutes = m, kind = "hardcore", shortcut = true,
    who = L.CP_HC_NEW:format(ch.level), detail = L.CP_HC_ALL }
end

-- One suggestion for a challenge, or nil when nobody known is working towards it.
function CP.ForChallenge(ch, chars, view)
  if ch.completed then return nil end
  local L = ns.L
  if ch.kind == "class" then
    local c, minutes = CP.BestOfClass(chars, ch.class, ch.level)
    if not c then return nil end
    local start = previousMilestone(CH.ClassMilestones(ch.class), ch, "level", 1)
    -- Only the next open milestone: below the previous one, the earlier challenge comes first.
    if (c.level or 1) < start then return nil end
    local _, measured = CP.LevelMinutes(c, ch.level)
    return {
      ch = ch, char = c, pct = (levelFloat(c) - start) / math.max(1, ch.level - start), minutes = minutes,
      measured = measured, kind = "class",
      who = shortName(c) .. " · " .. L.CP_LEVEL:format(c.level or 1, ch.level),
      detail = (CP.ToLevelUpPct(c) < 50 and L.CP_LEVELUP or L.CP_LEVELUP_FAR):format(CP.ToLevelUpPct(c), CP.RestedPct(c)),
    }
  elseif ch.kind == "prof" then
    local c, rank = CP.BestOfProf(chars, ch.skill, ch.skillReq)
    if not c then return nil end
    local start = previousMilestone(CH.ProfMilestones(ch.skill), ch, "skillReq", 0)
    if rank < start then return nil end
    return {
      ch = ch, char = c, pct = (rank - start) / math.max(1, ch.skillReq - start), kind = "prof",
      minutes = (ch.skillReq - rank) * MIN_PER_SKILL_POINT,
      who = shortName(c) .. " · " .. profName(ch.skill),
      detail = L.CP_SKILL_LEFT:format(ch.skillReq - rank) .. " · " .. rank .. "/" .. ch.skillReq,
    }
  elseif ch.kind == "dungeon" then
    return forDungeons(ch, chars)
  elseif ch.kind == "raid" then
    return forRaid(ch, chars)
  elseif ch.kind == "hardcore" then
    return forHardcore(ch, chars, view)
  else
    local cr = ch.crit
    local pct, detail
    if cr.total == 1 and cr.items[1] and (cr.items[1].req or 0) > 1 then
      local it = cr.items[1]
      pct = (it.qty or 0) / it.req
      detail = L.CP_CRITERIA:format(it.qty or 0, it.req)
    elseif cr.total > 1 then
      pct = cr.done / cr.total
      detail = L.CP_CRITERIA:format(cr.done, cr.total)
      if #cr.missing > 0 and #cr.missing <= 2 then detail = detail .. " · " .. L.CP_MISSING:format(table.concat(cr.missing, ", ")) end
    end
    if not pct or pct <= 0 then return nil end
    return { ch = ch, pct = pct, who = L.CP_ACCOUNT, detail = detail, kind = ch.kind }
  end
end

-- Effort class of a suggestion: 1 small, 2 medium, 3 large. Rough minutes where there are any,
-- else progress (reputation, PvP ranks, criteria counts).
local SMALL, MEDIUM = 60, 240
function CP.Effort(s)
  if s.minutes then return s.minutes <= SMALL and 1 or (s.minutes <= MEDIUM and 2 or 3) end
  if s.kind == "dungeon" then return 3 end -- nobody has the level yet
  return (s.pct or 0) >= 0.75 and 2 or 3
end

-- Smallest effort first; within a class by rough minutes, then by progress.
local function better(a, b)
  if a.effort ~= b.effort then return a.effort < b.effort end
  if a.minutes and b.minutes and a.minutes ~= b.minutes then return a.minutes < b.minutes end
  if a.minutes or b.minutes then
    if not (a.minutes and b.minutes) then return a.minutes ~= nil end
  end
  return (a.pct or 0) > (b.pct or 0)
end

-- Sorted suggestions and the number of classes with open class challenges but no known character.
function CP.Suggestions(view, limit)
  local chars = CP.Chars(view)
  local out = {}
  local openClass, knownClass = {}, {}
  for _, c in ipairs(chars) do if c.class then knownClass[c.class] = true end end
  for _, ch in ipairs(CH.Get()) do
    if ch.kind == "class" and not ch.completed then openClass[ch.class] = true end
    -- Hardcore challenges count everywhere; the normal view shows only the cheapest one
    local s = CP.ForChallenge(ch, chars, view)
    if s then out[#out + 1] = s end
  end
  -- of several Hardcore shortcuts ("start a Hardcore character") only the lowest level is worth a card
  local bestShort
  for _, s in ipairs(out) do
    if s.shortcut and (not bestShort or (s.ch.level or 99) < (bestShort.ch.level or 99)) then bestShort = s end
  end
  for i = #out, 1, -1 do
    if out[i].shortcut and out[i] ~= bestShort then table.remove(out, i) end
  end
  for _, s in ipairs(out) do s.effort = CP.Effort(s) end
  table.sort(out, better)
  if limit then for i = #out, limit + 1, -1 do out[i] = nil end end
  local unknown = 0
  for classFile in pairs(openClass) do if not knownClass[classFile] then unknown = unknown + 1 end end
  return out, unknown
end

-- Goal line: below the spending limit the next spendable point, above it the next reward,
-- with the smallest next step (the first card).
function CP.Goal(view)
  local L = ns.L
  local p = LG.Points()
  local first = CP.Suggestions(view, 1)[1]
  local nextStep = first and (" · " .. L.GOAL_NEXT_STEP:format(first.ch.name)) or ""
  if p.capReached then
    local e, missing = LG.NextReward()
    if not e then return L.GOAL_ALL_DONE end
    return L.GOAL_CAP:format(p.seasonCap, table.concat(e.names, ", "), e.level, missing) .. nextStep
  end
  return L.GOAL_TO_CAP:format(p.seasonCap - p.earned, p.seasonCap) .. nextStep
end

-- Label and colour of an effort class
function CP.EffortLabel(effort)
  local L = ns.L
  if effort == 1 then return L.EFFORT_SMALL, "ff8fe39f" end
  if effort == 2 then return L.EFFORT_MEDIUM, "fff0b45a" end
  return L.EFFORT_LARGE, "ffb9cadb"
end

-- Hardcore before its release: a hint instead of cards
function CP.HardcoreTeaser()
  if #CH.Hardcore() > 0 then return nil end
  local s = D.HARDCORE_START
  local now = date("*t")
  if now.year > s.year or (now.year == s.year and (now.month > s.month or (now.month == s.month and now.day >= s.day))) then return nil end
  return ns.L.CP_HC_TEASER
end
