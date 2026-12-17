# Runs a LegacyManager test (Lua) against the mocked client: python3 run.py <test.lua>
# Needs lupa (pip install lupa). Exit code 1 when the test fails or a file does not load.
import os, sys
from lupa import lua51
here = os.path.dirname(os.path.abspath(__file__))
root = os.path.normpath(os.path.join(here, '..', '..')) + '/'
L = lua51.LuaRuntime(unpack_returned_tuples=True)
for f in ('fixture.lua', 'mock.lua'):
    L.execute(open(os.path.join(here, f), encoding='utf-8').read())
ns = L.eval('{}')
load = L.execute('return function(src, name, ns) local f, err = loadstring(src, "@" .. name) if not f then error(err) end return f("LegacyManager", ns) end')
failed = False
for line in open(root + 'LegacyManager.toc', encoding='utf-8'):
    f = line.strip().replace('\\', '/')
    if not f or f.startswith('#') or f.startswith('Libs/'):
        continue
    try:
        load(open(root + f, encoding='utf-8').read(), f, ns)
    except Exception as e:
        print('LOAD', f, e); failed = True
L.globals().ns = ns
L.execute(r'''
FAILS = {}
function expect(c, m) if not c then FAILS[#FAILS + 1] = tostring(m) end end
function Done(ok) if #FAILS > 0 then error("FAILED: " .. table.concat(FAILS, " | "), 0) end return ok end
-- event dispatch and the addon's scheduler
local function frameWith(script) for _, f in ipairs(FRAMES) do local sc = rawget(f, "_scripts") if sc and sc[script] and rawget(f, "_hidden") == nil or (sc and sc[script] and script == "OnEvent") then return f, sc[script] end end end
function Fire(event, ...)
  for _, f in ipairs(FRAMES) do
    local sc = rawget(f, "_scripts")
    if sc and sc.OnEvent then sc.OnEvent(f, event, ...) end
  end
end
function RunJobs(seconds)
  for _ = 1, 20 do
    CLOCK = CLOCK + (seconds or 30)
    for _, f in ipairs(FRAMES) do
      local sc = rawget(f, "_scripts")
      if sc and sc.OnUpdate then sc.OnUpdate(f, 0.1) end
    end
  end
end
function Login()
  Fire("ADDON_LOADED", "LegacyManager")
  Fire("PLAYER_LOGIN")
  Fire("PLAYER_ENTERING_WORLD")
  RunJobs()
end
''')
test = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, 'copilot.lua')
try:
    print(L.execute(open(test, encoding='utf-8').read()))
except Exception as e:
    print('ERR', e); failed = True
sys.exit(1 if failed else 0)
