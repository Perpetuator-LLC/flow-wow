-- Self-tests for hiding a step for a while (0.35.871: Nav.lua N:HideFor, "Later: hide for 30 minutes").
-- "Instead of just hide, hide the next step for 30 minutes or something like that": a caravan's giver
-- who isn't back yet, so go do another quest and come back. The saved table it touches is put back.

local _, ns = ...

ns:Register("test", "route: a step hidden for a while comes back by itself", function(t)
    local N = ns.nav
    local hidden = { a = true, b = 1000, c = 5000 }
    t:eq(N.ExpireHidden(hidden, 2000), 1, "one whose time is up comes back")
    t:ok(hidden.a == true and hidden.b == nil and hidden.c == 5000, "a plain hide stays, one still waiting stays")
    t:eq(N.HiddenUntilText(true), nil, "a plain hide has no time")
    t:ok((N.HiddenUntilText(5000) or ""):find("^back at %d%d:%d%d$") ~= nil, "a timed one says when it's back")
    t:eq(N.LATER_SECS, 1800, "30 minutes")
end)

ns:Register("test", "click: Later hides a step for 30 minutes, and never turns a plain hide into a timed one", function(t)
    local N = ns.nav
    ns.db.nav.hidden = ns.db.nav.hidden or {}
    local H = ns.db.nav.hidden
    local key, key2 = "test:later:987654880", "test:later:987654881"
    local item = N.LaterItem({ key = key })
    t:eq(item.text, "Later: hide for 30 minutes", "the menu entry")
    local ok = pcall(item.func)
    local v = H[key]
    t:ok(ok and type(v) == "number" and v > time() + 1700 and v <= time() + 1800, "clicked: hidden until 30 minutes from now")
    H[key2] = true
    pcall(N.HideFor, N, key2, 60)
    t:eq(H[key2], true, "a step hidden for good stays hidden for good")
    H[key], H[key2] = nil, nil
end)
