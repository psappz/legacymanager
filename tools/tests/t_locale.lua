-- Every translation has the same placeholders as the English text
local en = ns._LOCALES.enUS
local bad = {}
for code, t in pairs(ns._LOCALES) do
  if code ~= "enUS" and code ~= "enGB" then
    for k, v in pairs(t) do
      local e = en[k]
      if e then
        local a, b = {}, {}
        for p in e:gmatch("%%[%d%.]*[dsf%%]") do a[#a + 1] = p end
        for p in v:gmatch("%%[%d%.]*[dsf%%]") do b[#b + 1] = p end
        if table.concat(a, ",") ~= table.concat(b, ",") then bad[#bad + 1] = code .. "." .. k end
      else bad[#bad + 1] = code .. "." .. k .. " (not in enUS)" end
    end
  end
end
expect(#bad == 0, "placeholders differ: " .. table.concat(bad, ", "))
local missing = {}
for k in pairs(en) do if not ns._LOCALES.deDE[k] then missing[#missing + 1] = k end end
expect(#missing == 0, "missing in deDE: " .. table.concat(missing, ", "))
return Done("locale ok")
