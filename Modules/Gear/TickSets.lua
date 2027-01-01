-------------------------------------------------------------------------------
-- Flow - Gear/TickSets.lua
-- The game's set of a spec, after you click its tick under "Keep set for" (26.53.229).
--
-- "I got Balance ... I checked the box once just to see what it would do, and now I unchecked it. Now there's a bunch of
-- gear in my inventory that shows with the balance spec, and I have unchecked it." Ticking a spec without a set builds one;
-- taking the tick off left that set in the game for good, and the game's own tooltip went on naming it.
--
-- Now a tick is undone by taking it off:
--   * a set Flow built for your tick, and that is still just what Flow built, leaves the game again. Flow keeps a copy
--     (/flow sets restore <name>); ticking the spec again builds it anew;
--   * any other set stays: one you made, renamed, gave another picture, or that was saved over since, by you or by Flow with
--     what you put on. It's only left out of Flow's marks and icons while its spec is unticked (K.SetKept), and a
--     right-click on the tick offers to delete it, asking first.
-- What Flow built is on record for each character (ns.db.gear.setMade: its number in the game, its name, its pieces). A set
-- that isn't on it, or differs from it in anything, is yours: Flow never guesses.
--
-- Nothing happens in a fight, while Flow swaps your gear, nor to a set you're wearing: it waits until that's over. Each
-- click only says what you want; what's done goes by the last one (TS.Settle), TS.CALM seconds after it.
-------------------------------------------------------------------------------

local _, ns = ...
local TS = { wants = {}, worn = {}, clicks = {} }
ns.tickSets = TS
local G, K = ns.gear, ns.keepSets

TS.CALM = 1       -- seconds after your last click on a tick before its set is built or taken out
TS.FRESH = 30     -- seconds the game has to list a set Flow just built
TS.OFF = 2        -- after a change of gear: is a set you were wearing off you now?
TS.STOP = "you took its tick off"

ns:PerCharacter("gear.setMade")
local function made()
    ns.db.gear.setMade = ns.db.gear.setMade or {}
    return ns.db.gear.setMade
end

-------------------------------------------------------------------------------
-- What Flow built
-------------------------------------------------------------------------------
-- Pure: is the set still what Flow built? rec: the record; now: the set as the game has it
--   both: { id, name, pic (the picture you gave it), items = { [slot] = id }, ignored = { [slot] = true } }
function TS.Same(rec, now)
    return type(rec) == "table" and type(rec.items) == "table" and type(now) == "table"
        and rec.id == now.id and rec.name == now.name and rec.pic == now.pic and ns.setCopies.Same(rec, now)
end
-- A set as the game has it now.
local function asNow(set)
    return { id = set.id, name = set.name, pic = ns.db.gear.setIcon and ns.db.gear.setIcon[set.name],
        items = ns.setChange.Items(set.id), ignored = (ns.setChange.Ignored(set.id)) }
end
-- The game's set for a spec ({ id, name }), or nil. (For a fourth spec you've unticked too: by the name Flow gives it.)
function TS.SetOf(role)
    local gs = G.sets:GameSet(role)
    if gs then return { id = gs.id, name = gs.name } end
    local name = K.SetName(ns:RoleName(role))
    for _, s in ipairs(ns.setCopies.GameSets() or {}) do if s.name == name then return { id = s.id, name = s.name } end end
    return nil
end
-- Flow just built a spec's set for its tick. Its pieces are read once the game lists it.
function TS.Made(role, name) made()[role] = { name = name, at = time() } end
-- The records gone over: a new one gets its pieces; one whose set you changed, renamed or deleted is dropped: yours now.
function TS.Look()
    for role, rec in pairs(made()) do
        local set = TS.SetOf(role)
        local now = set and asNow(set)
        if not rec.items then
            if now and now.name == rec.name and next(now.items) then
                now.at = rec.at
                made()[role] = now
            elseif time() - (rec.at or 0) > TS.FRESH then made()[role] = nil end
        elseif now and next(now.items) and not TS.Same(rec, now) then
            ns:Log("gear", string.format("the %s set isn't what Flow built for the tick any more: it's yours", tostring(rec.name)))
            made()[role] = nil
        end
    end
end
function TS.Ours(role, set) return set ~= nil and TS.Same(made()[role], asNow(set)) end

-------------------------------------------------------------------------------
-- After a click
-------------------------------------------------------------------------------
-- Pure: what's to do for a spec. s: { kept, off (you took its tick off yourself), wants (a tick asked for its set), has, ours,
--   worn, hold (a fight, or Flow swapping gear) } -> "build", "take", "hold" (soon), "worn" (once you wear other gear), or nil
function TS.Next(s)
    if s.kept then return s.wants and not s.has and (s.hold and "hold" or "build") or nil end
    if not (s.off and s.has and s.ours) then return nil end
    return s.hold and "hold" or s.worn and "worn" or "take"
end
local function off(role)
    local saved = ns.db.gear.keepSet
    return saved ~= nil and saved[role] == false and not K.Keeps(role)
end
-- Why a set can't be touched now, or nil.
function TS.Hold(set)
    if ns.setEdit.InFight() then return "fight" end
    if ns.setEdit.Busy() then return "swap" end
    local j = set and ns.setIcons.Job()   -- (clicked in a fight: it's still to go on)
    return j and j.set.id == set.id and "swap" or nil
end
local function waitKey(role) return "tick set " .. role end

local function build(role)
    local label = ns:RoleName(role)
    TS.wants[role] = nil
    -- (0.35.573: said, so a tick that makes a set isn't a surprise: "if you click keep set
    -- for, then it will build the set. So that's not intuitive.")
    ns:Print(K.DeletedCopy(role) and string.format("Keeping %s: its set was deleted, so Flow brings it back from its copy.", label)
        or string.format("Keeping %s: it has no gear set yet, so Flow builds one from your bags.", label))
    local run = { role = role }
    TS.building = run
    K:MakeSet(role, function(_, text)
        if text and not run.stopped and K.Keeps(role) then ns:Print(text) end
    end, {
        made = function(name) TS.Made(role, name) end,
        finished = function()
            if TS.building == run then TS.building = nil end
            TS.Settle(role)   -- (unticked meanwhile)
        end })
    if TS.building == run and not ns.setBuild.busy then TS.building = nil end   -- (it never began)
end
-- Takes a spec's set out of the game, keeping its copy. own: a set of yours, which you asked to have deleted. -> true when done
function TS.Take(role, set, own)
    if not ns.setEdit.Delete(set) then return false end
    ns.setCopies.LeftOut(set, role, own)
    made()[role] = nil
    if ns.db.gear.setRoles and ns.db.gear.setRoles[role] == set.name then ns.db.gear.setRoles[role] = nil end
    local label = ns:RoleName(role)
    ns:Print(own and string.format("Your %s set is out of the game. Flow keeps a copy: tick %s again and it comes back.", set.name, label)
        or string.format("%s is unticked, so Flow took the set it had built for it out of the game. Tick it again and Flow builds it anew.", label))
    return true
end
-- Does what's to do for a spec, or waits for when it can. -> what it came to (TS.Next's)
function TS.Settle(role)
    ns.afterCombat.Drop(waitKey(role))
    TS.worn[role] = nil
    TS.Look()
    local set = TS.SetOf(role)
    local hold = TS.Hold(set)
    local todo = TS.Next({ kept = K.Keeps(role), off = off(role), wants = TS.wants[role], has = set ~= nil,
        ours = set ~= nil and not K.SetKept(set.name) and TS.Ours(role, set), worn = set ~= nil and K.IsOn(set.id), hold = hold ~= nil })
    if todo == "hold" then
        if hold == "fight" and TS.wants[role] then ns:Print(string.format("Keeping %s: Flow builds its set after this fight.", ns:RoleName(role))) end
        ns.afterCombat.Put(waitKey(role), function() TS.Settle(role) end, function() return TS.Hold(set) end)
    elseif todo == "worn" then TS.worn[role] = true
    elseif todo == "build" then build(role)
    elseif todo == "take" then TS.Take(role, set) end
    return todo
end
-- You clicked a tick (KeepSets.lua).
function TS.Ticked(role, on)
    TS.wants[role] = on or nil
    local run = TS.building
    if not on and run and run.role == role and ns.setBuild.busy then
        run.stopped = true
        ns.setBuild.Stop(TS.STOP, true)
    end
    TS.clicks[role] = (TS.clicks[role] or 0) + 1
    local mine = TS.clicks[role]
    ns.afterCombat.Drop(waitKey(role))
    K.After(TS.CALM, function() if TS.clicks[role] == mine then TS.Settle(role) end end)
end

ns:On("EQUIPMENT_SETS_CHANGED", function() ns.perf.Later(0.3, function() TS.Look() end) end)
-- The set of a spec you unticked was on you: gone once you wear something else.
ns:On("PLAYER_EQUIPMENT_CHANGED", function()
    if TS.soon or not next(TS.worn) then return end
    TS.soon = true
    ns.perf.Later(TS.OFF, function()
        TS.soon = nil
        local roles = {}
        for role in pairs(TS.worn) do roles[#roles + 1] = role end
        for _, role in ipairs(roles) do TS.Settle(role) end
    end)
end)
-- (A reload came first.)
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if not (isLogin or isReload) then return end
    ns.startUp.Queue("gear sets: of specs you unticked", "rest", function()
        for _, role in ipairs(ns.roles.Mine()) do if made()[role] and off(role) then TS.Settle(role) end end
    end, 15, { calm = true })
end)
ns:Register("testAside", "sets of your ticks", { of = function() return TS end, none = { "building", "soon" }, empty = { "wants", "worn", "clicks" } })

-------------------------------------------------------------------------------
-- The tick's menu and tooltip
-------------------------------------------------------------------------------
-- The set an unticked spec still has in the game and that stays there, or nil.
local function left(role)
    if K.Keeps(role) then return nil end
    local set = TS.SetOf(role)
    if not set or K.SetKept(set.name) then return nil end
    return set
end
function TS.Ask(role, set)
    ns.setEdit.Ask("Delete " .. set.name .. " from the game", { "Its gear stays where it is.", "Flow keeps a copy: tick " .. K.Short(role) .. " again and it comes back." },
        "Yes, delete it", function()
            if TS.Hold(set) then ns.setEdit.Can() return end
            TS.Take(role, set, true)
        end)
end
-- A right-click on the tick of a spec you don't keep: its set, when it's still there.
function TS.MenuItems(role)
    local set = left(role)
    if not set or TS.Ours(role, set) then return {} end   -- (Flow's own goes by itself)
    local hold, on = TS.Hold(set), K.IsOn(set.id)
    return { { sep = true }, { text = "Delete its set from the game", opens = true, disabled = hold ~= nil or on, deletes = set.name,
        tip = hold == "fight" and ns.setEdit.FIGHT or hold and "Flow is swapping your gear: try again in a moment." or on and "You're wearing it: put something else on first."
            or string.format("The set %s is still in the game's Equipment Manager, and the game's own tooltips name it. Flow didn't build it for the tick, or it was changed since, so it stays until you say so.", set.name),
        func = function() TS.Ask(role, set) end } }
end
-- What the tooltip of an unticked spec says of its set (nil: it has none).
function TS.TipText(role)
    local set = left(role)
    if not set then return nil end
    return TS.Ours(role, set) and string.format("Flow built its set %s for the tick: it leaves the game once you wear something else.", set.name)
        or string.format("Its set %s stays in the game, without an icon on your bags. Right-click: delete it.", set.name)
end
-- For the diagnostics.
function TS.Lines()
    local out = {}
    for role, rec in pairs(made()) do
        out[#out + 1] = string.format("  built by a tick: %s (%s), %s%s", tostring(rec.name), role, rec.items and "as Flow built it" or "not listed by the game yet",
            TS.worn[role] and "; unticked, and you're wearing it" or "")
    end
    table.sort(out)
    return out
end
