-- Minimal WoW API for the LegacyManager tests, backed by fixture.lua (client data from December 2026).
-- Every frame is a mock that records its text, shown state and scripts.
local function newmock(name)
  local m = { _name = name }
  local mt = {}
  mt.__index = function(t, k)
    if k == "SetText" then return function(self, s) rawset(self, "_text", s) end end
    if k == "GetText" then return function(self) return rawget(self, "_text") end end
    if k == "IsShown" or k == "IsVisible" then return function(self) return not rawget(self, "_hidden") end end
    if k == "Hide" then return function(self) rawset(self, "_hidden", true) end end
    if k == "Show" then return function(self) rawset(self, "_hidden", false) end end
    if k == "SetShown" then return function(self, v) rawset(self, "_hidden", not v) end end
    if k == "SetScript" or k == "HookScript" then return function(self, ev, fn)
      local sc = rawget(self, "_scripts") or {} rawset(self, "_scripts", sc) sc[ev] = fn
    end end
    if k == "GetScript" then return function(self, ev) local sc = rawget(self, "_scripts") return sc and sc[ev] end end
    if k == "SetValue" then return function(self, v) rawset(self, "_value", v) end end
    if k == "IsEnabled" then return function(self) return rawget(self, "_enabled") ~= false end end
    if k == "SetEnabled" then return function(self, v) rawset(self, "_enabled", v) end end
    if k:match("^Create") then return function(self, ...) return newmock(k) end end
    if k == "GetStringWidth" or k == "GetWidth" or k == "GetHeight" then return function() return 50 end end
    if k == "GetFrameLevel" then return function() return 1 end end
    if k == "GetFrameStrata" then return function() return "MEDIUM" end end
    if k == "GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
    if k == "IsEventRegistered" then return function() return false end end
    if type(k) == "string" and k:match("^%u") then return function() return nil end end
    return nil
  end
  return setmetatable(m, mt)
end
_G.newmock = newmock

FRAMES = {}
function CreateFrame(t, n, parent) local f = newmock(n or t) FRAMES[#FRAMES + 1] = f if n then _G[n] = f end return f end
UIParent = newmock("UIParent")
GameTooltip = newmock("GameTooltip")
UISpecialFrames = {}
SlashCmdList = {}
tinsert = table.insert
-- WoW's xpcall passes extra arguments to the function (plain Lua 5.1 does not)
local rawxpcall = xpcall
function xpcall(f, h, ...)
  local n, args = select("#", ...), { ... }
  return rawxpcall(function() return f(unpack(args, 1, n)) end, h)
end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
NOW, CLOCK = 1797500000, 1000
function time() return NOW end
function GetTime() return CLOCK end
function date(f, t) return os.date(f, t or NOW) end
function debugstack() return "" end
C_Timer = { After = function(_, f) f() end, NewTicker = function() return { Cancel = function() end } end, NewTimer = function() return { Cancel = function() end } end }
LibStub = nil
function GetLocale() return LOCALE or "enUS" end
function GetMoneyString(c) return tostring(math.floor(c / 10000)) .. "g" end
function BreakUpLargeNumbers(n) return tostring(n) end
function InCombatLockdown() return false end
function hooksecurefunc() end
DUNGEONS, RAIDS, BATTLEGROUNDS, ACCEPT = "Dungeons", "Raids", "Battlegrounds", "Accept"
NUM_CHAT_WINDOWS = 1
PRINTS = {}
function print(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end PRINTS[#PRINTS + 1] = table.concat(t, " ") end

-- the logged-in character
ME = { first = "Pala", surname = "Stonehill", guid = "Player-6943-0000AAAA", class = "PALADIN", level = 41,
  xp = 18231, xpMax = 95800, rested = 28684, faction = "Horde" }
function UnitName(u) return ME.first, ME.surname end
function UnitGUID(u) return ME.guid end
function UnitClass(u) return "Paladin", ME.class end
function UnitLevel(u) return ME.level end
function UnitXP() return ME.xp end
function UnitXPMax() return ME.xpMax end
function GetXPExhaustion() return ME.rested end
function UnitFactionGroup() return ME.faction end
function GetRealmName() return "" end
function GetNormalizedRealmName() return "" end
function IsInRaid() return false end
C_GameRules = { IsHardcoreActive = function() return ME.hardcore or false end }
C_SkillInfo = { GetSkillLineInfoByID = function(id) local p = ME.profs and ME.profs[id] if p then return { rank = p[1], maxRank = p[2] } end end }
C_TradeSkillUI = { GetTradeSkillDisplayName = function(id) return ({ [171] = "Alchemy", [164] = "Blacksmithing", [333] = "Enchanting", [202] = "Engineering", [165] = "Leatherworking", [197] = "Tailoring" })[id] end }
C_Spell = { GetSpellName = function(id) return SPELLNAME[id] end }

-- Legacy trees from the fixture; RANK[node] = committed rank, STAGED[node] = staged rank
SPELLNAME, NODE, RANK, STAGED = {}, {}, {}, nil
local TREE_NODES = {}
for _, t in ipairs(FIX.trees) do
  TREE_NODES[t.id] = {}
  for _, n in ipairs(t.nodes) do
    n.tree = t.id
    NODE[n.id] = n
    SPELLNAME[n.spell] = n.name
    table.insert(TREE_NODES[t.id], n.id)
    RANK[n.id] = 0
  end
end
EARNED = 14
local function live(id) return (STAGED and STAGED[id]) or RANK[id] or 0 end
local function spentIn(treeID) local s = 0 for _, id in ipairs(TREE_NODES[treeID]) do s = s + live(id) end return s end
local function totalSpent() local s = 0 for t in pairs(TREE_NODES) do s = s + spentIn(t) end return s end
C_Traits = {
  GetConfigIDByTreeID = function(treeID) return 100 end,
  GetTreeNodes = function(treeID) return TREE_NODES[treeID] end,
  GetNodeInfo = function(cfg, nodeID)
    local n = NODE[nodeID]
    if not n then return { ID = 0 } end
    local need = 0
    for _, c in ipairs(n.conds) do need = math.max(need, c.need) end
    return { ID = n.id, activeRank = RANK[n.id], currentRank = live(n.id), maxRanks = n.maxRanks, posX = n.posX, posY = n.posY,
      entryIDs = { n.id * 10 }, conditionIDs = {}, canPurchaseRank = live(n.id) < n.maxRanks and spentIn(n.tree) >= need }
  end,
  GetEntryInfo = function(cfg, entryID) return { definitionID = entryID } end,
  GetDefinitionInfo = function(defID) local n = NODE[math.floor(defID / 10)] return n and { spellID = n.spell } end,
  GetTreeCurrencyInfo = function(cfg, treeID)
    local cap = math.min(EARNED, 16)
    return { { quantity = cap - totalSpent(), maxQuantity = cap, spentInTree = spentIn(treeID) } }
  end,
  -- the client's text at a rank: the fixture has the top rank, lower ranks scale its first number
  GetTraitDescription = function(entryID, rank)
    local n = NODE[math.floor(entryID / 10)]
    if not n then return nil end
    return (n.desc:gsub("(%d+)", function(v) return tostring(math.floor(tonumber(v) * rank / n.maxRanks + 0.5)) end, 1))
  end,
  ConfigHasStagedChanges = function() return STAGED ~= nil end,
  GetTraitCurrencyForAchievement = function() return 1 end,
  GetTreeInfo = function() return { gates = {} } end,
  GetConditionInfo = function() return nil end,
}
C_MajorFactions = {
  GetCurrentRenownLevel = function() return EARNED end,
  GetRenownLevels = function() return { { level = 15 }, { level = 25 }, { level = 40 }, { level = 55 } } end,
  GetRenownRewardsForLevel = function(_, lv) return { { name = ({ [15] = "Rifle", [25] = "Spectral Bear Cub", [40] = "Spectral Bear Tabard", [55] = "Reins of the Spectral Bear" })[lv] } } end,
}

-- achievements from the fixture
local CATS, BYCAT, CATNAME, PARENT = {}, {}, {}, {}
for _, c in ipairs(FIX.challenges) do
  if not BYCAT[c.cat] then BYCAT[c.cat] = {} CATS[#CATS + 1] = c.cat end
  table.insert(BYCAT[c.cat], c)
  CATNAME[c.cat], PARENT[c.cat] = c.catName, c.parent
end
EXTRA_CAT = nil -- tests may add a category (e.g. Hardcore)
function GetCategoryList() local l = {} for _, c in ipairs(CATS) do l[#l + 1] = c end return l end
function GetCategoryInfo(cat) return CATNAME[cat] or "Legacy", PARENT[cat] or -1 end
function GetCategoryNumAchievements(cat) return #(BYCAT[cat] or {}) end
function GetAchievementInfo(cat, i)
  local c = BYCAT[cat][i]
  return c.id, c.name, 1, c.completed, nil, nil, nil, c.desc, nil, nil, nil, nil, false, ""
end
local BYID = {}
for _, c in ipairs(FIX.challenges) do BYID[c.id] = c end
function GetAchievementNumCriteria(id) return #(BYID[id] and BYID[id].crit or {}) end
function GetAchievementCriteriaInfo(id, i)
  local x = BYID[id].crit[i]
  return x.text, x.type, x.done, x.qty, x.req, nil, nil, x.asset
end
function AddCategory(cat, name, parent, list)
  CATS[#CATS + 1] = cat
  CATNAME[cat], PARENT[cat], BYCAT[cat] = name, parent, list
  for _, c in ipairs(list) do BYID[c.id] = c c.crit = c.crit or {} end
end

-- Legacy window with its pages (for attaching the UI)
LegacySystemFrame = newmock("LegacySystemFrame")
LegacySystemFrame.TreePage = newmock("TreePage")
LegacySystemFrame.TreePage.LegacyTreePointSummary = newmock("Summary")
LegacySystemFrame.ChallengesPage = newmock("ChallengesPage")
LegacySystemFrame.ChallengesPage.LegacyChallengePointSummary = newmock("CSummary")
LegacySystemFrame.RewardTrackPage = newmock("RewardTrackPage")
LegacySystemFrame.ChallengesPage.DetailPane = {}
LegacySystemFrame.LegacyRewardTrackTab = newmock("Tab")
LegacySystemFrame.TreePage.LegacyTreeTraitPanel = {}
LegacySystemFrame.TreePage.LegacyTreeSelectionPanel = newmock("Sel")
GossipFrame = newmock("GossipFrame")
C_AddOns = { IsAddOnLoaded = function() return false end, GetAddOnMetadata = function() return "1.3.0" end }
setmetatable(_G, { __index = function(_, k) return nil end })
