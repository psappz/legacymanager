local ADDON, ns = ...
local U, W, LG, CH, CP, D = ns.U, ns.W, ns.Legacy, ns.Challenges, ns.Copilot, ns.Data
local UC = {}
ns.UICopilot = UC

local PANEL_W, CARD_H, CARD_GAP, MAX_CARDS = 300, 64, 6, 10
local CARDS_TOP = 98
local owner = {}

local function view() return (ns.Data.IsHardcore() and "hardcore") or "normal" end

---------------------------------------------------------------------------
-- Copilot panel, docked right of the Legacy window
---------------------------------------------------------------------------
local function makeCard(parent)
  local card = W.Box(parent, PANEL_W - 20, CARD_H)
  card:SetBackdropColor(0.12, 0.165, 0.21, 1)
  card:SetBackdropBorderColor(0.18, 0.29, 0.41, 1)
  card.title = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  card.title:SetPoint("TOPLEFT", 8, -6)
  card.title:SetPoint("RIGHT", -34, 0)
  card.title:SetJustifyH("LEFT")
  card.title:SetWordWrap(false)
  card.plus = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  card.plus:SetPoint("TOPRIGHT", -8, -7)
  card.who = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  card.who:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -3)
  card.who:SetPoint("RIGHT", -8, 0)
  card.who:SetJustifyH("LEFT")
  card.who:SetWordWrap(false)
  card.who:SetTextColor(0.62, 0.71, 0.78)
  card.bar = W.Bar(card, 4)
  card.bar:SetStatusBarColor(0.31, 0.64, 1)
  card.bar:SetPoint("TOPLEFT", card.who, "BOTTOMLEFT", 0, -4)
  card.bar:SetPoint("RIGHT", -8, 0)
  card.detail = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  card.detail:SetPoint("TOPLEFT", card.bar, "BOTTOMLEFT", 0, -4)
  card.detail:SetPoint("RIGHT", -8, 0)
  card.detail:SetJustifyH("LEFT")
  card.detail:SetWordWrap(false)
  card.detail:SetTextColor(0.81, 0.90, 1)
  card.time = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  card.time:SetPoint("RIGHT", card, "RIGHT", -8, 0)
  card.time:SetPoint("TOP", card.who, "TOP", 0, 0)
  card.time:SetTextColor(1, 0.82, 0)
  card.who:SetPoint("RIGHT", -70, 0)
  card:EnableMouse(true)
  card:SetScript("OnMouseUp", function(self, button)
    if not self.achievementID then return end
    if button == "RightButton" then ns.SafeCall("cardMenu", UC.CardMenu, self)
    elseif ShowLegacyChallenge then ns.SafeCall("showChallenge", ShowLegacyChallenge, self.achievementID) end
  end)
  card:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.title:GetText() or "", 1, 0.82, 0)
    GameTooltip:AddLine(ns.L.CP_EFFORT_TIP, 0.62, 0.71, 0.78, true)
    GameTooltip:AddLine(ns.L.CP_CARD_TIP, 0.81, 0.90, 1, true)
    GameTooltip:Show()
  end)
  card:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return card
end

local refreshOne

-- standalone = own window (characters below the Legacy unlock: level 25 or skill 225)
local function build(standalone)
  if standalone then
    if UC.solo then return end
  elseif UC.panel or not LegacySystemFrame then return end
  local p
  if standalone then
    p = W.Box(UIParent, PANEL_W, 600)
    p:SetPoint("CENTER", UIParent, "CENTER", 250, 0)
    p:SetFrameStrata("HIGH")
    p:SetMovable(true)
    p:EnableMouse(true)
    p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart", p.StartMoving)
    p:SetScript("OnDragStop", p.StopMovingOrSizing)
    p:SetClampedToScreen(true)
    tinsert(UISpecialFrames, "LegacyManagerCopilot")
    _G.LegacyManagerCopilot = p
  else
    p = W.Box(LegacySystemFrame, PANEL_W, 520)
    -- Blizzard's page tabs hang outside the right edge of the window: start right of them.
    local tab = LegacySystemFrame.LegacyRewardTrackTab or (LegacySystemFrame.Tabs and LegacySystemFrame.Tabs[1])
    p:SetPoint("TOP", LegacySystemFrame, "TOP", 0, 0)
    p:SetPoint("BOTTOM", LegacySystemFrame, "BOTTOM", 0, 0)
    if tab then p:SetPoint("LEFT", tab, "RIGHT", 6, 0)
    else p:SetPoint("LEFT", LegacySystemFrame, "RIGHT", 50, 0) end
  end
  p:SetBackdropColor(0.094, 0.125, 0.165, 0.97)

  local head = p:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  head:SetPoint("TOPLEFT", 12, -10)
  head:SetText("LegacyManager")
  head:SetTextColor(1, 0.82, 0)
  -- goal: points to the spending limit, or the next reward once every character can spend all
  local sub = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  sub:SetPoint("TOPLEFT", 12, -32)
  sub:SetPoint("RIGHT", -12, 0)
  sub:SetJustifyH("LEFT")
  sub:SetMaxLines(2)
  sub:SetTextColor(0.62, 0.71, 0.78)
  p.sub = sub

  -- two views: Copilot (challenges) and Build (what the perks do, what a change would do)
  p.tabBuild = W.Button(p, ns.L.TAB_BUILD, nil, 20)
  p.tabBuild:SetPoint("TOPRIGHT", -30, -6)
  p.tabCopilot = W.Button(p, ns.L.TAB_COPILOT, nil, 20)
  p.tabCopilot:SetPoint("RIGHT", p.tabBuild, "LEFT", -4, 0)
  p.tabBuild:SetScript("OnClick", function() UC.SetMode("build") end)
  p.tabCopilot:SetScript("OnClick", function() UC.SetMode("copilot") end)

  W.Close(p, function()
    p:Hide()
    if not standalone and not ns.closeHintShown then ns.closeHintShown = true; U.Print(ns.L.CP_CLOSED) end
  end)

  -- next reward strip
  local rw = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  rw:SetPoint("TOPLEFT", 12, -60)
  rw:SetPoint("RIGHT", -12, 0)
  rw:SetJustifyH("LEFT")
  rw:SetTextColor(0.81, 0.90, 1)
  local rbar = W.Bar(p, 5)
  rbar:SetPoint("TOPLEFT", rw, "BOTTOMLEFT", 0, -4)
  rbar:SetPoint("RIGHT", -12, 0)
  p.reward, p.rewardBar = rw, rbar
  -- reward tracker: hover the strip for every reward of the season
  local hover = CreateFrame("Frame", nil, p)
  hover:SetPoint("TOPLEFT", rw, "TOPLEFT", 0, 2)
  hover:SetPoint("BOTTOMRIGHT", rbar, "BOTTOMRIGHT", 0, -2)
  hover:EnableMouse(true)
  hover:SetScript("OnEnter", function(self) ns.SafeCall("rewardTip", UC.RewardTooltip, self) end)
  hover:SetScript("OnLeave", function() GameTooltip:Hide() end)

  local line = p:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(0.18, 0.29, 0.41, 1)
  line:SetHeight(1)
  line:SetPoint("TOPLEFT", 1, -90)
  line:SetPoint("TOPRIGHT", -1, -90)

  p.cards = {}
  for i = 1, MAX_CARDS do
    local c = makeCard(p)
    c:SetPoint("TOPLEFT", 10, -CARDS_TOP - (i - 1) * (CARD_H + CARD_GAP))
    p.cards[i] = c
  end
  p.empty = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  p.empty:SetPoint("TOPLEFT", 14, -102)
  p.empty:SetPoint("RIGHT", -14, 0)
  p.empty:SetJustifyH("LEFT")
  p.empty:SetTextColor(0.62, 0.71, 0.78)
  p.empty:SetText(ns.L.CP_EMPTY)

  -- Build view: one text block, refreshed with the tree
  p.build = CreateFrame("Frame", nil, p)
  p.build:SetPoint("TOPLEFT", 12, -60)
  p.build:SetPoint("BOTTOMRIGHT", -12, 56)
  p.build.text = p.build:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  p.build.text:SetPoint("TOPLEFT")
  p.build.text:SetPoint("TOPRIGHT")
  p.build.text:SetJustifyH("LEFT")
  p.build.text:SetJustifyV("TOP")
  p.build.text:SetSpacing(2)
  p.build:Hide()

  p.unknown = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  p.unknown:SetPoint("BOTTOMLEFT", 12, 54)
  p.unknown:SetPoint("RIGHT", -12, 0)
  p.unknown:SetJustifyH("LEFT")
  p.unknown:SetTextColor(0.94, 0.71, 0.35)

  -- DungeonManager: best dungeon for the logged-in character (only when DungeonManager is installed)
  local dg = CreateFrame("Button", nil, p)
  dg:SetPoint("BOTTOMLEFT", 12, 72)
  dg:SetPoint("RIGHT", -12, 0)
  dg:SetHeight(28)
  dg.text = dg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  dg.text:SetAllPoints()
  dg.text:SetJustifyH("LEFT")
  dg.text:SetJustifyV("TOP")
  dg.text:SetTextColor(0.81, 0.90, 1)
  dg:SetScript("OnClick", function(self)
    local api = _G.DungeonManagerAPI
    if api and self.key then ns.SafeCall("openDungeon", api.Open, self.key) end
  end)
  p.dungeon = dg

  local mx = W.Button(p, ns.L.BTN_MATRIX, nil, 26)
  mx:SetPoint("BOTTOMLEFT", 12, 22)
  mx:SetPoint("BOTTOMRIGHT", p, "BOTTOM", -3, 22)
  local gv = W.Button(p, ns.L.BTN_GROUP, nil, 26)
  gv:SetPoint("BOTTOMLEFT", p, "BOTTOM", 3, 22)
  gv:SetPoint("BOTTOMRIGHT", -12, 22)
  local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local ver = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  ver:SetPoint("BOTTOMRIGHT", -12, 6)
  ver:SetText("v" .. (getMeta and getMeta("LegacyManager", "Version") or "?"))
  gv:SetScript("OnClick", function() ns.SafeCall("group", ns.UIGroup.Toggle) end)
  mx:SetScript("OnClick", function() ns.SafeCall("matrix", ns.UIMatrix.Toggle) end)

  -- more suggestions than fit: the mouse wheel pages through them, a line says how many are left
  p.more = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.more:SetPoint("BOTTOMLEFT", 12, 6)
  p.offset = 0
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(self, delta)
    if UC.Mode() ~= "copilot" then return end
    self.offset = math.max(0, (self.offset or 0) - delta)
    refreshOne(self)
  end)

  p:SetScript("OnShow", function() ns.Schedule("lmCopilot", 0, UC.Refresh) end)
  if standalone then UC.solo = p else UC.panel = p end
end

-- Own copilot window, for characters whose Legacy window is still locked
function UC.ToggleStandalone()
  build(true)
  if UC.solo:IsShown() then UC.solo:Hide() else UC.solo:Show() end
end

function UC.Refresh()
  for _, p in ipairs({ UC.panel, UC.solo }) do
    if p and p:IsVisible() then refreshOne(p) end
  end
end

local function setTab(b, on)
  if on then b:SetBackdropBorderColor(1, 0.82, 0, 1) b.label:SetTextColor(1, 0.82, 0)
  else b:SetBackdropBorderColor(W.C.border[1], W.C.border[2], W.C.border[3], 1) b.label:SetTextColor(W.C.text[1], W.C.text[2], W.C.text[3]) end
end

function UC.Mode()
  return ns.db.panelMode == "build" and "build" or "copilot"
end

function UC.SetMode(mode)
  ns.db.panelMode = mode
  UC.Refresh()
end

-- Build view: what the perks bring this character, staged changes, a reset, free points
local function buildText()
  local L, E, CQ, LO = ns.L, ns.Effects, ns.Consequences, ns.Loadouts
  local lines = {}
  local function head(t) if #lines > 0 then lines[#lines + 1] = " " end lines[#lines + 1] = U.Color(U.GOLD, t) end
  local function add(t, hex) lines[#lines + 1] = hex and U.Color(hex, t) or t end
  local level = D.Level()
  local cur = ns.committed or LO.CurrentRanks()

  local staged = CQ.Staged()
  if staged then
    head(L.BV_STAGED)
    for _, l in ipairs(CQ.Lines(staged, 6)) do
      add(l[1], ("ff%02x%02x%02x"):format(math.floor(l[2] * 255), math.floor(l[3] * 255), math.floor(l[4] * 255)))
    end
    add(L.BV_STAGED_FREE:format(staged.free), U.OK)
    add(L.BV_FINAL, U.WARN)
  end

  head(L.BV_SUMMARY)
  local sum = E.Summary(cur, level, 5)
  if #sum == 0 then add(L.BV_NOTHING, U.MUTED) end
  for _, x in ipairs(sum) do
    add(x.name .. " " .. x.rank .. ":  " .. U.Color(x.warn and U.WARN or "ffcfe6ff", x.text)
      .. (x.note and ("  " .. U.Color(U.MUTED, x.note)) or ""))
  end

  local p = LG.Points()
  if p.free > 0 then
    head(L.BV_FREE:format(p.free))
    local _, name = E.Suggest(level)
    add(name and L.BV_SUGGEST:format(name) or L.BV_SUGGEST_NONE, name and U.OK or U.MUTED)
  end

  if LO.Total(cur) > 0 then
    head(L.BV_RESET)
    local res = CQ.ForTarget({})
    if res.talentedLoss > 0 then add(L.CQ_TALENTED:format(res.talentedLoss, level), U.WARN) end
    if res.deficit > 0 then add(L.BV_RESET_CLASS, U.WARN) end
    add(res.cost and L.CQ_COST:format(GetMoneyString(res.cost, true)) or L.CQ_COST_UNKNOWN, U.MUTED)
  end
  return table.concat(lines, "\n")
end

refreshOne = function(p)
  local L = ns.L
  local v = view()
  local mode = UC.Mode()
  setTab(p.tabCopilot, mode == "copilot")
  setTab(p.tabBuild, mode == "build")
  p.sub:SetText((v == "hardcore" and (U.Color(U.WARN, L.CP_HC_TAG) .. "  ") or "") .. (CP.Goal(v) or ""))

  local building = mode == "build"
  p.build:SetShown(building)
  p.reward:SetShown(not building)
  p.rewardBar:SetShown(not building)
  if building then
    p.build.text:SetText(buildText())
    for _, card in ipairs(p.cards) do card:Hide() end
    p.empty:Hide()
    p.dungeon:Hide()
    p.unknown:SetText("")
    p.more:SetText("")
    return
  end

  local list, earned = LG.Rewards()
  local prev, nextEntry = 0, nil
  for _, e in ipairs(list) do
    if e.level <= earned then prev = e.level elseif not nextEntry then nextEntry = e end
  end
  if nextEntry then
    local names = table.concat(nextEntry.names, ", ")
    local missing = nextEntry.level - earned
    p.reward:SetText(missing == 1 and L.REWARD_NEXT_ONE:format(names) or L.REWARD_NEXT:format(missing, names))
    p.rewardBar:SetValue((earned - prev) / math.max(1, nextEntry.level - prev))
  else
    p.reward:SetText(L.REWARD_ALL)
    p.rewardBar:SetValue(1)
  end

  -- DungeonManager line first: it decides how much room the cards have
  local api = _G.DungeonManagerAPI
  local best = api and api.Suggest and (U.Try(api.Suggest, 1) or {})[1]
  local footer = best and 104 or 72
  local fit = math.floor((p:GetHeight() - CARDS_TOP - footer + CARD_GAP) / (CARD_H + CARD_GAP))
  fit = math.max(1, math.min(MAX_CARDS, fit))

  local items, unknown = CP.Suggestions(v)
  local offset = math.max(0, math.min(p.offset or 0, #items - fit))
  p.offset = offset
  for i, card in ipairs(p.cards) do
    local s = i <= fit and items[offset + i]
    if s then
      card.achievementID = s.ch.id
      card.suggestion = s
      local tracked = ns.Tracker and ns.Tracker.IsTracked(s.ch.id)
      card.title:SetText((tracked and "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t " or "") .. s.ch.name)
      card.plus:SetText("+" .. (s.ch.points or 1))
      card.who:SetText(s.who)
      local label, color = CP.EffortLabel(s.effort)
      card.time:SetText(U.Color(color, label))
      card.bar:SetValue(math.min(1, math.max(0, s.pct)))
      card.detail:SetText(s.detail or "")
      card:Show()
    else
      card.achievementID, card.suggestion = nil, nil
      card:Hide()
    end
  end
  p.empty:SetShown(#items == 0)
  local below = #items - offset - fit
  if below > 0 then p.more:SetText(L.CP_MORE:format(below))
  elseif offset > 0 then p.more:SetText(L.CP_MORE_UP)
  else p.more:SetText("") end

  if best then
    p.dungeon.key = best.key
    local xp = (best.xp and best.xp > 0) and (" · " .. L.CP_DUNGEON_XP:format(BreakUpLargeNumbers and BreakUpLargeNumbers(best.xp) or best.xp)) or ""
    p.dungeon.text:SetText(U.Color("ffffd100", "DungeonManager: ") .. L.CP_DUNGEON:format(best.name, best.open) .. xp)
    p.dungeon:Show()
  else
    p.dungeon.key = nil
    p.dungeon:Hide()
  end
  local teaser = CP.HardcoreTeaser()
  local old = #D.OldEntries()
  local text = (old == 1 and L.CP_OLD_ONE) or (old > 1 and L.CP_OLD:format(old))
    or (unknown == 1 and L.CP_UNKNOWN_ONE) or (unknown > 1 and L.CP_UNKNOWN:format(unknown)) or teaser or ""
  p.unknown:SetText(text)
end

-- Right-click on a card: track it, remind at a character's login, show it in the Legacy window
function UC.CardMenu(card)
  local L = ns.L
  local s = card.suggestion
  if not s then return end
  local TR = ns.Tracker
  W.OpenMenu(card, function(_, root)
    root:CreateTitle(s.ch.name)
    root:CreateButton(TR.IsTracked(s.ch.id) and L.TRK_UNTRACK or L.TRK_TRACK, function()
      TR.Toggle(s.ch.id)
      UC.Refresh()
    end)
    local c = s.char
    if c and c.guid and c.guid ~= UnitGUID("player") then
      root:CreateButton(L.TRK_REMEMBER:format(c.name or "?"), function() TR.Remember(s.ch.id, c) end)
    end
    if ShowLegacyChallenge then
      root:CreateButton(L.TRK_SHOW, function() ns.SafeCall("showChallenge", ShowLegacyChallenge, s.ch.id) end)
    end
  end)
end

function UC.RewardTooltip(owner)
  local L = ns.L
  local list, earned = LG.Rewards()
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:AddLine(L.REWARD_TRACK_TITLE:format(earned), 1, 0.82, 0)
  for _, e in ipairs(list) do
    local names = table.concat(e.names, ", ")
    if e.ready then GameTooltip:AddDoubleLine(e.level .. "  " .. names, L.REWARD_STATE_READY, 1, 1, 1, 1, 0.71, 0.35)
    elseif e.reached then GameTooltip:AddDoubleLine(e.level .. "  " .. names, L.REWARD_STATE_DONE, 0.56, 0.89, 0.62, 0.56, 0.89, 0.62)
    else GameTooltip:AddDoubleLine(e.level .. "  " .. names, L.REWARD_STATE_OPEN:format(e.level - earned), 0.62, 0.71, 0.78, 0.62, 0.71, 0.78) end
  end
  GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Hint line in Blizzard's challenge cards: who earned it, or who is closest
---------------------------------------------------------------------------
local function hintFor(id)
  local ch = CH.Get() and CH.byID and CH.byID[id]
  if not ch then return nil end
  if ch.completed then
    return ch.earnedBy and U.Color("ff9fd0ff", ns.L.HINT_EARNED:format(ch.earnedBy)) or nil
  end
  local s = CP.ForChallenge(ch, CP.Chars(view()), view())
  if not s then return nil end
  return U.Color("ff9fd0ff", ns.L.HINT_NEAR:format(s.who)) .. "  " .. U.Color("ffcfe6ff", s.detail or "")
end

local function decorate(_, frame, elementData)
  if not frame or not elementData then return end
  if not frame.lmHint then
    local fs = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 76, 12)
    fs:SetPoint("RIGHT", frame, "RIGHT", -60, 0)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    frame.lmHint = fs
  end
  local ok, text = pcall(hintFor, elementData.id)
  frame.lmHint:SetText(ok and text or "")
  frame.lmHint:SetShown(ok and text ~= nil)
end

local function attachHints()
  local pane = LegacySystemFrame.ChallengesPage and LegacySystemFrame.ChallengesPage.DetailPane
  local box = pane and pane.ScrollBox
  if not box or not box.RegisterCallback or not ScrollBoxListMixin then return end
  -- Not ScrollUtil.AddInitializedFrameCallback(..., true): its "existing frames" pass
  -- calls the callback as (frame, data) instead of (owner, frame, data), and it errors
  -- while the ScrollBox has no view yet.
  box:RegisterCallback(ScrollBoxListMixin.Event.OnInitializedFrame, decorate, owner)
  UC.scrollBox = box
  UC.RefreshHints()
end

function UC.RefreshHints()
  local box = UC.scrollBox
  if box and box:IsVisible() and box.GetView and box:GetView() then
    box:ForEachFrame(function(frame, elementData) decorate(nil, frame, elementData) end)
  end
end

---------------------------------------------------------------------------
function UC.Attach()
  if UC.attached or not LegacySystemFrame then return end
  UC.attached = true
  build()
  attachHints()
  UC.panel:SetShown(not ns.db.copilotHidden)
  LegacySystemFrame:HookScript("OnShow", function()
    if UC.panel then UC.panel:SetShown(not ns.db.copilotHidden) end
  end)
end

function UC.ToggleShown()
  ns.db.copilotHidden = not ns.db.copilotHidden
  if UC.panel then UC.panel:SetShown(not ns.db.copilotHidden) end
  U.Print(ns.db.copilotHidden and ns.L.CP_HIDDEN or ns.L.CP_SHOWN)
end

-- Character data changed (level, XP, skill): redraw what is visible.
function UC.Redraw()
  ns.Schedule("lmCopilot", 0.3, function()
    UC.Refresh()
    UC.RefreshHints()
    if ns.UIMatrix then ns.UIMatrix.Refresh() end
    if ns.Tracker then ns.Tracker.Refresh() end
  end)
end

-- Challenge data changed (achievement earned, criteria progress): rescan, then redraw.
function UC.DataChanged()
  CH.Invalidate()
  UC.Redraw()
end

-- Staged changes in the tree: switch to the build view once, so the preview is seen
function UC.TreeChanged()
  local staged = ns.Consequences.Staged()
  if staged and not UC.autoBuild then
    UC.autoBuild = true
    ns.db.panelMode = "build"
  elseif not staged then
    UC.autoBuild = nil
  end
  UC.Refresh()
end
