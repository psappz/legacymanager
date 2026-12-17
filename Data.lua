local ADDON, ns = ...
local U = ns.U
local D = {}
ns.Data = D

-- Values from Constants.LegacyConsts (Blizzard_APIDocumentationGenerated, build 1.60.1.70532),
-- with the client's own table preferred when it exists.
local LC = (Constants and Constants.LegacyConsts) or {}
D.REWARD_FACTION = LC.LEGACY_REWARD_TRACK_FACTION_ID or 2802
D.CURRENCY = LC.LEGACY_POINTS_TRAIT_CURRENCY_ID or 4225
D.TREES = {
  LC.LEGACY_TREE_PROFESSIONS_ID or 1187,
  LC.LEGACY_TREE_ADVENTURE_ID or 1188,
  LC.LEGACY_TREE_PROGRESSION_ID or 1189, -- shown in game as "Resourcefulness"
}
D.MAX_LEVEL = 60

-- Skill line IDs (language independent).
D.CRAFTING = { 171, 164, 333, 202, 165, 197 } -- Alchemy, Blacksmithing, Enchanting, Engineering, Leatherworking, Tailoring
D.GATHERING = { 182, 186, 393 }               -- Herbalism, Mining, Skinning
D.SECONDARY = { 185, 129, 356 }               -- Cooking, First Aid, Fishing

local DB_VERSION = 3

-- XP to the next level (Classic values; WoW Forever uses the same table, checked at levels 1 and 41).
-- Levels the client reports are learned into db.xpTable and win over these.
D.XP_TO_LEVEL = { 400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8800, 10100, 11400, 12900, 14400,
  16000, 17700, 19400, 21300, 23200, 25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400,
  50800, 54500, 58600, 62800, 67100, 71600, 76100, 80800, 85700, 90700, 95800, 101000, 106300, 111800, 117500,
  123200, 129100, 135100, 141200, 147500, 153900, 160400, 167100, 173900, 180800, 187900, 195000, 202300, 209800 }
-- Per-character spending limit of the season (Wowhead/timesaver.gg, December 2026); the client's
-- maxQuantity is preferred when it reports more.
D.SPEND_CAP = 16
D.HARDCORE_START = { year = 2027, month = 2, day = 4 }

function D.InitDB()
  LegacyManagerDB = LegacyManagerDB or {}
  local db = LegacyManagerDB
  db.version = db.version or DB_VERSION
  if db.version < 2 then db.copilotHidden = nil end -- set by the panel's X before 0.4.11
  db.version = DB_VERSION
  db.chars = db.chars or {}
  for _, c in pairs(db.chars) do c.key = nil end -- written by 0.2.0, not needed
  db.nodes = db.nodes or {}     -- nodeID -> { tree, spellID, maxRanks }, learned from the client
  db.minimap = db.minimap or {}
  db.errors = db.errors or {}
  db.language = db.language or "auto"
  db.xpTable = db.xpTable or {}
  db.tracked = db.tracked or {}      -- challenge IDs shown in the tracking box
  db.remind = db.remind or {}        -- [GUID] = { id = challengeID, at = time() } reminder at that character's login
  ns.db = db

  LegacyManagerCharDB = LegacyManagerCharDB or {}
  ns.cdb = LegacyManagerCharDB
end

function D.HasLegacy()
  return C_Traits ~= nil and C_Traits.GetConfigIDByTreeID ~= nil and C_MajorFactions ~= nil
end

-- real = true ignores a test scenario (saved data must stay real)
function D.IsHardcore(real)
  if not real and ns.scenario and ns.scenario.hardcore ~= nil then return ns.scenario.hardcore end
  if C_GameRules and C_GameRules.IsHardcoreActive then
    return U.Try(C_GameRules.IsHardcoreActive) and true or false
  end
  return false
end

---------------------------------------------------------------------------
-- Professions
---------------------------------------------------------------------------
local function skillInfo(id)
  if C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID then
    local a = U.Try(C_SkillInfo.GetSkillLineInfoByID, id)
    if a and not a.isHeader and (a.maxRank or 0) > 0 then return a.rank or 0, a.maxRank or 0 end
  end
  return nil
end

function D.ReadProfessions()
  local out = {}
  for _, list in ipairs({ D.CRAFTING, D.GATHERING, D.SECONDARY }) do
    for _, id in ipairs(list) do
      local rank, max = skillInfo(id)
      if rank then out[id] = { rank = rank, max = max } end
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Legacy trees of the current character
---------------------------------------------------------------------------
function D.ConfigFor(treeID)
  return U.Try(C_Traits.GetConfigIDByTreeID, treeID)
end

local function spellForEntry(configID, entryID)
  if not entryID then return nil end
  local entry = U.Try(C_Traits.GetEntryInfo, configID, entryID)
  local defID = entry and entry.definitionID
  local def = defID and U.Try(C_Traits.GetDefinitionInfo, defID)
  return def and def.spellID or nil
end

-- Returns { [treeID] = { spent = n, ranks = { [nodeID] = rank } } } and remembers node -> spell.
function D.ReadLegacyRanks()
  local out = {}
  for _, treeID in ipairs(D.TREES) do
    local cfg = D.ConfigFor(treeID)
    if cfg then
      local tree = { spent = 0, ranks = {} }
      local cur = U.Try(C_Traits.GetTreeCurrencyInfo, cfg, treeID, false)
      if cur and cur[1] then tree.spent = cur[1].spentInTree or 0 end
      for _, nodeID in ipairs(U.Try(C_Traits.GetTreeNodes, treeID) or {}) do
        local info = U.Try(C_Traits.GetNodeInfo, cfg, nodeID)
        if info and info.ID and info.ID ~= 0 then
          local rank = info.activeRank or info.currentRank or 0
          if rank > 0 then tree.ranks[nodeID] = rank end
          local known = ns.db.nodes[nodeID]
          if not known or not known.spellID then
            local entryID = (info.activeEntry and info.activeEntry.entryID) or (info.entryIDs and info.entryIDs[1])
            ns.db.nodes[nodeID] = { tree = treeID, spellID = spellForEntry(cfg, entryID), maxRanks = info.maxRanks }
          end
        end
      end
      out[treeID] = tree
    end
  end
  return out
end

---------------------------------------------------------------------------
-- XP and time played
---------------------------------------------------------------------------
function D.XPToLevel(level)
  return (ns.db and ns.db.xpTable[level]) or D.XP_TO_LEVEL[level]
end

-- XP from level 1 to the given level and XP (a number that only grows while levelling)
function D.TotalXP(level, xp)
  local n = 0
  for l = 1, (level or 1) - 1 do n = n + (D.XPToLevel(l) or 0) end
  return n + (xp or 0)
end

-- XP still needed from (level, xp) to reach `target`
function D.XPNeeded(level, xp, target)
  local n = -(xp or 0)
  for l = level or 1, (target or 1) - 1 do n = n + (D.XPToLevel(l) or 0) end
  return math.max(0, n)
end

-- Time played arrives with TIME_PLAYED_MSG (seconds). Each answer becomes a sample
-- { played, xp } of the character; the copilot reads its XP per hour from them.
function D.OnTimePlayed(total)
  if not ns.db or not total or total <= 0 then return end
  local c = D.Snapshot()
  if not c then return end
  c.played = total
  if (c.level or 0) >= D.MAX_LEVEL then return end
  c.samples = c.samples or {}
  local xp = D.TotalXP(c.level, c.xp)
  local last = c.samples[#c.samples]
  if last and (xp < last.xp or total < last.played) then wipe(c.samples) last = nil end -- data from before a reset
  if not last or total - last.played >= 300 then
    table.insert(c.samples, { played = total, xp = xp })
    while #c.samples > 12 do table.remove(c.samples, 1) end
  end
end

-- XP per hour of a character: recent samples (at least 30 minutes apart), else its whole
-- time played, else nil.
function D.XPPerHour(c)
  local s = c.samples
  if s and #s >= 2 then
    local a, b = s[1], s[#s]
    local dt = b.played - a.played
    if dt >= 1800 and b.xp > a.xp then return (b.xp - a.xp) / dt * 3600 end
  end
  if c.played and c.played > 3600 and (c.level or 1) > 5 then
    return D.TotalXP(c.level, c.xp) / c.played * 3600
  end
  return nil
end

---------------------------------------------------------------------------
-- Snapshot of the logged-in character for the alt overview and the copilot.
---------------------------------------------------------------------------
-- Entries of 1.2.x were stored as "First-Realm". The entry of the logged-in character moves to
-- its GUID when class and level fit; other old entries wait until their character logs in.
-- If the GUID entry already exists (an earlier 1.3 build), the old entry is a duplicate and goes.
local function migrateOldKey(guid)
  local chars = ns.db.chars
  local first = UnitName("player")
  if not first then return end
  local _, classFile = UnitClass("player")
  local level = UnitLevel("player") or 0
  for key, c in pairs(chars) do
    if not c.guid and key:sub(1, #first + 1) == first .. "-" and c.class == classFile and (c.level or 0) <= level then
      chars[key] = nil
      if not chars[guid] then chars[guid] = c end
      return
    end
  end
end

-- Old entries (no GUID) of a character that already has its GUID entry: same first name, same class.
local function firstName(c, key)
  return ((c.name or key:match("^[^-]*") or ""):match("^%S+")) or ""
end
local function dropDuplicates()
  local chars = ns.db.chars
  local have = {}
  for _, c in pairs(chars) do
    if c.guid then have[firstName(c, "") .. "|" .. (c.class or "")] = true end
  end
  for key, c in pairs(chars) do
    if not c.guid and have[firstName(c, key) .. "|" .. (c.class or "")] then chars[key] = nil end
  end
end

-- Names of the entries from 1.2.x that still wait for their character's login
function D.OldEntries()
  local names = {}
  for key, c in pairs(ns.db and ns.db.chars or {}) do
    if not c.guid then names[#names + 1] = c.name or key:match("^[^-]*") or key end
  end
  table.sort(names)
  return names
end

-- /lm cleanup: once every character has logged in, the entries without GUID that remain belong to
-- characters that no longer exist. Returns their names.
function D.Cleanup()
  local gone = {}
  for key, c in pairs(ns.db.chars) do
    if not c.guid then
      ns.db.chars[key] = nil
      gone[#gone + 1] = c.name or key
    end
  end
  table.sort(gone)
  return gone
end

function D.Snapshot()
  if not ns.db or ns.leaving then return end
  local key = U.CharKey()
  local guid = UnitGUID("player")
  if guid then migrateOldKey(guid) end
  dropDuplicates()
  local c = ns.db.chars[key] or {}
  local _, classFile = UnitClass("player")
  c.guid = guid
  c.name = U.FullName("player")
  c.realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or GetRealmName()
  c.class = classFile
  c.faction = UnitFactionGroup("player")
  c.level = UnitLevel("player")
  c.xp = UnitXP("player")
  c.xpMax = UnitXPMax("player")
  if c.level and c.level < D.MAX_LEVEL and c.xpMax and c.xpMax > 0 then ns.db.xpTable[c.level] = c.xpMax end
  c.rested = GetXPExhaustion() or 0
  c.hardcore = D.IsHardcore(true)
  c.profs = D.ReadProfessions()
  if D.HasLegacy() then c.legacy = D.ReadLegacyRanks() end
  c.updated = time()
  ns.db.chars[key] = c
  return c
end

function D.Current()
  return ns.db and ns.db.chars[U.CharKey()]
end

-- Level of the logged-in character (a test scenario may set another, see Scenarios.lua)
function D.Level()
  return (ns.scenario and ns.scenario.level) or UnitLevel("player") or 1
end
