-- Loads, logs in, opens the Legacy window: no error in the error log, the character is keyed by GUID
Login()
expect(ns.active, "not active")
expect(ns.db.chars[ME.guid] ~= nil, "no entry under the GUID")
expect(ns.db.chars[ME.guid].name == "Pala Stonehill", "name without surname: " .. tostring(ns.db.chars[ME.guid] and ns.db.chars[ME.guid].name))
expect(#ns.db.errors == 0, "errors: " .. (ns.db.errors[1] and ns.db.errors[1].msg or ""))
return Done("load ok")
