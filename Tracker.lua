local ADDON, ns = ...
local U, W, CH, CP = ns.U, ns.W, ns.Challenges, ns.Copilot
local TR = {}
ns.Tracker = TR

-- Legacy challenges cannot be followed in Blizzard's objective tracker ("Untrackable", checked
-- in the client in December 2026). LegacyManager has its own slim box for up to three of them.

local MAX, ROW_H = 3, 34

local function view() return (ns.Data.IsHardcore() and "hardcore") or "normal" end

function TR.IsTracked(id)
  for _, x in ipairs(ns.db.tracked) do if x == id then return true end end
  return false
end

function TR.Toggle(id)
  local list = ns.db.tracked
  for i, x in ipairs(list) do
    if x == id then table.remove(list, i); TR.Refresh(); return false end
  end
  if #list >= MAX then table.remove(list, 1) end
  list[#list + 1] = id
  TR.Refresh()
  return true
end

-- Remind once at the next login of a character
function TR.Remember(id, c)
  if not (c and c.guid) then return end
  ns.db.remind[c.guid] = { id = id, at = time() }
  U.Print(ns.L.TRK_REMEMBERED:format(c.name or "?"))
end

function TR.RemindOnLogin()
  local guid = UnitGUID("player")
  local r = guid and ns.db.remind[guid]
  if not r then return end
  ns.db.remind[guid] = nil
  local ch = CH.Get() and CH.byID and CH.byID[r.id]
  if not ch or ch.completed then return end
  local s = CP.ForChallenge(ch, CP.Chars(view()), view())
  U.Print(U.Color(U.GOLD, ns.L.TRK_REMIND:format(ch.name)) .. (s and s.detail and ("  " .. s.detail) or ""))
end

local function build()
  if TR.frame then return end
  local f = W.Box(UIParent, 250, 40)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint()
    ns.db.trackerPos = { point, rel, x, y }
  end)
  local pos = ns.db.trackerPos
  if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else f:SetPoint("RIGHT", UIParent, "RIGHT", -60, 120) end
  f.head = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.head:SetPoint("TOPLEFT", 8, -6)
  f.head:SetText("LegacyManager")
  f.head:SetTextColor(0.31, 0.64, 1)
  W.Close(f, function() wipe(ns.db.tracked); TR.Refresh(); U.Print(ns.L.TRK_CLEARED) end)
  f.rows = {}
  for i = 1, MAX do
    local r = CreateFrame("Button", nil, f)
    r:SetPoint("TOPLEFT", 8, -24 - (i - 1) * ROW_H)
    r:SetPoint("RIGHT", -8, 0)
    r:SetHeight(ROW_H - 2)
    r.title = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.title:SetPoint("TOPLEFT")
    r.title:SetPoint("RIGHT")
    r.title:SetJustifyH("LEFT")
    r.title:SetWordWrap(false)
    r.title:SetTextColor(1, 0.82, 0)
    r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.sub:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -2)
    r.sub:SetPoint("RIGHT")
    r.sub:SetJustifyH("LEFT")
    r.sub:SetWordWrap(false)
    r.sub:SetTextColor(0.81, 0.90, 1)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetScript("OnClick", function(self, button)
      if not self.id then return end
      if button == "RightButton" then TR.Toggle(self.id)
      elseif ShowLegacyChallenge then ns.SafeCall("showChallenge", ShowLegacyChallenge, self.id) end
    end)
    f.rows[i] = r
  end
  TR.frame = f
end

function TR.Refresh()
  if not ns.db then return end
  local list = ns.db.tracked
  -- completed challenges leave the box by themselves
  for i = #list, 1, -1 do
    local ch = CH.byID and CH.byID[list[i]]
    if ch and ch.completed then table.remove(list, i) end
  end
  if #list == 0 then if TR.frame then TR.frame:Hide() end return end
  build()
  local f = TR.frame
  local chars = CP.Chars(view())
  for i, r in ipairs(f.rows) do
    local id = list[i]
    local ch = id and CH.Get() and CH.byID[id]
    if ch then
      r.id = id
      local s = CP.ForChallenge(ch, chars, view())
      r.title:SetText(ch.name)
      local parts = {}
      if s and s.minutes then parts[#parts + 1] = U.Duration(s.minutes) end
      if s and s.who then parts[#parts + 1] = s.who end
      if not s then parts[#parts + 1] = ns.L.TRK_NO_PROGRESS end
      r.sub:SetText(table.concat(parts, " · "))
      r:Show()
    else
      r.id = nil
      r:Hide()
    end
  end
  f:SetHeight(28 + #list * ROW_H)
  f:Show()
end
