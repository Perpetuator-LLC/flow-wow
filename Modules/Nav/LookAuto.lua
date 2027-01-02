-------------------------------------------------------------------------------
-- Flow - Nav/LookAuto.lua
-- Flow Look's Auto (26.53.304): what it looks for follows the steps the Flow Tracker shows, without a click.
--
-- "Can we have an auto mode for the Flow Look so it just auto-adds things as they come on, but if I have custom ones those stay
-- too, so it just adds and removes the current things it is suggesting, but leaves mine."
--
--   What         the mobs to kill or loot of the steps where you are (RT.AreaNow: the tracker's own rows, folded or hidden too), and
--                whoever your next step sends you to. A mode that changes the steps shown changes Auto with them.
--   Where kept   beside the eyes' steps (ns.db.look.track.list, LookEye.lua), marked auto: the macro, the sound, "near" and the
--                window know them already. Kept over a /reload, so the macro isn't written for nothing, and looked at again once
--                the route is made. Never among the names you typed, nor those an eye of yours set (d.eyed), nor "Up"'s.
--   Yours        names you typed or picked and eyes you clicked on stay as they are, and come first. With Auto on your own names
--                aren't put aside for the eyes: they're all looked for.
--   Off by hand  an eye turned off while Auto is on stays off until its step is done (d.autoOff, saved), its mobs left out of
--                other steps too, or they'd be back by another eye.
--   When         once a second it's asked whether the route or where you stand changed: almost always not. A change waits until the
--                steps have settled, so a few that shuffle write the macro once. In a fight and on a flight it waits; in a dungeon,
--                a battleground or a raid Auto's go out once and nothing is asked until you're outside (the game's groups and the
--                key are for other things there; an eye still works).
--   The switch   ns.db.look.auto: the eye on the tracker's title bar, the tick in Flow Look's menus, in its window and on Flow's page.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local L = ns.look
local E = ns.lookEye
if not (L and E) then return end

E.AUTO_SETTLE = 2     -- seconds the same steps stand before they're set
E.AUTO_MOST = 8       -- and the longest that waits while they go on changing
E.AUTO_AGAIN = 10     -- seconds after which it's looked at again though nothing seemed to change
E.AUTO_LOGIN = 5      -- seconds after loading before the route is believed
E.AUTO_WORDS = "Auto: follow my steps"
E.AUTO_LABEL = "Flow Look follows my steps (Auto)"

local function db() return ns.db and ns.db.look end
function E.AutoOn() local d = db(); return d ~= nil and d.auto == true end

-------------------------------------------------------------------------------
-- Pure: whose is whose
-------------------------------------------------------------------------------
-- A list of steps in two: the eyes you clicked, and Auto's.
function E.Split(list)
    local hand, auto = {}, {}
    for _, e in ipairs(list or {}) do
        if e.auto then auto[#auto + 1] = e else hand[#hand + 1] = e end
    end
    return hand, auto
end
local function listOf(d) return d and type(d.track) == "table" and d.track.list or nil end
function E.Autos(d) return (select(2, E.Split(listOf(d or db())))) end
-- The names that are yours: typed, picked or by an eye you clicked. (names: all of them.)
function E.NotAuto(names)
    local d = db()
    local hand, auto = E.Split(listOf(d))
    if #auto == 0 then return names end
    local yours, out = {}, {}
    for _, n in ipairs(E.Union(hand, d.track.keepOwn and (d.track.own or {}).names or nil)) do yours[n:lower()] = true end
    for _, n in ipairs(names) do if yours[n:lower()] then out[#out + 1] = n end end
    return out
end
-- What stands in the window's box: yours, never Auto's (saving the window would make them yours). -> names, exact
function E.Box(d)
    local hand, auto = E.Split(listOf(d))
    if #auto == 0 then return d.names or {}, d.exact end
    local own = d.track.own or {}
    return E.Union(hand, d.track.keepOwn and own.names or nil), E.Exact(d)
end
-- The box's names with Auto's after them. -> names, exact (L.Match's)
function E.WithAuto(names, exact)
    local d = db()
    local hand, auto = E.Split(listOf(d))
    if #auto == 0 then return names, exact end
    local all, whole = E.Union(auto, names), exact
    if not exact then
        whole = {}
        for _, n in ipairs(E.Union(auto, E.Union(hand))) do whole[n:lower()] = true end
    end
    return all, whole
end

-------------------------------------------------------------------------------
-- Pure: what Auto looks for
-------------------------------------------------------------------------------
-- lead: the first step's spec (E.For's) or nil; area: those of the steps here (E.AreaSpecs'); o: { mine = { [key] = true } (eyes you
-- clicked), off = { [key] = { names } } (turned off by hand), over(step) -> has it ended? } -> the list, the first step's first
function E.AutoPlan(lead, area, o)
    local gone, had, out = {}, {}, {}
    for _, e in pairs(o.off or {}) do for _, n in ipairs(e.names or {}) do gone[n:lower()] = true end end
    local function add(s)
        if not s or had[s.key] then return end
        had[s.key] = true
        if o.mine[s.key] or (o.off or {})[s.key] or o.over(s.step) then return end
        local names, cut = {}, nil
        for _, n in ipairs(s.names or {}) do
            if gone[n:lower()] then cut = true else names[#names + 1] = n end
        end
        if #names == 0 then return end
        out[#out + 1] = { key = s.key, step = s.step, names = names, text = s.text, common = s.common, friendly = s.friendly, cut = cut, auto = true }
    end
    add(lead)
    for _, s in ipairs(area or {}) do add(s) end
    return out
end
-- A list as one text, whatever its order: the same text, nothing to change.
function E.AutoSig(list)
    local out = {}
    for i, e in ipairs(list or {}) do
        local names = {}
        for k, n in ipairs(e.names or {}) do names[k] = n end
        table.sort(names)
        out[i] = tostring(e.key) .. "=" .. table.concat(names, "/")
    end
    table.sort(out)
    return table.concat(out, "|")
end
-- What a change was, in words: "added Panther (1:1); gone Raptor (2:1)", or nil (the same).
function E.AutoDiff(was, now)
    local function byKey(list) local t = {} for _, e in ipairs(list) do t[e.key] = E.AutoSig({ e }) end return t end
    local old, new, out = byKey(was), byKey(now), {}
    local function say(word, list, other)
        local who = {}
        for _, e in ipairs(list) do if other[e.key] ~= E.AutoSig({ e }) then who[#who + 1] = L.Few(e.names, 3) .. " (" .. tostring(e.key) .. ")" end end
        if #who > 0 then out[#out + 1] = word .. " " .. L.Few(who, 6) end
    end
    say("added", now, old)
    say("gone", was, new)
    return #out > 0 and table.concat(out, "; ") or nil
end

-------------------------------------------------------------------------------
-- Now
-------------------------------------------------------------------------------
-- Of this session: { ok = the eyes' list it was right for, plan, p, at (when it was looked at), sig, since, first (a change that
-- settles), fought, quiet (why it waits: the diagnostics) }
E.autoRun = {}
E.offGone = {}
function E.AutoSoon() E.autoRun.ok, E.autoRun.fought = nil, true end   -- (looked at again at the next second, and set at once)

local function over(step) return E.Ended(step, E.game) ~= nil end
-- The first step's people or mobs (they go first after yours), with Auto on; else nil.
function E.AutoLead()
    local plan = E.AutoOn() and ns.nav.plan
    return plan and plan[1] and E.For(plan[1].goal) or nil
end
-- hand: the eyes you clicked (nil: those on now). -> the list, or nil: the route isn't made yet, or you can't be anywhere on it
function E.AutoWants(hand)
    local d, N, RT = db(), ns.nav, ns.routeTracker
    local plan = N.plan
    if L.Place() ~= "" or ns.going.Flight() or not plan then return nil end
    if #plan == 0 then return #(N:Goals() or {}) > 0 and {} or nil end
    local on, autos = E.Split(listOf(d))
    local mine, stay = {}, {}
    for _, e in ipairs(hand or on) do mine[e.key] = true end
    for _, e in ipairs(autos) do stay[e.key] = true end
    local area, lead = E.AreaSpecs(RT.AreaNow(plan, stay)), E.AutoLead()
    if #area == 0 and not (lead and not lead.friendly) then
        -- (The mob of the quest you selected in the game or Questie's tracker: "the mob your step names" had it, when no step here has one.)
        local sel = L.StepNow()
        local key = sel and sel.picked and (sel.quest .. ":" .. sel.objective)
        for _, g in ipairs(key and N:Goals() or {}) do if g.key == key then area[1] = E.For(g) end end
    end
    return E.AutoPlan(lead, area, { mine = mine, off = d.autoOff, over = over })
end
-- Sets the eyes you clicked (hand; nil: as they are) and Auto's list (want).
function E.AutoSet(want, hand, why)
    local tr = E.Track()
    local on, was = E.Split(tr and tr.list)
    local at, list = {}, {}
    for _, e in ipairs(was) do at[e.key] = e.at end
    for _, e in ipairs(hand or on) do list[#list + 1] = e end
    for _, e in ipairs(want) do e.at = e.at or at[e.key]; list[#list + 1] = e end
    local diff = E.AutoDiff(was, want)
    if diff then E.Note("Auto: " .. diff .. (why and (" (" .. why .. ")") or "")) end
    E.Set(E.Kept(list), tr and tr.keepOwn)
    E.autoRun = { fought = nil, ok = (db() or {}).track or "none", plan = ns.nav.plan, p = ns.nav:PlayerPos(), at = GetTime(), loaded = E.autoRun.loaded }
end
-- At once, for a click: with Auto's as they should be now, or as they are where that can't be told.
local function setNow(hand)
    local want, known = E.AutoWants(hand), true
    if not want then
        local mine = {}
        for _, e in ipairs(hand) do mine[e.key] = true end
        want, known = E.AutoPlan(nil, E.Autos(), { mine = mine, off = (db() or {}).autoOff, over = function() return false end }), false
    end
    E.AutoSet(want, hand)
    if not known then E.autoRun.ok = nil end
end

-- On or off (this character's). Off takes out what Auto added and nothing else.
function E.SetAuto(on)
    local d = db()
    if not d then return end
    on = on and true or nil
    if (d.auto or nil) == on then return end
    E.Track()
    d.auto = on
    E.Note(on and "Auto on" or "Auto off")
    local hand = E.Split(listOf(d))
    if not on then E.AutoSet({}, hand) return end
    -- (The one left by Ctrl + click goes back to Auto's, when it's one of the steps here; else it stays, an eye of yours.)
    local keep, back = {}, {}
    for _, e in ipairs(hand) do if not e.only then keep[#keep + 1] = e end end
    for _, e in ipairs(E.AutoWants(keep) or {}) do back[e.key] = true end
    keep = {}
    for _, e in ipairs(hand) do
        if not (e.only and back[e.key]) then e.only = nil; keep[#keep + 1] = e end
    end
    setNow(keep)
    E.SayKey(d.names or {})
end
function E.ToggleAuto() E.SetAuto(not E.AutoOn()) end

-- An eye clicked with Auto on (E.Click). Lit: off, and it stays off until its step is done. Not lit: back to Auto, when it would have
-- it; else an eye of yours. only: Ctrl held: this one alone, so Auto goes off. -> what it did
function E.AutoClick(rowSpecs, only)
    local d, tr = db(), E.Track()
    local names, exact, fromStep = L.Names()
    local state = E.State(rowSpecs, names, exact, fromStep, tr)
    local who = L.Few(E.NamesOf(rowSpecs), 4) .. " (" .. rowSpecs[1].key .. ")"
    local off = d.autoOff or {}
    d.autoOff = off
    local own = tr and tr.own or d
    local function mine(s) d.eyed = E.WithEyed(d.eyed, s, own.names) end
    if only then
        d.auto = nil
        for _, s in ipairs(rowSpecs) do off[s.key] = nil; mine(s) end
        local list = E.Kept(rowSpecs)
        for _, e in ipairs(list) do e.only = true end
        E.Note("only: " .. who .. ", and Auto off")
        E.Set(list, nil)
        E.SayKey(E.NamesOf(rowSpecs))
        return "only"
    end
    local hand = E.Split(tr and tr.list)
    if E.Lit(state) then
        for _, s in ipairs(rowSpecs) do off[s.key] = { key = s.key, step = s.step, names = s.names, text = s.text } end
        local rest = E.DropOwn(own.names, own.exact, rowSpecs)   -- (yours for the same mob: off is off)
        local left, others = {}, {}
        for _, e in ipairs(E.Without(hand, rowSpecs)) do left[#left + 1] = e end
        if #rest < #(own.names or {}) then
            E.Remember(d, own)
            -- (A part of a name you typed can light more eyes than this one: the others stay, as in E.Click.)
            others = E.Adopt(E.All(), rowSpecs, function(s)
                return E.State({ s }, names, exact, fromStep, tr) == "own" and not E.State({ s }, rest, own.exact) and "own" or nil
            end)
        end
        own.names = rest
        E.Note("off by hand: " .. who)
        local back = {}
        for _, e in ipairs(#others > 0 and E.AutoWants(left) or {}) do back[e.key] = true end
        for _, s in ipairs(others) do if not back[s.key] then mine(s); left[#left + 1] = s end end
        setNow(left)
        return "stop"
    end
    local lit = {}
    for _, n in ipairs(E.NamesOf(rowSpecs)) do lit[n:lower()] = true end
    for k, e in pairs(off) do
        local same = true
        for _, n in ipairs(e.names or {}) do same = same and lit[n:lower()] == true end
        if same then off[k] = nil end
    end
    local back, more = {}, {}
    for _, e in ipairs(E.AutoWants(hand) or {}) do back[e.key] = not e.cut end
    for _, e in ipairs(E.Without(hand, rowSpecs)) do more[#more + 1] = e end
    for _, s in ipairs(rowSpecs) do if not back[s.key] then mine(s); more[#more + 1] = s end end
    E.Note("on by hand: " .. who)
    setNow(more)
    E.SayKey(E.NamesOf(rowSpecs))
    return "add"
end

-- Steps turned off by hand that are over: nothing to leave alone any more. -> how many
function E.OffWeed(g, now, ready)
    local d, n = db(), 0
    if not (d and ready and d.autoOff) then return 0 end
    for k, e in pairs(d.autoOff) do
        local how = E.Ended(e.step, g)
        if how == "gone" then
            E.offGone[k] = E.offGone[k] or now
            if now - E.offGone[k] < E.GONE_SECS then how = nil end
        else E.offGone[k] = nil end
        if how then
            d.autoOff[k], E.offGone[k] = nil, nil
            E.Note("its step is over, no longer off by hand: " .. L.Few(e.names or {}, 4) .. " (" .. tostring(k) .. ")")
            n = n + 1
        end
    end
    if n > 0 then E.autoRun.ok = nil end
    return n
end

-- Once a second. fight: the tests say it. -> what it did: nil (off), "fight", "inside", "wait", "same", "settling", "set"
function E.AutoTick(now, fight)
    local d, run = db(), E.autoRun
    if not (d and d.auto) then return nil end
    if fight == nil then fight = InCombatLockdown() end
    if fight then run.fought = true return "fight" end
    run.loaded = run.loaded or now
    if L.Place() ~= "" then
        if #E.Autos(d) > 0 then E.AutoSet({}, nil, "you're inside") end
        run.ok = nil
        return "inside"
    end
    if ns.going.Flight() or ns.nav.Busy() or now - run.loaded < E.AUTO_LOGIN then return "wait" end
    local p = ns.nav:PlayerPos()
    local far = p and not (run.p and run.p.cont == p.cont and A.Dist(run.p.wx, run.p.wy, p.wx, p.wy) < E.WALKED)
    if run.ok == (d.track or "none") and run.plan == ns.nav.plan and not far and now - run.at < E.AUTO_AGAIN then return "same" end
    local want = E.AutoWants()
    if not want then return "wait" end
    local sig = E.AutoSig(want)
    if sig == E.AutoSig(E.Autos(d)) then
        E.autoRun = { ok = d.track or "none", plan = ns.nav.plan, p = p, at = now, loaded = run.loaded }
        return "same"
    end
    -- (As a fight ends it's set at once: that's the moment between two, and the macro is written then anyway.)
    if sig ~= run.sig then run.sig, run.since, run.first = sig, now, run.first or now end
    if not run.fought and now - run.since < E.AUTO_SETTLE and now - run.first < E.AUTO_MOST then return "settling" end
    E.AutoSet(want)
    return "set"
end

-------------------------------------------------------------------------------
-- What it looks for, and who set each: a list to take one out of
-------------------------------------------------------------------------------
E.WHOSE = { own = "yours", eye = "yours", auto = "Auto", off = "off" }
-- Pure: d: the saved settings. -> { { who = "own" | "eye" | "auto" | "off", names, e (the step; own: none) } }
function E.Listed(d)
    local out, tr = {}, type(d.track) == "table" and d.track or nil
    for _, n in ipairs(tr and (tr.keepOwn and (tr.own or {}).names or {}) or d.names or {}) do out[#out + 1] = { who = "own", names = { n } } end
    local hand, auto = E.Split(tr and tr.list)
    for _, e in ipairs(hand) do out[#out + 1] = { who = "eye", names = e.names, e = e } end
    for _, e in ipairs(auto) do out[#out + 1] = { who = "auto", names = e.names, e = e } end
    local off = {}
    for _, e in pairs(d.auto and d.autoOff or {}) do off[#off + 1] = { who = "off", names = e.names, e = e } end
    table.sort(off, function(a, b) return tostring(a.e.key) < tostring(b.e.key) end)
    for _, o in ipairs(off) do out[#out + 1] = o end
    return out
end
-- A name of yours taken out. (Up in the window's box still has it.)
function E.TakeOut(name)
    local d, tr = db(), E.Track()
    if not d then return end
    local own, rest = tr and tr.own or d, {}
    E.Remember(d, own)
    for _, n in ipairs(own.names or {}) do if n ~= name then rest[#rest + 1] = n end end
    own.names = rest
    E.Note("taken out, one of yours: " .. tostring(name))
    if tr then E.Set(tr.list, #rest > 0) else E.Apply() end
end
local LIST_TIPS = {
    own = "You typed or picked it. Click: take it out.",
    eye = "You clicked its eye on the Flow Tracker. It goes when its step is done. Click: take it out.",
    auto = "Auto looks for it while its step is on your list and you're near. Click: off, until its step is done.",
    off = "You turned it off. Auto leaves it alone until its step is done. Click: on again.",
}
-- Menu entries (a pop-out: a title and its rows), or {}.
function E.ListRows(d)
    local list = E.Listed(d or {})
    if #list == 0 then return {} end
    local out = { { title = true, text = "What it looks for" } }
    for _, r in ipairs(list) do
        out[#out + 1] = { text = L.Few(r.names, 3) .. " (" .. E.WHOSE[r.who] .. ")", checked = r.who ~= "off",
            tip = (r.e and r.e.text and (tostring(r.e.text) .. ". ") or "") .. LIST_TIPS[r.who],
            func = function() if r.who == "own" then E.TakeOut(r.names[1]) else E.Click({ r.e }) end end }
    end
    return out
end
E.AUTO_TIP = "Flow Look looks for the mobs to kill or loot of the steps you're shown where you are, and whoever your next step sends you to. "
    .. "They come and go with your steps. What you typed, picked or clicked stays, and comes first."
-- The tick in Flow Look's menus.
function E.AutoRow()
    return { text = E.AUTO_WORDS, same = E.AUTO_LABEL, checked = E.AutoOn(), tip = E.AUTO_TIP, func = E.ToggleAuto }
end

-------------------------------------------------------------------------------
-- The eye on the Flow Tracker's title bar
-------------------------------------------------------------------------------
-- Pure: its tooltip. v: { on, inside, names (Auto's now), yours (names), off (names turned off by hand), key, find (E.FindLine's),
-- fight, platesOff }
function E.AutoTip(v)
    local out = { "Flow Look: Auto" }
    if not v.on then out[2] = "Off. Click: on. " .. E.AUTO_TIP
    else
        out[2] = "On. " .. E.AUTO_TIP .. " Click: off."
        out[3] = v.inside and "In here it adds none: click a step's eye for one."
            or #v.names > 0 and "Now: " .. L.Few(v.names, 12) .. "." or "Now: nobody. No step here has a mob to kill or loot."
    end
    if #v.yours > 0 then out[#out + 1] = "Yours" .. (v.on and ", first: " or ": ") .. L.Few(v.yours, 8) .. "." end
    if v.on and #v.off > 0 then out[#out + 1] = "Off until their step is done: " .. L.Few(v.off, 8) .. ". Click their eye to bring one back." end
    if v.on and v.find then
        out[#out + 1] = v.find .. " Its macro has room for a few names: the nearest and quickest are in it, and they change as you walk."
    end
    out[#out + 1] = v.key and (v.key .. " targets one nobody has tagged, the nearest as far as the game tells Flow.")
        or "No key targets them yet. Right-click: set one."
    if v.platesOff then out[#out + 1] = "Enemy nameplates are off (V): Flow sees them only with those on." end
    if v.fight then out[#out + 1] = "In a fight: the watching changes now, the key's macro as the fight ends." end
    out[#out + 1] = "Right-click: Flow Look's menu."
    return out
end
local function tipNow()
    local d, key = db() or {}, L.AnyKey()
    local hand, auto = E.Split(listOf(d))
    local tr = type(d.track) == "table" and d.track or nil
    local all, off = L.Names(), {}
    for _, e in pairs(d.autoOff or {}) do off[#off + 1] = e end
    table.sort(off, function(a, b) return tostring(a.key) < tostring(b.key) end)
    return E.AutoTip({ on = d.auto == true, inside = L.Place() ~= "", names = E.Union(auto),
        yours = E.Union(hand, tr and (tr.keepOwn and (tr.own or {}).names or {}) or d.names), off = E.Union(off),
        key = key and L.KeyText(key) or nil, find = #all > 0 and E.FindLine(all, L.InMacro()) or nil,
        fight = InCombatLockdown() and true or false, platesOff = GetCVar ~= nil and A.Safe(GetCVar("nameplateShowEnemies")) == "0" })
end
-- b: its button (RT.MakeButton); room: nothing else stands there (a dungeon's own button). Lit: Auto is on. -> is it there?
function E.LayoutAll(b, room)
    local RT = ns.routeTracker
    if not (room and E.On()) then return RT.SetButton(b, nil) end
    RT.SetButton(b, { icon = L.EYE_OPEN, tip = tipNow,
        click = function(button, mb)
            if mb == "RightButton" then L.Menu() return end
            E.ToggleAuto()
            local enter = button:GetScript("OnEnter")
            if enter and button:IsVisible() and button:IsMouseOver() then enter(button) end
        end })
    b.lit = E.AutoOn()
    b.icon:SetDesaturated(not b.lit)
    b.icon:SetAlpha(b.lit and 1 or 0.4)
    return true
end

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
function E.AutoLines()
    local d, run = db() or {}, E.autoRun
    local off = {}
    for k, e in pairs(d.autoOff or {}) do off[#off + 1] = L.Few(e.names or {}, 4) .. " (" .. tostring(k) .. ")" end
    table.sort(off)
    return { string.format("  Auto: %s%s; its steps now: %d; %s", d.auto and "on" or "off", d.auto and run.did and (" (" .. run.did .. ")") or "", #E.Autos(d),
            run.first and "a change is settling" or "nothing waits"),
        "  turned off by hand, until the step is done: " .. (#off > 0 and table.concat(off, ", ") or "none") }
end

-- A test starts with Auto off and nothing of it under way, and never changes yours.
ns:Register("testAside", "flow look's auto", {
    take = function()
        local d = db() or {}
        local was = { d = d, auto = d.auto, off = d.autoOff, run = E.autoRun, gone = E.offGone }
        d.auto, d.autoOff, E.autoRun, E.offGone = nil, nil, {}, {}
        return was
    end,
    back = function(was) was.d.auto, was.d.autoOff, E.autoRun, E.offGone = was.auto, was.off, was.run, was.gone end,
})

ns:OnLoad(function()
    ns.perf.NewTicker(1, function()
        local d = db()
        if not d or not d.auto and not d.autoOff then return end
        local now = GetTime()
        if d.autoOff and next(d.autoOff) ~= nil and not InCombatLockdown() and L.Place() == "" then pcall(E.OffWeed, E.game, now, (E.LogReady(now))) end
        local ok, did = pcall(E.AutoTick, now)
        if not ok then ns.problems.Note("data", "Flow Look's Auto", ns.problems.Safe(tostring(did), ns.problems.Names())) end
        E.autoRun.did = ok and did or "failed"
    end)
end)
