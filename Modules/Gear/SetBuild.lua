-------------------------------------------------------------------------------
-- Flow - Gear/SetBuild.lua
-- Putting gear on to save a set of it, and your own back on after (26.53.1).
--
-- The game can only save a set from what you're wearing. "Build sets" took what you wore, put on what your bags had
-- better for the spec, and saved that: right for a spec without a set, but pressed in cat gear it wrote the cat gear
-- over the Bear set. And nothing looked whether the pieces had really gone on.
--
-- One way now, for whatever makes or changes a set by wearing it: the specs' sets (KeepSets.lua), a recipe's
-- (Fishing: SetRecipes.lua), a deleted set brought back and "Back to how it was before" (SetCopies.lua).
--   SB.Run(jobs, each, finished): your gear is noted, then for each set:
--     1. every piece it needs has to be with you;
--     2. the set itself goes on (a spec without one starts from your own gear);
--     3. then what's better for it (job.plan);
--     4. what's on you has to be exactly that, or nothing is saved;
--     5. it's saved, and the next one's turn comes.
--   At the end your own gear goes back on, piece by piece, with the slots that were empty empty again.
-- A fight, a click on a set's icon or a change of gear by you ends it all: nothing is saved from then on, each set
-- stays as it was, and your gear comes back (after the fight, or at the next login if the game was reloaded).
-- ns.db.gear.setBuilds has the last of them for the diagnostics; ns.db.gear.setBack your gear while it's off you.
-------------------------------------------------------------------------------

local _, ns = ...
local SB = {}
ns.setBuild = SB

SB.STEP, SB.SETTLE = 0.4, 1.2   -- seconds between two pieces, and for the last ones to land
SB.ASK = 20                     -- seconds you have to answer the game's "will bind to you"
SB.CALM = 1.7                   -- after the last change (past the look KeepSets.lua takes 1.5 s after one)
SB.KEEP = 10                    -- builds kept for the diagnostics

ns:PerCharacter("gear.setBuilds")
ns:PerCharacter("gear.setBack")

-------------------------------------------------------------------------------
-- The game, in one place (the tests stand in for these)
-------------------------------------------------------------------------------
function SB.After(secs, fn) ns.keepSets.After(secs, fn) end
function SB.Worn() return ns.setChange.Worn() end
function SB.Count(id) return ns.api.Count(id) or 0 end
function SB.Banked(id) return ns.skillPlan and ns.skillPlan.BankCount and ns.skillPlan.BankCount(id) > 0 or false end
function SB.Two(p) return ns.setChange.Two(p) end
-- The game is asking whether a piece may bind to you: the next one waits for your answer.
SB.ASKS = { "EQUIP_BIND", "EQUIP_BIND_TRADEABLE", "EQUIP_BIND_REFUNDABLE" }
function SB.Asking()
    for _, which in ipairs(type(_G.StaticPopup_Visible) == "function" and SB.ASKS or {}) do
        local ok, up = pcall(_G.StaticPopup_Visible, which)
        if ok and up then return true end
    end
    return false
end
local function pick(slot)
    local f = _G.PickupInventoryItem
    return type(f) == "function" and pcall(f, slot) and true or false
end
-- What's in a slot into your bags. -> asked
function SB.Empty(slot)
    local S = ns.bagSlots
    local bag, at = S.EmptySlot()
    if not bag or S.CursorFull() then return false end
    pick(slot)
    if S.CursorFull() then S.Pick(bag, at) end
    if S.CursorFull() then S.Drop() end
    return true
end
-- A ring from one finger to the other, a weapon from one hand to the other. -> asked
function SB.Move(from, to)
    local S = ns.bagSlots
    if S.CursorFull() then return false end
    pick(from)
    if S.CursorFull() then pick(to) end
    if S.CursorFull() then S.Drop() end
    return true
end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- What you'd wear with these pieces on over `now` ({ [slot] = id }). two(piece): it takes both hands.
--   -> { [slot] = id }, and the slots that change by it
function SB.With(now, wants, two)
    local out, changed, twoOn = {}, {}, now[16] and two({ id = now[16], link = "item:" .. now[16] }) or false
    for s, id in pairs(now) do out[s] = id end
    for _, w in ipairs(wants or {}) do
        out[w.slot], changed[w.slot] = w.id, true
        if w.slot == 16 then
            twoOn = two(w)
            if twoOn then out[17], changed[17] = nil, true end
        elseif w.slot == 17 and twoOn then
            out[16], changed[16], twoOn = nil, true, false
        end
    end
    return out, changed
end
-- Is what you wear what was planned? -> nil, or "piece", id (a wanted one isn't on) or "yours", slot (something else changed)
--   may: { [slot] = true } slots a set empties by itself, whenever the game gets to it
function SB.Wrong(plan, worn, wants, ignored, may)
    for _, w in ipairs(wants or {}) do
        if plan[w.slot] == w.id and (worn[w.slot] and worn[w.slot].id) ~= w.id then return "piece", w.id end
    end
    for s = 1, 19 do
        local id = worn[s] and worn[s].id
        if id ~= plan[s] and not (ignored and ignored[s]) and not (id == nil and may and may[s]) then return "yours", s end
    end
    return nil
end
-- The pieces of a set that aren't with you, on you or in your bags: { { slot, id } }. count(id) -> how many are.
function SB.Missing(pieces, count)
    local out, left = {}, {}
    for s = 1, 19 do
        local id = pieces[s]
        if id then
            left[id] = left[id] or count(id)
            if left[id] < 1 then out[#out + 1] = { slot = s, id = id } end
            left[id] = left[id] - 1
        end
    end
    return out
end
-- The slots where what you wear isn't what you wore. before: { [slot] = link }; now: SX.Worn's
function SB.NotBack(before, now)
    local out = {}
    for s = 1, 19 do if before[s] and before[s] ~= (now[s] and now[s].link) then out[#out + 1] = { slot = s, link = before[s] } end end
    for s = 1, 19 do if not before[s] and now[s] then out[#out + 1] = { slot = s } end end   -- (emptied last)
    return out
end

-------------------------------------------------------------------------------
-- Piece by piece
-------------------------------------------------------------------------------
-- Works off a list until it's empty, one piece a step, and tries what didn't take again.
--   left() -> { { slot, ... } } what's still to do; act(piece); stop() -> true ends it; done(what's left)
local function drive(left, act, stop, tries, done)
    local tried, round, asked = {}, 1, 0
    local function step()
        if stop() then return done(left()) end
        if SB.Asking() and asked < SB.ASK then
            asked = asked + SB.STEP
            return SB.After(SB.STEP, step)
        end
        local list = left()
        if #list == 0 then return done(list) end
        for _, p in ipairs(list) do
            if (tried[p.slot] or 0) < round then
                tried[p.slot] = round
                act(p)
                return SB.After(SB.STEP, step)
            end
        end
        SB.After(SB.SETTLE, function()
            local rest = left()
            if #rest == 0 or stop() then return done(rest) end
            if SB.Asking() and asked < SB.ASK then return step() end
            if round >= tries then return done(rest) end
            round = round + 1
            step()
        end)
    end
    step()
end

-- Your own gear back on, exactly as it was: { [slot] = link }. In a fight it waits for its end. done(what couldn't be)
function SB.PutBack(before, done)
    local function left() return SB.NotBack(before, SB.Worn()) end
    local function act(p)
        local twin = ns.setChange.TWIN[p.slot]
        local there = twin and SB.Worn()[twin]
        if not p.link then SB.Empty(p.slot)
        elseif there and there.link == p.link and before[twin] ~= p.link then SB.Move(twin, p.slot)
        else ns.setEdit.Equip(p.link, p.slot) end
    end
    local function go()
        drive(left, act, ns.setEdit.InFight, 3, function(rest)
            if #rest > 0 and ns.setEdit.InFight() then return ns.AfterCombat("setBack", go, true) end
            done(rest)
        end)
    end
    go()
end

-------------------------------------------------------------------------------
-- A run
-------------------------------------------------------------------------------
local function linksOf(worn)
    local out = {}
    for s, w in pairs(worn) do out[s] = w.link end
    return out
end
local function idsOf(worn)
    local out = {}
    for s, w in pairs(worn) do out[s] = w.id end
    return out
end
local function nameOf(id) return ns.setChange.Name({ id = id }) end

function SB.Note(rec)
    local g = ns.db.gear
    g.setBuilds = g.setBuilds or {}
    table.insert(g.setBuilds, rec)
    while #g.setBuilds > SB.KEEP do table.remove(g.setBuilds, 1) end
    return rec
end
local function refresh()
    pcall(ns.gear.sets.Refresh, ns.gear.sets)
    if ns.disposition then ns.disposition:Invalidate() end
    if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
    pcall(ns.keepSets.Refresh, ns.keepSets)
    if ns.setIcons then ns.setIcons.Refresh() end
end

-- What ends the whole run: a fight, or you clicked a set. -> the words, or nil
local function stopped(run)
    if ns.setEdit.InFight() then run.stop = run.stop or "a fight started" end
    return run.stop
end

-- One set. done(result): { ok, why, on = { pieces beside its own }, stay }
local function doJob(run, job, done)
    local res = { on = {} }
    local pieces, ignored = job.pieces or {}, job.ignored or {}
    local function fail(why) res.ok, res.why = false, why; done(res) end
    local function stop() return stopped(run) ~= nil end

    local gone = SB.Missing(pieces, SB.Count)
    if gone[1] then
        return fail(string.format(SB.Banked(gone[1].id) and "%s is in your bank" or "%s isn't with you any more (right-click its icon, Pieces, to change that slot)", nameOf(gone[1].id)))
    end

    local function save(changed)
        local name, why = job.save(changed)
        if not name then return fail(tostring(why)) end
        res.ok, res.name = true, name
        SB.After(SB.STEP, function() done(res) end)
    end
    local function plan()
        if stop() then return fail(run.stop) end
        local wants, stay = {}, nil
        if job.plan then wants, stay = job.plan() end
        local now = idsOf(SB.Worn())
        local after, changed = SB.With(now, wants, SB.Two)
        res.stay = stay
        -- (A slot the set has nothing for: the game empties it when it gets to it.)
        local may = {}
        for s = 1, 19 do if job.use and not pieces[s] and not ignored[s] and not changed[s] then may[s] = true end end
        local function left()
            local worn, out = SB.Worn(), {}
            for _, w in ipairs(wants) do if after[w.slot] == w.id and (worn[w.slot] and worn[w.slot].id) ~= w.id then out[#out + 1] = w end end
            return out
        end
        drive(left, function(w) run.swapped = true; ns.setEdit.Equip(w.link, w.slot) end, stop, 2, function()
            if stop() then return fail(run.stop) end
            local wrong, what = SB.Wrong(after, SB.Worn(), wants, ignored, may)
            if wrong == "piece" then
                return fail(nameOf(what) .. (SB.Asking() and " is waiting for your answer: it binds when worn. Wear it yourself first" or " didn't go on (are your bags full, or is it locked?)"))
            elseif wrong then
                run.stop = "your gear changed meanwhile"
                return fail(run.stop)
            end
            for _, w in ipairs(wants) do res.on[#res.on + 1] = w end
            save(changed)
        end)
    end

    if not next(pieces) then
        -- (No set yet: from your own gear, not from what the last spec left on you.)
        if #SB.NotBack(run.before, SB.Worn()) == 0 then return plan() end
        return SB.PutBack(run.before, function(rest)
            if #rest > 0 then return fail("your own gear didn't all go back on first") end
            plan()
        end)
    end
    local function left() return ns.setEdit.NotOn(pieces, nil, SB.Worn()) end
    local function on()
        drive(left, function(p) run.swapped = true; ns.setEdit.Equip("item:" .. p.id, p.slot) end, stop, 2, function(rest)
            if stop() then return fail(run.stop) end
            if #rest > 0 then return fail(nameOf(rest[1].id) .. " didn't go on (are your bags full, or is it locked?)") end
            SB.After(SB.STEP, plan)
        end)
    end
    if job.use and #left() > 0 then
        run.swapped = true
        ns.setEdit.Call("UseEquipmentSet", job.use)
        return SB.After(SB.SETTLE, on)
    end
    on()
end

-- jobs: { { label = "Feral (Bear)", pieces = { [slot] = id } (nil: from your own gear), use = the game's set that has them,
--   ignored = { [slot] = true } slots that don't matter, plan() -> pieces to add, what stays (K.Plan's),
--   save(changed slots) -> the set's name, or nil and why, text(result) -> what's said } }
-- each(ok, text, job): as each is done; finished(results): your own gear is back on. -> true, or false and why not
function SB.Run(jobs, each, finished)
    local SE = ns.setEdit
    if SE.InFight() then return false, "Flow builds gear sets out of a fight." end
    if SE.Busy() then return false, "Flow is still swapping your gear: try again in a moment." end
    if not ns.keepSets.CanEquip() then return false, "This game doesn't let Flow put gear on." end
    local run = { before = linksOf(SB.Worn()), results = {} }
    SB.busy = run
    ns.db.gear.setBack = run.before
    local function finish()
        if run.swapped and SE.InFight() then ns:Print("Your own gear goes back on after this fight.") end
        SB.PutBack(run.before, function(rest)
            ns.db.gear.setBack = nil
            local names = {}
            for _, p in ipairs(rest) do names[#names + 1] = p.link or "an empty slot" end
            if #names > 0 then ns:Print("Flow couldn't put this back as it was: " .. table.concat(names, ", ") .. ".")
            elseif run.swapped then ns:Print("Your own gear is back on.") end
            if #names > 0 and run.rec then run.rec.back = "not back on: " .. table.concat(names, ", ") end
            local function free()
                if SB.busy ~= run then return end
                SB.busy = nil
                refresh()
                if finished then finished(run.results) end
                if run.after then ns.setIcons.PutOn(run.after) end   -- (the icon you clicked meanwhile)
            end
            if run.after or run.soon or not run.swapped then free() else SB.After(SB.CALM, free) end
        end)
    end
    local function nextOne(i)
        local job = jobs[i]
        if not job then return finish() end
        doJob(run, job, function(res)
            res.job = job
            run.results[i] = res
            local on = {}
            for n, w in ipairs(res.on) do on[n] = tostring(w.link):match("%[(.-)%]") or ns.itemName.Diag(w.id) end
            run.rec = SB.Note({ at = time(), what = job.label, on = on, saved = res.ok and "saved" or ("not saved: " .. tostring(res.why)) })
            ns:Log("gear", SB.Text(run.rec, "build"))
            if each then each(res.ok, res.ok and job.text(res) or string.format("%s: %s.", job.keep or ("Your " .. job.label .. " set is as it was"), tostring(res.why)), job) end
            if run.stop then return finish() end
            nextOne(i + 1)
        end)
    end
    nextOne(1)
    return true
end

-- You clicked a set's icon while Flow is at it: nothing more is saved, your gear comes back, then that set goes on. -> true when it waits
function SB.Clicked(set)
    local run = SB.busy
    if not run then return false end
    run.stop = run.stop or ("you clicked " .. tostring(set and set.name))
    run.after = set
    return true
end

-- Something else of yours waits for the gear (Gear/AfterFight.lua): the build stops and your gear comes back, no more.
-- calm: nothing waits for it (you took a tick off, TickSets.lua): it ends as any build does.
function SB.Stop(why, calm)
    local run = SB.busy
    if not run then return false end
    run.stop, run.soon = run.stop or why, run.soon or not calm
    return true
end

-- The game was reloaded, or you logged out, with other gear on: yours goes back on.
function SB.Resume()
    local before = ns.db.gear and ns.db.gear.setBack
    if not before or ns.setEdit.Busy() then return false end
    if #SB.NotBack(before, SB.Worn()) == 0 then ns.db.gear.setBack = nil return false end
    ns:Print("Flow was building a gear set when the game stopped it: your own gear goes back on.")
    local run = { before = before }
    SB.busy = run
    SB.PutBack(before, function()
        ns.db.gear.setBack = nil
        SB.After(SB.CALM, function() if SB.busy == run then SB.busy = nil; refresh() end end)
    end)
    return true
end
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if isLogin or isReload then ns.startUp.Queue("your gear back on", "see", function() SB.Resume() end, 3, { calm = true }) end
end)

-- Pure: a build in one line, for the diagnostics.
function SB.Text(r, when)
    return string.format("%s %s: better ones put in: %s; %s%s", tostring(when), tostring(r.what), r.on and #r.on > 0 and table.concat(r.on, ", ") or "none",
        tostring(r.saved), r.back and "; " .. r.back or "")
end
function SB.Lines()
    local out = {}
    for _, r in ipairs(ns.db.gear.setBuilds or {}) do out[#out + 1] = "  built " .. SB.Text(r, date("%d %b %H:%M", r.at or 0)) end
    if ns.db.gear.setBack then out[#out + 1] = "  your own gear is still to go back on" end
    return out
end
