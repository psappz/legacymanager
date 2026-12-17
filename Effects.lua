local ADDON, ns = ...
local U, D = ns.U, ns.Data
local E = {}
ns.Effects = E

-- "What does this perk do for me?" The numbers come from the client's own perk texts
-- (C_Traits.GetTraitDescription per rank), so they are right in every client language and
-- after Blizzard's hotfixes. Only Talented and Well Rested get own maths on top, because their
-- benefit depends on the character's level.

local MAX_CLASS_POINTS = 51
E.NODE = {
  TALENTED = 110298, WELL_RESTED = 110301, THRILL = 110296, FREQUENT_FLIER = 110300,
  REINFORCE = 110318, GOURMAND = 110313, DIPLOMAT = 110314, PERMANENCE = 110316,
  BARTERING = 110286, WORKING_OVERTIME = 110290, REAGENT_ECONOMY = 110309,
}

-- entryID of a node (first entry; Legacy nodes have one)
local function entryOf(nodeID)
  for _, treeID in ipairs(D.TREES) do
    local cfg = D.ConfigFor(treeID)
    local info = cfg and U.Try(C_Traits.GetNodeInfo, cfg, nodeID)
    if info and info.ID and info.ID ~= 0 then
      return (info.activeEntry and info.activeEntry.entryID) or (info.entryIDs and info.entryIDs[1]), info, cfg
    end
  end
end
E.EntryOf = entryOf

-- Perk text at a rank (nil when the client has none)
function E.Text(nodeID, rank)
  local entryID = entryOf(nodeID)
  if not entryID or not C_Traits.GetTraitDescription then return nil end
  local t = U.Try(C_Traits.GetTraitDescription, entryID, math.max(1, rank or 1))
  if t and t ~= "" then return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
end

-- First number of the perk text at a rank, and "%" when the text has a percent sign after it
function E.Value(nodeID, rank)
  local t = E.Text(nodeID, rank)
  if not t then return nil end
  local n, pct = t:match("(%d+)%s*(%%?)")
  return tonumber(n), pct == "%"
end

-- The sentence of a perk text that says where it does not work ("Ineffective in dungeons, raids
-- and battlegrounds."), found by the client's own words for dungeons, raids and battlegrounds.
function E.WhereNot(nodeID)
  local t = E.Text(nodeID, 1)
  if not t then return nil end
  local words = {}
  for _, g in ipairs({ _G.DUNGEONS, _G.RAIDS, _G.BATTLEGROUNDS }) do
    if type(g) == "string" and g ~= "" then words[#words + 1] = g:lower() end
  end
  for sentence in (t .. " "):gmatch("([^%.]+%.)%s") do
    local l = sentence:lower()
    for _, w in ipairs(words) do
      if l:find(w, 1, true) then return (sentence:gsub("^%s+", "")) end
    end
  end
end

-- Extra class talent points that Talented at `rank` gives at `level` (0 from level 60 on)
function E.TalentedPoints(rank, level)
  rank, level = rank or 0, level or D.Level()
  local with = math.min(MAX_CLASS_POINTS, math.max(0, level - 9 + rank))
  local without = math.min(MAX_CLASS_POINTS, math.max(0, level - 9))
  return with - without
end

-- Rested XP cap of a character in XP: 1.5 levels, Well Rested adds its percentage
function E.RestedCap(level, wellRestedPct)
  local xp = D.XPToLevel(level or D.Level()) or 0
  return math.floor(xp * 1.5 * (1 + (wellRestedPct or 0) / 100))
end

local function nodeName(nodeID) return ns.Loadouts.NodeName(nodeID) end

-- One line "what this perk does for this character at this rank", or nil
function E.Line(nodeID, rank, level)
  local L = ns.L
  level = level or D.Level()
  if not rank or rank <= 0 then return nil end
  if nodeID == E.NODE.TALENTED then
    local n = E.TalentedPoints(rank, level)
    if level >= D.MAX_LEVEL then return L.EF_TALENTED_60:format(rank) end
    return L.EF_TALENTED:format(n)
  elseif nodeID == E.NODE.WELL_RESTED then
    local v = E.Value(nodeID, rank)
    if not v or level >= D.MAX_LEVEL then return v and L.EF_WELL_RESTED_60 or nil end
    local base, with = E.RestedCap(level, 0), E.RestedCap(level, v)
    return L.EF_WELL_RESTED:format(v, BreakUpLargeNumbers and BreakUpLargeNumbers(with) or with,
      BreakUpLargeNumbers and BreakUpLargeNumbers(base) or base)
  end
  local t = E.Text(nodeID, rank)
  if not t then return nil end
  local first = (t .. " "):match("^(.-%.)%s") or t
  if #first > 90 then first = first:sub(1, 88) .. "…" end
  return first
end

-- Up to `max` lines: what the ranks bring this character, the level-dependent perks first
function E.Summary(ranks, level, max)
  local L = ns.L
  level = level or D.Level()
  local lines = {}
  local order = { E.NODE.TALENTED, E.NODE.WELL_RESTED }
  local seen = {}
  for _, id in ipairs(order) do seen[id] = true end
  local rest = {}
  for nodeID, r in pairs(ranks or {}) do
    if not seen[nodeID] and r > 0 then rest[#rest + 1] = { id = nodeID, r = r } end
  end
  table.sort(rest, function(a, b) if a.r ~= b.r then return a.r > b.r end return nodeName(a.id) < nodeName(b.id) end)
  for _, x in ipairs(rest) do order[#order + 1] = x.id end
  for _, nodeID in ipairs(order) do
    local r = ranks and ranks[nodeID]
    local line = r and E.Line(nodeID, r, level)
    if line then
      local where = E.WhereNot(nodeID)
      lines[#lines + 1] = { name = nodeName(nodeID), rank = r, text = line, note = where and L.EF_NOT_EVERYWHERE or nil,
        warn = (nodeID == E.NODE.TALENTED and level >= D.MAX_LEVEL) }
    end
    if max and #lines >= max then break end
  end
  return lines
end

---------------------------------------------------------------------------
-- Suggestion for free points, by level (only perks the character can still buy)
---------------------------------------------------------------------------
local LEVELING = { E.NODE.TALENTED, E.NODE.WELL_RESTED, E.NODE.THRILL, E.NODE.FREQUENT_FLIER }
local AT_MAX = { E.NODE.REINFORCE, E.NODE.GOURMAND, E.NODE.PERMANENCE, E.NODE.DIPLOMAT, E.NODE.FREQUENT_FLIER }

function E.Suggest(level)
  level = level or D.Level()
  local list = level >= D.MAX_LEVEL and AT_MAX or LEVELING
  for _, nodeID in ipairs(list) do
    local _, info = entryOf(nodeID)
    if info then
      local rank, max = info.currentRank or info.activeRank or 0, info.maxRanks or 1
      local can = info.canPurchaseRank
      if can == nil then can = rank < max end
      if can and rank < max and not (nodeID == E.NODE.TALENTED and level >= D.MAX_LEVEL) then
        return nodeID, nodeName(nodeID), rank, max
      end
    end
  end
end
