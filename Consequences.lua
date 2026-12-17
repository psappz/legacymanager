local ADDON, ns = ...
local U, D, LG, LO, E = ns.U, ns.Data, ns.Legacy, ns.Loadouts, ns.Effects
local CQ = {}
ns.Consequences = CQ

-- What a change of the Legacy perks does before it is made: ranks that go and come, perks
-- that fall away because their tree drops below the points they need, Talented's class talent
-- points below level 60, the reset cost and the points left free.

-- Points a node needs spent in its tree. Learned in the tree (UI_Loadouts stores what the client
-- reports); until then the values the client reported in December 2026 (columns 5 and 10).
local NEED = {
  [110284] = 10, [110286] = 5, [110289] = 5, [110292] = 5, [110293] = 5,          -- Professions
  [110298] = 5, [110303] = 5, [110304] = 5, [110305] = 5, [110300] = 10,           -- Adventure
  [110309] = 10, [110314] = 5, [110316] = 5, [110319] = 5,                          -- Resourcefulness
}
function CQ.Need(nodeID)
  return (ns.db and ns.db.nodeNeed and ns.db.nodeNeed[nodeID]) or NEED[nodeID] or 0
end

local function treeOf(nodeID)
  local n = ns.db and ns.db.nodes[nodeID]
  return n and n.tree
end

-- Committed ranks (read when no change is staged); the live ranks include staged purchases.
function CQ.RememberCommitted()
  local staged = false
  for _, treeID in ipairs(D.TREES) do
    local cfg = D.ConfigFor(treeID)
    if cfg and U.Try(C_Traits.ConfigHasStagedChanges, cfg) then staged = true end
  end
  if not staged then ns.committed = LO.CurrentRanks() end
end

function CQ.LiveRanks()
  local out = {}
  for _, treeID in ipairs(D.TREES) do
    local cfg = D.ConfigFor(treeID)
    for _, nodeID in ipairs(cfg and U.Try(C_Traits.GetTreeNodes, treeID) or {}) do
      local info = U.Try(C_Traits.GetNodeInfo, cfg, nodeID)
      local r = info and info.ID and info.ID ~= 0 and (info.currentRank or info.activeRank) or 0
      if r > 0 then out[nodeID] = r end
    end
  end
  return out
end

-- Ranks of `target` that cannot stay because their tree has too few points left. Repeats until
-- stable: a perk that falls away can take the next one with it.
local function blockedIn(target)
  local ranks, blocked = {}, {}
  for k, v in pairs(target) do ranks[k] = v end
  for _ = 1, 6 do
    local spent = {}
    for nodeID, r in pairs(ranks) do
      local t = treeOf(nodeID)
      if t then spent[t] = (spent[t] or 0) + r end
    end
    local changed = false
    for nodeID, r in pairs(ranks) do
      local t, need = treeOf(nodeID), CQ.Need(nodeID)
      if t and need > 0 and (spent[t] or 0) - r < need then
        blocked[#blocked + 1] = { node = nodeID, name = LO.NodeName(nodeID), rank = r, need = need, have = (spent[t] or 0) - r }
        ranks[nodeID] = nil
        changed = true
      end
    end
    if not changed then break end
  end
  return blocked, ranks
end

local function rowsBetween(from, to, level)
  local rows, seen = {}, {}
  for k in pairs(from) do seen[k] = true end
  for k in pairs(to) do seen[k] = true end
  for nodeID in pairs(seen) do
    local a, b = from[nodeID] or 0, to[nodeID] or 0
    if a ~= b then
      rows[#rows + 1] = { node = nodeID, name = LO.NodeName(nodeID), from = a, to = b,
        before = E.Line(nodeID, a, level), after = E.Line(nodeID, b, level) }
    end
  end
  table.sort(rows, function(x, y)
    if (x.to < x.from) ~= (y.to < y.from) then return x.to < x.from end
    return x.name < y.name
  end)
  return rows
end

-- Consequences of going from the current ranks to `target` (a loadout, or {} for a plain reset).
function CQ.ForTarget(target)
  local level = D.Level()
  local cur = ns.committed or LO.CurrentRanks()
  local blocked, kept = blockedIn(target)
  local r = { rows = rowsBetween(cur, kept, level), blocked = blocked, level = level }
  for _, row in ipairs(r.rows) do if row.to < row.from then r.needsReset = true end end
  local tFrom, tTo = cur[E.NODE.TALENTED] or 0, kept[E.NODE.TALENTED] or 0
  r.talentedLoss = math.max(0, E.TalentedPoints(tFrom, level) - E.TalentedPoints(tTo, level))
  r.deficit = r.needsReset and LO.ResetDeficit(cur) or 0
  r.cost = ns.cdb and ns.cdb.wipeCost
  local p = LG.Points()
  r.freeAfter = math.max(0, p.free + LO.Total(cur) - LO.Total(kept))
  return r
end

-- Changes staged in Blizzard's tree but not applied yet
function CQ.Staged()
  local committed = ns.committed
  if not committed then return nil end
  local live = CQ.LiveRanks()
  local rows = rowsBetween(committed, live, D.Level())
  if #rows == 0 then return nil end
  -- the client's free points already leave out the staged ranks
  return { rows = rows, free = LG.Points().free }
end

-- Lines for a preview box: { text, r, g, b }
function CQ.Lines(res, maxRows)
  local L = ns.L
  local out = {}
  local function add(t, r, g, b) out[#out + 1] = { t, r or 0.81, g or 0.90, b or 1 } end
  for i, row in ipairs(res.rows) do
    if maxRows and i > maxRows then add(L.TR_MORE:format(#res.rows - maxRows), 0.62, 0.71, 0.78) break end
    local down = row.to < row.from
    local head = ("%s  %d > %d"):format(row.name, row.from, row.to)
    if down then add("– " .. head, 1, 0.61, 0.54) else add("+ " .. head, 0.56, 0.89, 0.62) end
    local eff = down and row.before or row.after
    if eff then add("    " .. (down and L.CQ_LOSE or L.CQ_GAIN):format(eff), 0.62, 0.71, 0.78) end
  end
  for _, b in ipairs(res.blocked or {}) do
    add(L.CQ_BLOCKED:format(b.name, b.need, b.have), 0.94, 0.71, 0.35)
  end
  if (res.talentedLoss or 0) > 0 then
    add(L.CQ_TALENTED:format(res.talentedLoss, res.level or D.Level()), 0.94, 0.71, 0.35)
  end
  if res.needsReset then
    add(res.cost and L.CQ_COST:format(GetMoneyString(res.cost, true)) or L.CQ_COST_UNKNOWN, 0.62, 0.71, 0.78)
  end
  if res.freeAfter and res.freeAfter > 0 then add(L.CQ_FREE_AFTER:format(res.freeAfter), 0.56, 0.89, 0.62) end
  return out
end
