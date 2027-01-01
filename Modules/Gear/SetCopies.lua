-------------------------------------------------------------------------------
-- Flow - Gear/SetCopies.lua
-- A copy of every gear set, so a deleted one can come back (0.35.528).
--
-- "I was messing around in the gear set area and I deleted the resto set ...
-- it also seems to have removed the restoration set from ... the tooltip ...
-- I don't have a great way to restore that ... if the user error goes in
-- and accidentally delete them, we need a way for them to be able to restore
-- them and make sure that we're not blowing away their gear if they deleted
-- a set and then went and talked to a vendor."
--
-- The game keeps your sets and says nothing of one once it's deleted, so
-- Flow keeps its own copy of each (per character): the set's name, picture
-- and the item in each slot, brought up to date whenever the game says the
-- sets changed. When a set goes away:
--   * its copy is kept as "deleted", and its pieces stay in your bags: none
--     of them is sold, auctioned or banked away by Flow ("in your
--     Restoration set, which was deleted"), whatever "Keep set for" says;
--   * one line in chat says so, once;
--   * right-click any gear set icon on your bags: Deleted sets, Restore (Flow
--     puts its pieces on, saves the set in the game under its old name and
--     picture, and puts your own gear back on) or Let it go (the copy is
--     forgotten; its pieces go by the usual rules again).
-- (26.53.1) And what a set was before something was saved over it, the last few times: "Back to how it was before ..."
-- in its icon's menu.
-- (26.53.229) A set that left the game with its spec's tick (TickSets.lua) has its copy too, but that's no reason to keep its
-- gear: "off" says which spec's it was, "own" that it was one of yours (ticked again, it comes back from the copy; one Flow
-- had built is built anew).
-- /flow sets lists the copies; /flow sets restore <name>; /flow sets letgo <name>.
-------------------------------------------------------------------------------

local _, ns = ...
local SC = {}
ns.setCopies = SC

local CE = C_EquipmentSet
SC.SETTLE = 1.2   -- seconds after a set was made again, before the copies are looked at

ns:OnLoad(function(saved)
    saved.gear = saved.gear or {}
    saved.gear.setCopies = saved.gear.setCopies or {}
end)
ns:PerCharacter("gear.setCopies")
local function copies()
    ns.db.gear = ns.db.gear or {}
    ns.db.gear.setCopies = ns.db.gear.setCopies or {}
    return ns.db.gear.setCopies
end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- The copies brought up to date with the sets the game has now.
--   old: { [name] = { id, icon, items = { [slot] = itemID }, at, gone } }
--   now: { { id, name, icon, items } } (the game's sets)
--   watching: the game said the sets changed (only then is a missing set
--     deleted: at login the game may not have them yet)
--   -> the copies, and the names deleted just now
function SC.Update(old, now, watching, at)
    local out, byId, deleted = {}, {}, {}
    for name, c in pairs(old or {}) do out[name] = c end
    for _, s in ipairs(now or {}) do
        if s.name then
            byId[s.id or -1] = true
            -- (Renamed: the copy under the old name goes with it.)
            for name, c in pairs(out) do
                if name ~= s.name and c.id ~= nil and c.id == s.id and not c.gone then out[name] = nil end
            end
            out[s.name] = { id = s.id, icon = s.icon, items = s.items or {}, at = at }
        end
    end
    if watching then
        for name, c in pairs(out) do
            if not c.gone and c.id ~= nil and not byId[c.id] then
                c.gone = at or 0
                deleted[#deleted + 1] = name
            end
        end
    end
    table.sort(deleted)
    return out, deleted
end

-- Pure: the sets an item belongs to (names), by item number. gone: the deleted ones, else the ones you have. (Not one that
-- went with its spec's tick.)
function SC.SetsOf(list, itemId, gone)
    local out = {}
    if not itemId then return out end
    for name, c in pairs(list or {}) do
        if (c.gone and true or false) == (gone and true or false) and not (c.gone and c.off) then
            for _, id in pairs(c.items or {}) do
                if id == itemId then out[#out + 1] = name break end
            end
        end
    end
    table.sort(out)
    return out
end

function SC.DeletedOf(list, itemId) return SC.SetsOf(list, itemId, true) end

-- Pure: a copy's pieces, by slot: { { slot, id } } (an empty or ignored slot left out).
function SC.Pieces(c)
    local out = {}
    for slot, id in pairs(c and c.items or {}) do
        if type(id) == "number" and id > 1 then out[#out + 1] = { slot = slot, id = id } end
    end
    table.sort(out, function(a, b) return a.slot < b.slot end)
    return out
end

-- Pure: which of a copy's pieces you have. have(id) -> how many you carry or wear.
function SC.Have(c, have)
    local got, missing = {}, {}
    for _, p in ipairs(SC.Pieces(c)) do
        if (have(p.id) or 0) > 0 then got[#got + 1] = p else missing[#missing + 1] = p end
    end
    return got, missing
end

-------------------------------------------------------------------------------
-- Watching the game's sets
-------------------------------------------------------------------------------

function SC.Has() return CE ~= nil and CE.GetEquipmentSetIDs ~= nil and CE.GetEquipmentSetInfo ~= nil and CE.GetItemIDs ~= nil end

-- The game's sets now: { { id, name, icon, items } }, or nil when it can't say.
function SC.GameSets()
    if not SC.Has() then return nil end
    local ok, ids = pcall(CE.GetEquipmentSetIDs)
    if not ok or type(ids) ~= "table" then return nil end
    local out = {}
    for _, id in ipairs(ids) do
        local okI, name, icon = pcall(CE.GetEquipmentSetInfo, id)
        local okS, items = pcall(CE.GetItemIDs, id)
        if okI and name then
            local list = {}
            for slot, item in pairs(okS and type(items) == "table" and items or {}) do list[slot] = tonumber(item) end
            out[#out + 1] = { id = id, name = name, icon = icon, items = list }
        end
    end
    return out
end

local function invalidate()
    if ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate() end
    if ns.bagIcons and ns.bagIcons.MarkDirty then pcall(ns.bagIcons.MarkDirty) end
end

-- Pure: the sets renamed since the copies were made (by the game's number for them): { { old, new } }.
function SC.Renames(old, now)
    local out = {}
    for _, s in ipairs(now or {}) do
        for name, c in pairs(old or {}) do
            if s.name and name ~= s.name and c.id ~= nil and c.id == s.id and not c.gone and not old[s.name] then
                out[#out + 1] = { old = name, new = s.name }
            end
        end
    end
    table.sort(out, function(a, b) return a.old < b.old end)
    return out
end

-- Flow deleted a set because its spec is unticked (or you asked it to, own). The game may list it a moment longer.
SC.left = {}   -- { [the game's number] = { role, own } }, until it's gone
local function markLeft(c, role, own) c.gone, c.off, c.own = c.gone or time(), role, own or nil end
function SC.LeftOut(set, role, own)
    SC.left[set.id] = { role, own }
    local c = copies()[set.name]
    if c then markLeft(c, role, own) end
    invalidate()
end

function SC.Look(watching)
    local now = SC.GameSets()
    if not now then return end
    -- (26.52.83: renamed, here or in the game: its place, its picture and its spec go with the name.)
    if ns.setEdit then for _, r in ipairs(SC.Renames(copies(), now)) do ns.setEdit.Carry(r.old, r.new) end end
    local list, deleted = SC.Update(copies(), now, watching, time and time() or 0)
    ns.db.gear.setCopies = list
    local there, rest = {}, {}
    for _, s in ipairs(now) do there[s.id] = true end
    for _, name in ipairs(deleted) do
        local l = SC.left[list[name].id]
        if l then markLeft(list[name], l[1], l[2]) else rest[#rest + 1] = name end
    end
    for id in pairs(SC.left) do if watching and not there[id] then SC.left[id] = nil end end
    for _, name in ipairs(rest) do
        for role, rec in pairs(ns.db.gear.setMade or {}) do if rec.name == name then ns.db.gear.setMade[role] = nil end end   -- (your own doing: the next of that name isn't Flow's)
        local got = SC.Have(list[name], function(id) return ns.api.Count(id) end)
        ns:Log("gear", string.format("the game's set '%s' was deleted: Flow keeps its copy (%d piece(s) in your bags)", name, #got))
        -- (0.35.573) A set kept for a spec (or Flow's Fishing): how it comes back, said.
        local K = ns.keepSets
        local role = K and K.RoleOfSet and K.RoleOfSet(name)
        local SR = ns.setRecipes
        if role and K.Keeps and K.Keeps(role) then
            ns:Print(string.format("Your %s set was deleted. It's kept for %s, so Flow holds its pieces and Build sets (under your bags) brings it back; right-click a gear set icon, Deleted sets, to restore it now or let it go.", name, ns:RoleName(role)))
        elseif SR and SR.KeyOf and SR.KeyOf(name) then
            ns:Print(string.format("Your %s set was deleted. Right-click a gear set icon on your bags, Deleted sets, to build it again (or /flow sets restore %s).", name, name))
        else
            ns:Print(string.format("Your %s set was deleted. Flow keeps its pieces from being sold: right-click a gear set icon on your bags, Deleted sets, to restore it or let it go.", name))
        end
    end
    if #deleted > 0 then
        invalidate()
        if ns.keepSets and ns.keepSets.Refresh then pcall(ns.keepSets.Refresh, ns.keepSets) end
    end
end

ns:On("EQUIPMENT_SETS_CHANGED", function() ns.perf.Later(0.3, function() pcall(SC.Look, true) end) end)
ns:On("PLAYER_ENTERING_WORLD", function() ns.perf.After(3, function() pcall(SC.Look, false) end) end)

-- Kept while a deleted set's copy is held (before "in your set", whatever its tick says).
ns:Register("disposition", "deletedSet", { order = 14, check = function(i)
    local id = i.link and tonumber(i.link:match("item:(%d+)"))
    local names = SC.DeletedOf(ns.db.gear and ns.db.gear.setCopies, id)
    if #names == 0 then return nil end
    return { action = "keep", reason = "in your " .. table.concat(names, " / ") .. " set, which was deleted: kept until you restore it or let it go (right-click a gear set icon)" }
end })

-------------------------------------------------------------------------------
-- Restore, let go
-------------------------------------------------------------------------------

-- Puts the copy's pieces on, saves the set in the game under its name and
-- picture, and puts your own gear back on. done(ok, text).
-- (26.53.1: only its own pieces go in. A slot whose piece is gone, or that the set had nothing for, is left alone: it
-- was saved with what you happened to wear there.)
function SC.RestoreJob(name)
    local c = copies()[name]
    if not (c and c.gone) then return nil, tostring(name) .. " isn't a deleted set Flow has a copy of." end
    if not SC.Has() then return nil, "This game has no equipment sets." end
    -- (0.35.572) A set Flow has a recipe for (Fishing): built again from the recipe, only the
    -- slots it keeps, not the copy with everything you happened to wear.
    local SR = ns.setRecipes
    local rk = SR and SR.KeyOf and SR.KeyOf(name)
    if rk then
        local job, why = SR.Job(rk)
        if not job then return nil, why end
        local save = job.save
        job.save = function(changed)
            local ok, err = save(changed)
            if ok then c.gone = nil; invalidate() end
            return ok, err
        end
        return job
    end
    local got, missing = SC.Have(c, function(id) return ns.api.Count(id) end)
    if #got == 0 then return nil, string.format("None of the %s set's pieces are in your bags or on you: nothing to restore it from.", name) end
    local pieces, ignored = {}, {}
    for _, p in ipairs(got) do pieces[p.slot] = p.id end
    for s = 1, 19 do if not pieces[s] then ignored[s] = true end end
    return { label = name, pieces = pieces, ignored = ignored, keep = "Your " .. name .. " set isn't restored",
        save = function()
            local ok, err = ns.setEdit.Create(name, c.icon or 134400, ignored)
            if not ok then return nil, err end
            if c.off then   -- (still that spec's, ticked or not)
                ns.db.gear.setRoles = ns.db.gear.setRoles or {}
                ns.db.gear.setRoles[c.off] = name
            end
            c.gone, c.off, c.own = nil, nil, nil
            ns:Log("gear", string.format("restored the set '%s' with %d piece(s), %d missing", name, #got, #missing))
            ns.perf.Later(SC.SETTLE, function() pcall(SC.Look, false) end)
            return name
        end,
        text = function()
            return string.format("Restored your %s set with %d piece(s)%s.", name, #got,
                #missing > 0 and string.format(" (%d piece(s) are no longer in your bags: the set leaves those slots alone)", #missing) or "")
        end }
end
function SC.Restore(name, done, finished)
    done = done or function(_, text) if text then ns:Print(text) end end
    local job, why = SC.RestoreJob(name)
    if not job then return done(false, why) end
    local ok, no = ns.setBuild.Run({ job }, done, finished)
    if not ok then done(false, no) end
end

-------------------------------------------------------------------------------
-- Back to how it was (26.53.1)
--
-- A set saved over is gone in the game, and the copy above follows it. So before anything is saved over a set, what it
-- was is kept (the last SC.VERSIONS of them), and its icon's menu brings it back.
-------------------------------------------------------------------------------
SC.VERSIONS = 3
ns:PerCharacter("gear.setBefore")
local function versions(name)
    ns.db.gear.setBefore = ns.db.gear.setBefore or {}
    return ns.db.gear.setBefore[name] or {}
end
-- Pure: two versions of a set's pieces, the same? (a slot with nothing, 0 and 1 are all "nothing")
function SC.Same(a, b)
    for s = 1, 19 do
        local x, y = a.items[s], b.items[s]
        if (x and x > 1 and x or nil) ~= (y and y > 1 and y or nil) or ((a.ignored or {})[s] and true or false) ~= ((b.ignored or {})[s] and true or false) then return false end
    end
    return true
end
-- Pure: the versions with a new one first, each once, the oldest dropped.
function SC.WithVersion(list, v, max)
    local out = { v }
    for _, o in ipairs(list or {}) do if #out < max and not SC.Same(o, v) then out[#out + 1] = o end end
    return out
end
-- What you wear is about to be saved over a set (leaving `ignored` alone): what the set is now is kept, when that changes it.
function SC.KeepBefore(id, name, by, ignored)
    local SX = ns.setChange
    local now = { items = SX.Items(id), ignored = (SX.Ignored(id)) }
    local new = { items = {}, ignored = ignored or {} }
    for s, w in pairs(SX.Worn()) do if not new.ignored[s] then new.items[s] = w.id end end
    if not next(now.items) or SC.Same(now, new) then return false end
    now.at, now.by = time(), by
    local list = SC.WithVersion(versions(name), now, SC.VERSIONS)
    ns.db.gear.setBefore[name] = list
    return true
end
-- Pure: the menu's words. when: the time in words
function SC.BackText(v, when) return string.format("Back to how it was before %s (%s)", tostring(v.by or "a change"), tostring(when)) end
-- Puts a set back to a version of it. done(ok, text)
function SC.Back(set, v, done)
    done = done or function(_, text) if text then ns:Print(text) end end
    local ignored = v.ignored or {}
    local pieces = {}
    for _, p in ipairs(SC.Pieces(v)) do if not ignored[p.slot] then pieces[p.slot] = p.id end end
    local ok, no = ns.setBuild.Run({ { label = set.name, pieces = pieces, ignored = ignored,
        save = function()
            local SE = ns.setEdit
            local worn = ns.setChange.Worn()
            local okS, err = SE.SaveInto(set.id, SE.IgnoredAfter(ignored, {}, nil, SE.Strays(pieces, ignored, worn)), set.name, "you went back")
            return okS and set.name or nil, err
        end,
        text = function() return string.format("Your %s set is back to how it was before %s.", set.name, tostring(v.by or "a change")) end } }, done)
    if not ok then done(false, no) end
    return ok
end
-- The lines for a set's menu: one for each version kept that isn't what the set is now.
function SC.BackItems(set, fight)
    local out, SX = {}, ns.setChange
    if not (set and set.id and set.name) then return out end
    local now = { items = SX.Items(set.id), ignored = (SX.Ignored(set.id)) }
    for _, v in ipairs(versions(set.name)) do
        if not SC.Same(now, v) then
            local tips, gone = {}, nil
            for s = 1, 19 do
                local id = v.items[s]
                if id and id > 1 and id ~= now.items[s] then tips[#tips + 1] = SX.SLOTS[s] .. ": " .. SX.Name({ id = id }) end
            end
            local _, missing = SC.Have(v, ns.api.Count)
            if missing[1] then gone = SX.Name({ id = missing[1].id }) .. " isn't with you (your bank?): it can't be put back without it." end
            out[#out + 1] = { text = SC.BackText(v, date("%d %b %H:%M", v.at or 0)), back = v, disabled = fight or gone ~= nil,
                tip = (gone and gone .. "\n" or "") .. (#tips > 0 and "It takes back:\n" .. table.concat(tips, "\n") or "It takes nothing back in; some slots are left alone or emptied again."),
                func = function() SC.Back(set, v) end }
        end
    end
    return out
end

-- Forgets a deleted set's copy: its pieces go by the usual rules again.
function SC.LetGo(name)
    local c = copies()[name]
    if not (c and c.gone) then return false end
    copies()[name] = nil
    if ns.db.gear.setBefore then ns.db.gear.setBefore[name] = nil end
    invalidate()
    ns:Log("gear", "let the deleted set '" .. tostring(name) .. "' go")
    return true
end

-- The deleted sets, by name.
function SC.Deleted()
    local out = {}
    for name, c in pairs(copies()) do if c.gone then out[#out + 1] = name end end
    return ns.setOrder.Sort(out, ns.setOrder.Saved())
end

-- The entries for a gear set icon's right-click menu (SetIcons.lua).
function SC.MenuItems()
    local names = SC.Deleted()
    if #names == 0 then return {} end
    local items = { { sep = true }, { title = true, text = "Deleted sets",
        tipLines = { "Deleted sets", "Flow keeps a copy of each of your gear sets. While a deleted one's copy is kept, none of its pieces is sold, unless it went because you unticked its spec." } } }
    for _, name in ipairs(names) do
        local c = copies()[name]
        local got = SC.Have(c, function(id) return ns.api.Count(id) end)
        local n = #SC.Pieces(c)
        items[#items + 1] = { text = string.format("Restore %s (%d of %d pieces with you)", name, #got, n), restore = name,
            disabled = InCombatLockdown() or #got == 0,
            func = function() SC.Restore(name) end }
        items[#items + 1] = { text = "Let " .. name .. (c.off and " go (its spec is unticked: its pieces aren't kept for it)" or " go (its pieces can be sold again)"), letGo = name,
            func = function() if SC.LetGo(name) then ns:Print("Flow let your deleted " .. name .. " set go: its pieces go by the usual rules again.") end end }
    end
    return items
end

-------------------------------------------------------------------------------

function SC.Lines()
    local out = { "Flow: copies of your gear sets (a deleted one can be restored):" }
    local names = {}
    for name in pairs(copies()) do names[#names + 1] = name end
    ns.setOrder.Sort(names, ns.setOrder.Saved())
    for _, name in ipairs(names) do
        local c = copies()[name]
        local got = SC.Have(c, function(id) return ns.api.Count(id) end)
        out[#out + 1] = string.format("  %s: %d piece(s)%s", name, #SC.Pieces(c),
            c.gone and string.format(c.off and "; out of the game since its spec was unticked (%d with you, not kept for it)" or "; DELETED (%d with you, kept from being sold)", #got) or "")
    end
    if #names == 0 then out[#out + 1] = "  none yet (Flow copies them when it sees them)" end
    out[#out + 1] = "  /flow sets restore <name>   /flow sets letgo <name>"
    return out
end

ns.commands.sets = function(arg)
    local cmd, name = (arg or ""):match("^(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    if cmd == "restore" and name ~= "" then SC.Restore(name) return end
    if cmd == "letgo" and name ~= "" then
        ns:Print(SC.LetGo(name) and ("Flow let your deleted " .. name .. " set go.") or (name .. " isn't a deleted set Flow has a copy of."))
        return
    end
    for i, l in ipairs(SC.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
ns:Register("help", "sets", { order = 47, title = "Gear set copies", lines = {
    "/flow sets - Flow's copy of each of your gear sets. A deleted set's pieces aren't sold while its copy is kept.",
    "/flow sets restore <name> puts a deleted set back in the game (or right-click a gear set icon, Deleted sets); /flow sets letgo <name> forgets it.",
} })
