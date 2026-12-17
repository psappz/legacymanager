-- Duplicates: an earlier 1.3 build already wrote the GUID entry, or another character has its GUID entry
LegacyManagerDB = { version = 2, chars = {
  ["Pala-"] = { name = "Pala", class = "PALADIN", level = 40, profs = {} },
  ["Neo-"] = { name = "Neo", class = "WARLOCK", level = 1 },
  ["Player-6946-00000002"] = { guid = "Player-6946-00000002", name = "Neo Bank", class = "WARLOCK", level = 1 },
  ["Quadro-"] = { name = "Quadro", class = "DRUID", level = 1 },
  [ME.guid] = { guid = ME.guid, name = "Pala Stonehill", class = "PALADIN", level = 41, profs = {} } } }
Login()
local chars = ns.db.chars
expect(chars["Pala-"] == nil, "duplicate of the logged-in character kept")
expect(chars["Neo-"] == nil, "duplicate of another character kept")
expect(chars["Quadro-"] ~= nil, "entry without GUID entry removed before /lm cleanup")
expect(chars[ME.guid] and chars[ME.guid].name == "Pala Stonehill", "GUID entry lost")
local old = ns.Data.OldEntries()
expect(#old == 1 and old[1] == "Quadro", "old entries: " .. table.concat(old, ","))
SlashCmdList.LEGACYMANAGER("cleanup")
expect(#ns.Data.OldEntries() == 0, "old entries after cleanup")
expect(chars["Quadro-"] == nil, "/lm cleanup left an old entry")
local n = 0
for _ in pairs(chars) do n = n + 1 end
expect(n == 2, "expected two characters, got " .. n)
return Done("dup ok")
