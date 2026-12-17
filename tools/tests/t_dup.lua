-- An earlier 1.3 build already wrote the GUID entry: the old "First-" entry is a duplicate and goes
LegacyManagerDB = { version = 2, chars = {
  ["Pala-"] = { name = "Pala", class = "PALADIN", level = 40, profs = {} },
  [ME.guid] = { guid = ME.guid, name = "Pala Stonehill", class = "PALADIN", level = 41, profs = {} } } }
Login()
local chars = ns.db.chars
expect(chars["Pala-"] == nil, "duplicate old entry kept next to the GUID entry")
expect(chars[ME.guid] and chars[ME.guid].name == "Pala Stonehill", "GUID entry lost")
local n = 0
for _ in pairs(chars) do n = n + 1 end
expect(n == 1, "expected one character, got " .. n)
print("dup ok")
