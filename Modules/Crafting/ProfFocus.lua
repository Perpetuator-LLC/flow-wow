-- Professions mode: the whole route is your professions, until you stop it (26.52.3).
--
-- "The very impetus was to go get my fishing up right now, where is the closest to get my next level - this
-- mode is no quests. Focus stays on until the user wants to stop, take them to 300 if they leave it on,
-- unless there is a level cap, then tell them." And: "the profession options are part of flow route and
-- integrating professions into the route, vs this mode is let's just take over."
--
-- So two things, kept apart:
--   Profession steps on your usual route   the routeKind "professions" and its five ways (Nav.lua
--                                          N.PROF_WAYS): unchanged, for fitting them in beside quests.
--   Professions mode (here)                 the professions you tick are the route: their training, gathering,
--                                          making and buying, the errands and travel they need, nothing else.
--
-- It isn't a custom route: your custom route's lines (Focus.lua) and a dungeon run wait untouched and are
-- back when you stop. The route is violet, a bar under the Flow Tracker and a line under the arrow say it's on.
--
-- How it hooks in: SP:Targets (SkillPlan.lua) aims the ticked professions at 300, ns:ActiveProfessionPlan
-- lists them, N:Includes answers for the kinds (a routeKind's `profMode`: true always on, false off; the
-- quest kinds are off; the rest by your usual ticks), and N:Collect cuts the list with PF.Filter.
-- Where a profession is worked comes from the "profSpots" registry (FishSpots.lua registers Fishing).
--
-- Saved per character: ns.db.prof.focus = { on, all, picks = { [profession] = true }, buy, said }.

local _, ns = ...
local PF = {}
ns.profFocus = PF

PF.TARGET = 300
PF.HIGH = 3            -- a zone whose lowest level is more than this above yours is said to be high
PF.HIGH_TEXT = " (High Level Area)"
PF.SECONDARY = { Cooking = true, ["First Aid"] = true, Fishing = true }   -- (anyone can learn these)

local function state()
    local pr = ns.db and ns.db.prof
    if not pr then return {} end
    if type(pr.focus) ~= "table" then pr.focus = {} end
    pr.focus.picks = pr.focus.picks or {}
    return pr.focus
end
PF.State = state

-- Is it on? (Not while a self-test runs, unless the test is about it: the others are about the usual route.)
function PF.On()
    if ns.tests and ns.tests.running and not PF.testing then return false end
    if ns.onlyQuest and ns.onlyQuest.On() then return false end   -- (26.53.125: it waits behind a custom route that's only one thing)
    return state().on == true
end

-- Every profession the menu offers: the ones you have, then Cooking, First Aid and Fishing you don't.
--   have: ns.api.Professions(); names: every profession's name, in order
-- Pure. -> { { name, rank, max, unsure, have } }
function PF.KnownOf(have, names)
    local by, out = {}, {}
    for _, p in ipairs(have or {}) do if not p.other then by[p.name] = p end end
    for _, n in ipairs(names) do
        local p = by[n]
        if p then out[#out + 1] = { name = n, rank = p.rank, max = p.max, unsure = p.unsure, have = true } end
    end
    for _, n in ipairs(names) do
        if not by[n] and PF.SECONDARY[n] then out[#out + 1] = { name = n } end
    end
    return out
end
function PF.Known() return PF.KnownOf(ns.api.Professions(), ns.api.PROFESSION_NAMES) end

-- Pure: is this one of the known (PF.KnownOf) being levelled? All: the ones you have.
function PF.Wants(s, p) return (s.all and p.have or s.picks and s.picks[p.name]) and true or false end

-- Is this profession being levelled by the mode now?
function PF.Picked(prof)
    if not (prof and PF.On()) then return false end
    local s = state()
    local have = ns.api.Skill(prof) ~= nil
    if s.all then return have end
    return s.picks[prof] == true and (have or PF.SECONDARY[prof] == true)
end
-- The ones being levelled: PF.Known's rows.
function PF.List()
    local out = {}
    if not PF.On() then return out end
    local s = state()
    for _, p in ipairs(PF.Known()) do if PF.Wants(s, p) then out[#out + 1] = p end end
    return out
end
-- In place of your profession plan while it's on (Professions.lua, ns:ActiveProfessionPlan).
function PF.Plan()
    local out = {}
    for _, p in ipairs(PF.List()) do out[#out + 1] = { name = p.name } end
    return out
end

-- "Buy what it needs". Until you choose: on when one of the ticked professions is on "Level it fast" already; with nothing chosen for
-- any of them, as "Buy what my route needs" is (26.53.189). One you chose not to buy for keeps it off.
function PF.Buying()
    local s = state()
    if s.buy ~= nil then return s.buy end
    -- (Asked for every material in your bags: only your saved choices are looked through.)
    local PC, no = ns.profChoice, false
    for prof, m in pairs(ns.db and ns.db.prof and ns.db.prof.choice or {}) do
        if (s.all and ns.api.Skill(prof) ~= nil) or (s.picks and s.picks[prof]) then
            if m == PC.FAST then return true end
            no = no or m == PC.ASGO and not PC.GATHER[prof]
        end
    end
    return not no and ns.questBuy.On()
end
-- What ProfChoice.lua goes by for a profession being levelled now: buy, or gather; nil: not one of them.
function PF.Choice(prof)
    if not PF.Picked(prof) then return nil end
    local PC = ns.profChoice
    return (PF.Buying() and not PC.GATHER[prof]) and PC.FAST or PC.ASGO
end

-------------------------------------------------------------------------------
-- What it can do for each profession now
-------------------------------------------------------------------------------
-- Pure. prof: the name; p: PF.Known's row; tier: SP.Tier's next tier (nil: none); guide: Flow can plan it;
-- level: yours. -> { kind, short, text, stuck }
--   learn, unsure, done, capped, train, noplan, go. stuck: nothing it can do for this one now.
function PF.StatusOf(prof, p, tier, guide, level)
    if not p.rank then return { kind = "learn", short = "to learn", text = prof .. ": learn it at a trainer." } end
    if p.unsure then
        return { kind = "unsure", stuck = true, short = "skill not readable",
                 text = prof .. ": the game doesn't tell Flow your skill, so it can't be planned." }
    end
    local at = string.format("%d/%d", p.rank, p.max or 0)
    if p.rank >= PF.TARGET then
        return { kind = "done", stuck = true, short = at .. ", done", text = string.format("%s is at %d: as high as it goes.", prof, p.rank) }
    end
    if p.rank >= (p.max or 0) and tier and not tier.ready then
        local needs = (tier.level or 0) > (level or 0)
        return { kind = "capped", stuck = true,
                 short = at .. (needs and string.format(", capped until level %d", tier.level) or ", capped"),
                 text = needs and string.format("%s can't go any higher yet: it's capped at %d until you're level %d (then %s %s).", prof, p.max, tier.level, tostring(tier.name), prof)
                     or string.format("%s can't go any higher yet: it's capped at %d, and %s %s couldn't be learned%s.", prof, p.max, tostring(tier.name), prof,
                         tier.wait and (" (" .. tier.wait .. ")") or "") }
    end
    if tier and tier.ready and (p.rank >= (p.max or 0) or not guide) then
        return { kind = "train", short = at .. ", train " .. tostring(tier.name), text = string.format("%s: learn %s %s next.", prof, tostring(tier.name), prof) }
    end
    if not guide then
        return { kind = "noplan", stuck = true, short = at .. ", no plan yet",
                 text = string.format("%s: Flow can't plan where to raise it yet. It tells you when to train.", prof) }
    end
    return { kind = "go", short = at, text = string.format("%s %s", prof, at) }
end
-- -> { { name, status } } for what's being levelled
function PF.Statuses()
    local out, SP = {}, ns.skillPlan
    local level = UnitLevel("player")
    for _, p in ipairs(PF.List()) do
        local tier
        if p.rank and SP then
            local ok, t = pcall(function() return SP.Tier(p.name, p.rank, p.max, level, SP.TierSeen(p.name, p.max)) end)
            tier = ok and t or nil
        end
        out[#out + 1] = { name = p.name, status = PF.StatusOf(p.name, p, tier, ns:Get("profGuide", p.name) ~= nil, level) }
    end
    return out
end
-- Pure: nothing left it can do (or nothing ticked that you have)?
function PF.AllStuck(list)
    for _, e in ipairs(list) do if not e.status.stuck then return false end end
    return true
end

-- Pure: what to say in chat, once each. said: { [profession or "*"] = what was said }, brought up to date.
function PF.News(list, said)
    local out = {}
    for _, e in ipairs(list) do
        local st = e.status
        local key = st.stuck and (st.kind .. ":" .. st.short:gsub("^%d+/", "")) or nil
        if key and said[e.name] ~= key then out[#out + 1] = st.text end
        said[e.name] = key
    end
    local all = #list > 0 and PF.AllStuck(list)
    if all and not said["*"] then
        out[#out + 1] = "Professions mode has nothing more it can raise right now. It stays on until you stop it (x stop, under the Flow Tracker)."
    end
    said["*"] = all or nil
    return out
end

-- Pure: "Fishing 87/150, Cooking 40/75 + 2 more".
function PF.Words(list, max)
    if #list == 0 then return "nothing ticked that you have" end
    local bits = {}
    for i = 1, math.min(max or 2, #list) do bits[i] = list[i].name .. " " .. list[i].status.short end
    return table.concat(bits, ", ") .. (#list > #bits and string.format(" + %d more", #list - #bits) or "")
end
function PF.BarText(max) return "Professions mode: " .. PF.Words(PF.Statuses(), max) end
-- Its name with what it raises, where the order is named: "Professions mode: Cooking, Fishing + 1 more".
function PF.Title()
    local list, names = PF.List(), {}
    for i = 1, math.min(2, #list) do names[i] = list[i].name end
    if #names == 0 then return "Professions mode" end
    return "Professions mode: " .. table.concat(names, ", ") .. (#list > #names and string.format(" + %d more", #list - #names) or "")
end
-- For an empty route (Flow Tracker, Flow Router): why there's nothing. nil when the mode is off.
function PF.EmptyText()
    if not PF.On() then return nil end
    local list = PF.Statuses()
    for _, e in ipairs(list) do if e.status.stuck then return "Professions mode: " .. e.status.text end end
    return "Professions mode: no step Flow can place right now (the locked ones say why)."
end

-------------------------------------------------------------------------------
-- The route
-------------------------------------------------------------------------------
-- N:Includes while it's on: true / false, or nil for your usual tick. def: the routeKind.
function PF.Kind(def)
    if not PF.On() then return nil end
    return PF.KindOf(def)
end
-- Pure.
function PF.KindOf(def)
    if not def then return nil end
    if def.profMode ~= nil then return def.profMode end
    if def.custom == "lines" then return false end   -- (the quest kinds)
    return nil
end

-- Pure: which profession a step is for, or nil when it doesn't say.
function PF.ProfOf(g)
    local key = type(g.key) == "string" and g.key or ""
    return key:match("^train:(.+)$") or key:match("^learnheld:(.+)$") or key:match("^trainerlist:(.+)$")
        or key:match("^learn:([^:]+):") or g.prof
end
-- Pure: does this step belong on the professions route? picked(prof) -> bool
-- (goal.routeKind is set by then: N.FilterKinds.)
function PF.Keep(g, picked)
    local kind = g.routeKind
    if not kind then return false end        -- (a dungeon run, a party's steps)
    if kind ~= "professions" and kind ~= "training" then return true end   -- (travel, the bank, repairs: by their ticks)
    if g.key == "train:class" or g.provider == "weaponskill" or g.provider == "mount" then return false end
    if type(g.profs) == "table" then         -- (an auction buy: for any of them)
        for _, p in ipairs(g.profs) do if picked(p) then return true end end
        return false
    end
    -- (A gathering step for a craft's materials names the gathering skill: the plan made it for a ticked craft.)
    if g.provider == "skillplan" then return true end
    local prof = PF.ProfOf(g)
    return prof == nil or picked(prof)
end

-- Pure: is a zone from level `min` well above yours?
function PF.IsHigh(min, level) return type(min) == "number" and type(level) == "number" and min > level + PF.HIGH end
-- Says "(High Level Area)" on a step whose nearest spot is in one. Goals are kept between gatherings, so its
-- own words are kept beside it and it's never said twice.
local function markHigh(g, me, level)
    if g.anywhere or g.provider == "craftbuy" or type(g.text) ~= "string" then return end
    local N, ZL = ns.nav, ns.mapZoneLevels
    if g.markedText ~= g.text then g.plainText = g.text end
    local best, map
    for _, pt in ipairs(g.points or {}) do
        local cont, wx, wy = pt.cont, pt.wx, pt.wy
        if not wx then cont, wx, wy = N:ToWorld(pt.map, pt.x, pt.y) end
        if wx and cont == me.cont then
            local d = (wx - me.wx) ^ 2 + (wy - me.wy) ^ 2
            if not best or d < best then best, map = d, pt.map end
        end
    end
    local min = map and ZL.Levels(N.ZoneOf(map))
    g.highArea = PF.IsHigh(min, level) or nil
    g.text = g.plainText .. (g.highArea and PF.HIGH_TEXT or "")
    g.markedText = g.text
end

-- (26.53.191) The quests that teach a profession: the next rank (Clamlette Surprise, Triage, Nat Pagle) and recipes that are a
-- quest's reward. The step that takes one is a profession's; once it's in your log, its own steps (what it asks for, handing it
-- in) are quest steps, and the mode takes those off: you'd have taken it for nothing. So these stay, whatever zone they're in.
-- -> { [quest] = true }
function PF.QuestsOf(prof)
    local out, SP = {}, ns.skillPlan
    for cap = 75, 225, 75 do
        local ok, tier = pcall(SP.Tier, prof, cap, cap, 60)
        for _, id in ipairs(ok and tier and tier.quests or {}) do out[id] = true end
    end
    local guide = ns:Get("profGuide", prof)
    for _, s in ipairs(guide and guide.steps or {}) do
        if type(s) == "table" and type(s.quest) == "table" and s.quest.id then out[s.quest.id] = true end
    end
    return out
end
local teach = {}   -- (they never change: read once a profession)
-- Those of every profession the mode levels now -> { [quest] = true }
function PF.Taught()
    local out = {}
    for _, p in ipairs(PF.List()) do
        teach[p.name] = teach[p.name] or PF.QuestsOf(p.name)
        for id in pairs(teach[p.name]) do out[id] = true end
    end
    return out
end
function PF.Teaches(id) return PF.Taught()[id] == true end
-- The steps of those quests among these, with what they wait for: { [key] = any }, or nil. (N.PickedIn: no cut takes them.)
function PF.Asked(steps)
    if not PF.On() then return nil end
    local keys, taught = nil, PF.Taught()
    for _, g in ipairs(steps) do
        local id = ns.takeStep.About(g) or type(g.key) == "string" and tonumber(g.key:match("^qbuy:(%d+):")) or nil
        if id and taught[id] then keys = keys or {}; keys[g.key] = 1 end
    end
    return keys and ns.picks.WithDeps(keys, steps) or nil
end

-- N:Collect's cut while it's on.
function PF.Filter(list)
    local out = {}
    PF.all = list   -- (every step before the cut, for Flow Quest Log: Focus.lua F.SetAside)
    local asked = PF.Asked(list)
    for _, g in ipairs(list) do
        -- (Held only because it's hard for you: the mode says so of a place, and goes there. An elite still waits.)
        if asked and asked[g.key] then out[#out + 1] = g.heldWhy == "level" and ns.onlyQuest.Released(g) or g
        elseif PF.Keep(g, PF.Picked) then out[#out + 1] = g end
    end
    local me = ns.nav:PlayerPos()
    if me and me.wx and ns.mapZoneLevels then
        local level = UnitLevel("player")
        for _, g in ipairs(out) do
            if g.routeKind == "professions" or g.routeKind == "training" then pcall(markHigh, g, me, level) end
        end
    end
    PF.kept, PF.of = #out, #list
    return out
end

-- A step you pick while it's on (N:Select): first on this route, not a line of your custom route.
-- -> true when it was one of this route's steps, or clearing your pick: nothing more to do.
function PF.TakePick(nav, key)
    if not PF.On() then return false end
    if key == nil then
        ns.picks.Undo("a pick cleared")
        nav.planDirty = true
        return true
    end
    for _, g in ipairs(nav:Goals() or {}) do
        if g.key == key then ns.picks.Lead({ key = key }); return true end
    end
    return false
end

-------------------------------------------------------------------------------
-- On, off, and which ones
-------------------------------------------------------------------------------
local function changed(why)
    ns:Log("nav", "professions mode: " .. why)
    if ns.professions and ns.professions.Changed then ns.professions.Changed() end   -- (what's kept for them)
    if ns.profChoice and ns.profChoice.ForgetPlans then ns.profChoice.ForgetPlans() end
    if ns.fishSpots then ns.fishSpots.Forget() end
    ns.theme:UpdateRoute()
    if ns.nav then
        ns.nav.planDirty = true
        ns.nav.RequestCollect("professions mode: " .. why)
    end
    PF.UpdateBar()
    PF.UpdateArrowLine()
    ns.routeMode.Update()
end

function PF.Stop(quiet)   -- (quiet == true: you chose an order, which says it itself: RouteMode.lua RM.Choose)
    local s = state()
    if not s.on then return end
    s.on, s.said = false, nil
    ns.fishPlan.Stop()   -- (the water you picked was for this)
    local F = ns.focus
    if quiet ~= true then ns:Print("Professions mode is off. Back to " .. ((F and F.Active and F.Active()) and "your custom route." or "your usual route.")) end
    changed("stopped")
end

-- names: a list, or "all".
function PF.Start(names)
    local s = state()
    local all, picks = names == "all", {}
    if not all then for _, n in ipairs(names) do picks[n] = true end end
    local was = s.on
    -- (26.53.204) Asked for what it does already: said, and nothing begins anew. It was silent, which reads as "it was off".
    local same = was and PF.Same(s, all, picks)
    if not same then s.on, s.said, s.all, s.picks = true, {}, all, picks end
    ns:Print(PF.StartWords(was, same, PF.Words(PF.Statuses(), 4), PF.On()))
    if same then
        ns:Log("nav", "professions mode: chosen again, it was on already")
        PF.UpdateBar(); PF.UpdateArrowLine()
        return
    end
    changed(was and "changed" or "started")
end
-- Pure: does it raise these already?
function PF.Same(s, all, picks)
    if all or s.all then return all and s.all and true or false end
    for n in pairs(picks) do if not (s.picks and s.picks[n]) then return false end end
    for n in pairs(s.picks or {}) do if not picks[n] then return false end end
    return true
end
-- Pure: what you're told when you choose it. was: it was on; same: for just these; on: it leads (else your custom route does)
function PF.StartWords(was, same, words, on)
    if not on then return "Professions mode is on, and waits for your custom route." end
    return (same and "Professions mode is on already: " or was and "Professions mode now raises: " or "Professions mode is on: ") .. words
        .. ". Your route is only this, no quests, until you stop it (x stop, under the Flow Tracker)."
end

-- A profession's tick: off -> it alone is levelled; on -> added or taken out; the last one out stops it.
function PF.Toggle(prof)
    local s = state()
    if not s.on then return PF.Start({ prof }) end
    if s.all then
        s.all, s.picks = false, {}
        for _, p in ipairs(PF.Known()) do if p.have then s.picks[p.name] = true end end
        -- (One you don't have yet, ticked beside All: it joins them.)
    end
    s.picks[prof] = (not s.picks[prof]) or nil
    if not next(s.picks) then return PF.Stop() end
    changed((s.picks[prof] and "added " or "took out ") .. prof)
end
-- (26.53.42) "Another one should be like focus this item where you're just doing that": professions mode with this one
-- profession alone, from its step's right-click (Nav/StepMenu.lua); while it's that, the entry stops it.
function PF.Only(prof)
    if not PF.On() then return false end
    local s = state()
    if s.all or not s.picks[prof] then return false end
    for name in pairs(s.picks) do if name ~= prof then return false end end
    return true
end
-- (26.53.95) "When I go under other professions, I'd like to just be like, go focus on fishing": a tick by that name, on
-- every profession of yours, with a step or without (ProfChoice.lua, PC.MenuItems).
function PF.OnlyItem(prof)
    local can = ns.api.Skill(prof) ~= nil or PF.SECONDARY[prof] == true
    return { text = "Focus on " .. prof, stay = true, minor = true, checked = PF.Only(prof), disabled = not can,
        tip = PF.Only(prof) and "It's on already: your route is " .. prof .. " and nothing else. A click stops it."
            or can and "Your route becomes " .. prof .. " and nothing else, until you stop it."
            or "You haven't learned " .. prof .. " yet: a trainer teaches it first.",
        refresh = function(it) it.checked = PF.Only(prof) end,
        func = function() if PF.Only(prof) then PF.Stop() else PF.Start({ prof }) end end }
end
function PF.ToggleAll()
    local s = state()
    if s.on and s.all then return PF.Stop() end
    PF.Start("all")
end
function PF.SetBuy(on)
    state().buy = on and true or false
    changed("buy what it needs: " .. (on and "on" or "off"))
end

-------------------------------------------------------------------------------
-- The menu: Professions, right after Route (Menu.lua)
-------------------------------------------------------------------------------
-- Pure: a row's words beside the profession's name.
function PF.RowText(p)
    if not p.have then return p.name .. " (not learned yet)" end
    if p.unsure then return p.name .. " (skill not readable)" end
    return string.format("%s  %d of %d", p.name, p.rank or 0, p.max or 0)
end
function PF.MenuItems()
    local items = { { text = "Professions mode: only these, no quests", disabled = true, caption = true } }
    local function on() return PF.On() end
    items[#items + 1] = { text = "All my professions", stay = true, profFocus = "all",
        checked = on() and state().all == true,
        tip = "Your whole route becomes a plan to raise every profession you have: training, gathering, making. No quests until you stop it.",
        refresh = function(it) it.checked = on() and state().all == true end,
        func = PF.ToggleAll }
    for _, p in ipairs(PF.Known()) do
        items[#items + 1] = { text = PF.RowText(p), stay = true, minor = true, indent = true, profFocus = p.name,
            checked = PF.Picked(p.name),
            tip = "Tick it to raise " .. p.name .. " now: the nearest place for your next points, and its training, up to 300. Your whole route is this until you stop it. Tick more to raise them together.",
            refresh = function(it) it.checked = PF.Picked(p.name) end,
            func = function() PF.Toggle(p.name) end }
    end
    items[#items + 1] = { text = ns.profChoice.BUY, stay = true, profFocus = "buy", checked = PF.Buying(),
        tip = ns.profChoice.BUY_TIP .. " In professions mode only.",
        refresh = function(it) it.checked = PF.Buying() end,
        func = function() PF.SetBuy(not PF.Buying()) end }
    return items
end
-- The way out, on top of the menu while it's on (as a custom route has).
function PF.StopItems()
    if not PF.On() then return {} end
    return { { text = "|cffff8080Stop professions mode|r (back to your usual route)", profFocus = "stop", func = PF.Stop } }
end

-------------------------------------------------------------------------------
-- Saying it's on: a bar under the Flow Tracker, a line under the arrow
-------------------------------------------------------------------------------
PF.TIP = "Your route is only this, no quests but those that teach it, until you stop it. Your usual route and your custom route wait as they were."
-- The Flow Router's line: its tooltip.
function PF.Tip()
    local out = { PF.Title() }
    for _, e in ipairs(PF.Statuses()) do out[#out + 1] = e.status.text end
    out[#out + 1] = PF.TIP
    out[#out + 1] = "Click: which professions, or stop it."
    return out
end
local function tooltip(self)
    ns.Tip(self, "ANCHOR_BOTTOMLEFT")
    local c = ns.theme.profPointer
    GameTooltip:AddLine("Professions mode", c[1], c[2], c[3])
    for _, e in ipairs(PF.Statuses()) do GameTooltip:AddLine("- " .. e.status.text, 1, 1, 1, true) end
    GameTooltip:AddLine(PF.TIP, 0.8, 0.8, 0.8, true)
    GameTooltip:AddLine("Click: stop it. Right-click: which professions.", 1, 0.82, 0, true)
    GameTooltip:Show()
end
local function openMenu()
    local items = PF.MenuItems()
    table.insert(items, 1, { title = true, text = "Professions" })
    items[#items + 1] = { sep = true }
    for _, it in ipairs(PF.StopItems()) do items[#items + 1] = it end
    ns.menu:Open(items)
end
PF.OpenMenu = openMenu

function PF.UpdateBar()
    local tracker = _G.FlowTracker
    if not tracker then return end
    local bar = PF.bar
    local on = PF.On()
    if not bar then
        if not on then return end
        bar = CreateFrame("Button", "FlowProfessionsModeBar", tracker)
        bar:SetHeight(16)   -- (placed by ns.routeTracker.Hang, where the custom route's bar goes: only one of them shows)
        bar.bg = bar:CreateTexture(nil, "BACKGROUND")
        bar.bg:SetAllPoints()
        local c = ns.theme.BAR
        bar.bg:SetColorTexture(c[1], c[2], c[3], c[4])
        bar.hl = bar:CreateTexture(nil, "HIGHLIGHT")
        bar.hl:SetAllPoints(); bar.hl:SetColorTexture(1, 1, 1, 0.1)
        bar.x = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        bar.x:SetPoint("RIGHT", -5, 0)
        bar.x:SetText("|cffff8080x stop|r")
        bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        bar.text:SetPoint("LEFT", 6, 0); bar.text:SetPoint("RIGHT", bar.x, "LEFT", -6, 0)
        bar.text:SetJustifyH("LEFT"); bar.text:SetWordWrap(false)
        local v = ns.theme.profPointer
        bar.text:SetTextColor(v[1], v[2], v[3])
        bar:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        bar:SetScript("OnClick", function(_, button) if button == "RightButton" then openMenu() else PF.Stop() end end)
        bar:SetScript("OnEnter", tooltip)
        bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
        PF.bar = bar
        ns.routeTracker.Hang(bar, 9)
    end
    if on then bar.text:SetText(PF.BarText(2)) end
    bar:SetShown(on)
end

function PF.UpdateArrowLine()
    local arrow = _G.FlowNavArrow
    if not arrow then return end
    if not PF.On() then
        if PF.toggle then PF.toggle:Hide() end
        return
    end
    if not PF.toggle then
        local t = CreateFrame("Button", nil, arrow)
        t:SetSize(260, 16)
        t.text = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        t.text:SetAllPoints()
        local v = ns.theme.profPointer
        t.text:SetTextColor(v[1], v[2], v[3])
        t:SetScript("OnClick", openMenu)
        PF.toggle = t
    end
    -- (Where it sits: with the arrow's other lines, by length. Nav.lua N.LayoutLines.)
    if PF.toggle:GetNumPoints() == 0 then PF.toggle:SetPoint("TOP", arrow, "BOTTOM", 0, -66) end
    PF.toggle.text:SetText(PF.BarText(1) .. "  |cff888888(click: change)|r")
    PF.toggle:Show()
end

local function news()
    local s = state()
    s.said = s.said or {}
    for _, line in ipairs(PF.News(PF.Statuses(), s.said)) do ns:Print(line) end
end
-- The bar's numbers, the route's colour (a self-test may have set the usual one), and what can't go on.
-- (26.53.204) Each on its own: an error in one is on Flow's problems list and the others still say the mode is on. It was one
-- bare pcall round all of it: an error before the bar would have hidden the bar and the arrow's line, and nobody told.
PF.PARTS = {
    { "color", function() if PF.On() then ns.theme:UpdateRoute() end end },
    { "news", function() if PF.On() then news() end end },
    { "bar", function() PF.UpdateBar() end },
    { "arrow line", function() PF.UpdateArrowLine() end },
    { "seen", function() PF.NoteSeen() end },
}
function PF.Watch(parts)
    for _, p in ipairs(parts or PF.PARTS) do
        local ok, err = ns.perf.Guard(p[2])
        if not ok then ns.problems.Job("professions mode: " .. p[1], err) end
    end
end
ns:OnLoad(function()
    ns.perf.Every(2, "professions mode (every 2 s)", function() PF.Watch() end, { calm = true, outside = "last" })
end)
-- Straight after a login or a /reload, in a fight and a dungeon too: as soon as the tracker it hangs under is made.
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if not (isLogin or isReload) then return end
    PF.worldAt = GetTime()
    ns.startUp.Queue("professions mode said", "see", function() PF.Watch() end, 1, { after = "Flow Tracker" })
end)

-------------------------------------------------------------------------------
-- What of it is on your screen (26.53.204)
--
-- "I thought it was off": it was on, and nothing kept could say whether its bar and its line had been on the screen. So the
-- diagnostics say it of each, and the log once after a login, when the first of them shows.
-------------------------------------------------------------------------------
-- Pure. name; f: { made, shown, visible, alpha, x, y, w, h, cut }; sw, sh: the screen's size -> one line
function PF.ScreenLine(name, f, sw, sh)
    if not f.made then return name .. ": not made" end
    if not f.shown then return name .. ": hidden" end
    if not f.visible then return name .. ": shown, but what it's on is hidden" end
    if not (f.x and f.y) then return name .. ": shown, no place" end
    local off = f.x + f.w <= 0 or f.y + f.h <= 0 or f.x >= sw or f.y >= sh
    return string.format("%s: on screen at %d, %d, %d x %d%s%s%s%s", name, f.x, f.y, f.w, f.h, f.alpha < 0.99 and string.format(", alpha %.2f", f.alpha) or "",
        off and ", OFF THE SCREEN" or "", f.cut and ", cut short" or "", f.text and (": \"" .. f.text .. "\"") or "")
end
-- f: the frame it's on; text: its words
local function look(f, text)
    if not f then return {} end
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local x, y = f:GetLeft(), f:GetBottom()
    return { made = true, shown = f:IsShown(), visible = f:IsVisible(), alpha = f:GetEffectiveAlpha(), x = x and x * k, y = y and y * k,
        w = f:GetWidth() * k, h = f:GetHeight() * k, cut = text and text.IsTruncated and text:IsTruncated() or false,
        text = text and (text:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or nil }
end
function PF.OnScreen()
    local tracker = _G.FlowTracker
    local parts = {
        { "the Flow Tracker's title", look(tracker and tracker.header, tracker and tracker.header and tracker.header.text) },
        { "the bar under it", look(PF.bar, PF.bar and PF.bar.text) },
        { "the line under the arrow", look(PF.toggle, PF.toggle and PF.toggle.text) },
    }
    local out, any = {}, false
    for i, p in ipairs(parts) do
        out[i] = PF.ScreenLine(p[1], p[2], UIParent:GetWidth(), UIParent:GetHeight())
        any = any or i > 1 and p[2].visible or false
    end
    return out, any
end
PF.SEEN_WAIT = 60   -- seconds after a login: none of it on the screen by then is said too
function PF.NoteSeen()
    if PF.seen or not (PF.worldAt and PF.On()) then return end
    local lines, any = PF.OnScreen()
    local secs = GetTime() - PF.worldAt
    if not any and secs < PF.SEEN_WAIT then return end
    PF.seen = string.format("%s %d s after the login or /reload (%s)", any and "first on your screen" or "NOT on your screen", secs, table.concat(lines, "; "))
    ns:Log("nav", "professions mode: " .. PF.seen)
end

-------------------------------------------------------------------------------
-- /flow prof focus <profession>... | all | buy | off, and the diagnostics
-------------------------------------------------------------------------------
-- Pure: what a command asks for. -> "off", "all", "buy", { names }, or nil
function PF.Parse(arg, names)
    local a = (arg or ""):lower()
    if a:find("%f[%a]off%f[%A]") or a:find("%f[%a]stop%f[%A]") then return "off" end
    if a:find("%f[%a]buy%f[%A]") then return "buy" end
    if a:find("%f[%a]all%f[%A]") then return "all" end
    local out = {}
    for _, n in ipairs(names) do if a:find(n:lower(), 1, true) then out[#out + 1] = n end end
    return #out > 0 and out or nil
end
function PF.Command(arg)
    local what = PF.Parse(arg, ns.api.PROFESSION_NAMES)
    if what == "off" then
        if PF.On() then PF.Stop() else ns:Print("Professions mode is off already.") end
    elseif what == "buy" then
        PF.SetBuy(not PF.Buying())
        ns:Print("Professions mode: buy what it needs: " .. (PF.Buying() and "on" or "off"))
    elseif what then PF.Start(what)
    else
        for _, l in ipairs(PF.Lines()) do ns:Print(l) end
        ns:Print("/flow prof focus fishing (or any, several, or all) | buy | off")
    end
end
function PF.Lines()
    local s = state()
    if not PF.On() then return { "professions mode: off" } end
    local out = { string.format("professions mode: on (%s; buy what it needs: %s); the last gathering kept %d of %d step(s)",
        s.all and "all" or "picked", PF.Buying() and "on" or "off", PF.kept or 0, PF.of or 0) }
    for _, e in ipairs(PF.Statuses()) do out[#out + 1] = "  " .. e.status.kind .. ": " .. e.status.text end
    for _, l in ipairs((PF.OnScreen())) do out[#out + 1] = "  " .. l end
    out[#out + 1] = "  " .. (PF.seen or "nothing said yet of when it was first on your screen")
    return out
end
