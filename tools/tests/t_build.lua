-- Build view: what the perks do, staged changes with their consequences, reset, free points
RANK[110298], RANK[110301] = 5, 5     -- Talented 5, Well Rested 5: 10 of 14 spent
Login()
local E, CQ = ns.Effects, ns.Consequences
expect(E.TalentedPoints(5, 41) == 5, "Talented at 41")
expect(E.TalentedPoints(5, 57) == 3, "Talented at 57: " .. E.TalentedPoints(5, 57))
expect(E.TalentedPoints(5, 60) == 0, "Talented at 60")
local sum = E.Summary(ns.Loadouts.CurrentRanks(), 41, 5)
local out = {}
for _, x in ipairs(sum) do out[#out + 1] = x.name .. " " .. x.rank .. ": " .. x.text .. (x.note and (" " .. x.note) or "") end
expect(sum[1] and sum[1].text:find("%+5 class talent points"), "Talented line: " .. tostring(sum[1] and sum[1].text))
expect(sum[2] and sum[2].text:find("cap 172440 instead of 143700"), "Well Rested line: " .. tostring(sum[2] and sum[2].text))
-- stage Thrill of Adventure 2 (Adventure tree), see the preview
STAGED = { [110298] = 5, [110301] = 5, [110296] = 2 }
local st = CQ.Staged()
expect(st and #st.rows == 1 and st.rows[1].to == 2, "staged change not seen")
expect(st.free == 2, "free after staging: " .. tostring(st and st.free))
local sl = {}
for _, l in ipairs(CQ.Lines(st)) do sl[#sl + 1] = l[1] end
STAGED = nil
-- a loadout that drops Well Rested: Talented (needs 5 in Adventure) falls away with it
local res = CQ.ForTarget({ [110298] = 5 })
expect(res.needsReset, "reset not detected")
expect(#res.blocked == 1 and res.blocked[1].node == 110298, "Talented should fall away without Well Rested")
expect(res.talentedLoss == 5, "talented loss " .. res.talentedLoss)
local rl = {}
for _, l in ipairs(CQ.Lines(res)) do rl[#rl + 1] = l[1] end
-- the build view text (panel in build mode)
ns.UICopilot.Attach()
ns.db.panelMode = "build"
ns.UICopilot.Refresh()
local p = ns.UICopilot.panel
local text = p and p.build and p.build.text:GetText() or "?"
expect(text:find("What your perks do"), "build view empty")
expect(text:find("4 free points") or text:find("free points"), "free points missing")
expect(#ns.db.errors == 0, "errors: " .. (ns.db.errors[1] and ns.db.errors[1].msg or ""))
return Done("SUMMARY\n" .. table.concat(out, "\n") .. "\nSTAGED\n" .. table.concat(sl, "\n") .. "\nLOADOUT\n" .. table.concat(rl, "\n") .. "\nVIEW\n" .. text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
