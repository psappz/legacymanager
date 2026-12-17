local ADDON, ns = ...
local U = {}
ns.U = U

U.BLUE = "ff4fa3ff"
U.GOLD = "ffffd100"
U.WARN = "fff0b45a"
U.OK = "ff8fe39f"
U.MUTED = "ff9fb4c8"

function U.Color(hex, text) return "|c" .. hex .. tostring(text) .. "|r" end

function U.Print(msg)
  print(U.Color(U.BLUE, "LegacyManager") .. ": " .. tostring(msg))
end

function U.Timestamp() return date("%Y-%m-%d %H:%M:%S") end

-- Calls fn safely and returns its first result (nil on error or when fn is missing).
function U.Try(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c = pcall(fn, ...)
  if ok then return a, b, c end
  return nil
end

-- Like U.Try, but returns all results (nothing on error).
local function dropStatus(ok, ...)
  if ok then return ... end
end
function U.TryAll(fn, ...)
  if type(fn) ~= "function" then return end
  return dropStatus(pcall(fn, ...))
end

-- WoW Forever: characters have a first name and a surname (UnitName returns both), two characters
-- may share the first name, and the realm name is often empty at login. Characters are therefore
-- keyed by their GUID ("Player-6943-0B9ADF1D", the number also tells the rulesets apart) and shown
-- as "First Surname".
function U.FullName(unit)
  local name, surname = UnitName(unit or "player")
  if type(surname) == "string" and surname ~= "" then return name .. " " .. surname end
  return name or "?"
end

function U.CharKey()
  return UnitGUID("player") or U.LegacyCharKey()
end

-- Key used up to 1.2.x: "First-Realm" (realm often empty in Forever)
function U.LegacyCharKey()
  local name = UnitName("player") or "?"
  local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or GetRealmName() or "?"
  return name .. "-" .. realm
end

-- "≈ 40 min", "≈ 2.5 h", "≈ 3 d"
function U.Duration(minutes)
  local L = ns.L
  if not minutes then return nil end
  if minutes < 60 then return L.TIME_MIN:format(math.max(5, math.floor(minutes / 5 + 0.5) * 5)) end
  local h = minutes / 60
  if h < 10 then
    local t = (h < 3) and string.format("%.1f", math.floor(h * 2 + 0.5) / 2) or tostring(math.floor(h + 0.5))
    t = t:gsub("%.0$", "")
    if L.DECIMAL ~= "." then t = t:gsub("%.", L.DECIMAL) end
    return L.TIME_H:format(t)
  end
  if h < 48 then return L.TIME_H:format(tostring(math.floor(h + 0.5))) end
  return L.TIME_D:format(math.floor(h / 24 + 0.5))
end

function U.IsAddOnLoaded(name)
  if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(name) end
  return IsAddOnLoaded and IsAddOnLoaded(name)
end

---------------------------------------------------------------------------
-- Error log: errors in event handlers are kept in the saved variables, so an
-- error during logout can still be read after the next login (/lm errors).
---------------------------------------------------------------------------
local function logError(where, err, stack)
  stack = stack or (debugstack and debugstack(3, 12, 0)) or ""
  local db = ns.db
  if db then
    db.errors = db.errors or {}
    table.insert(db.errors, 1, { t = U.Timestamp(), where = where, msg = tostring(err), stack = stack })
    while #db.errors > 20 do table.remove(db.errors) end
    db.unseenErrors = true
  end
  if not ns.leaving then U.Print(U.Color(U.WARN, tostring(err)) .. "  (/lm errors)") end
end
ns.LogError = logError

-- The handler runs at the error site, so the logged stack shows where it failed.
local lastStack
local function captureStack(err)
  lastStack = debugstack and debugstack(2, 12, 0) or nil
  return err
end

function ns.SafeCall(where, fn, ...)
  local ok, err = xpcall(fn, captureStack, ...)
  if not ok then logError(where, err, lastStack); lastStack = nil end
  return ok, err
end

---------------------------------------------------------------------------
-- Scheduler without timer objects (WoW Forever limits an addon to 500 timers).
-- A job with the same name replaces the pending one, which also debounces.
---------------------------------------------------------------------------
local due, ticker = {}, CreateFrame("Frame")
ticker:Hide()
local ready = {}
ticker:SetScript("OnUpdate", function(self)
  local now = GetTime()
  -- Collect first: a job may schedule new jobs, and adding keys to `due`
  -- while pairs() walks it is undefined ("invalid key to 'next'").
  for name, job in pairs(due) do
    if now >= job.at then ready[#ready + 1] = name end
  end
  for i = 1, #ready do
    local name = ready[i]
    ready[i] = nil
    local job = due[name]
    -- An earlier job may have unscheduled or rescheduled this one.
    if job and now >= job.at then
      due[name] = nil
      ns.SafeCall(name, job.fn)
    end
  end
  if not next(due) then self:Hide() end
end)

function ns.Schedule(name, delay, fn)
  due[name] = { at = GetTime() + delay, fn = fn }
  ticker:Show()
end

function ns.Unschedule(name) due[name] = nil end
