-------------------------------------------------------------------------------
-- Flow - Gear/SetOrder.lua
-- The order your gear sets stand in, wherever Flow lists them (26.52.83).
--
-- "It'd be nice if I could change the order of them. You can see them if I go in the equipment manager. I
-- can't change the order of them." The game has no call that orders its sets (its Equipment Manager lists
-- them its own way), so this is Flow's order: the icons on your bags, the sets an item's tooltip names, the
-- copies Flow keeps. Kept for each character by the sets' names: one you never placed goes last (by name),
-- one that's gone isn't there, one you rename keeps its place (SetEdit.lua). Nothing placed: by name.
--
--   ns.setOrder.Sort(list[, order][, nameOf])   -- puts a list of sets in your order, and returns it
--   ns.setOrder.Move(name, by) / MoveTo(from, to) / ByName()   -- places among those you see (SO.Shown)
-------------------------------------------------------------------------------

local _, ns = ...
local SO = {}
ns.setOrder = SO

ns:OnLoad(function(saved) saved.gear = saved.gear or {} end)
ns:PerCharacter("gear.setOrder")

function SO.Saved() return ns.db and ns.db.gear and ns.db.gear.setOrder or nil end

local function nameOfSet(s) return type(s) == "table" and s.name or s end
-- Pure: a list in your order. order: names, first to last (nil: by name); nameOf(entry): its set's name
function SO.Sort(list, order, nameOf)
    nameOf = nameOf or nameOfSet
    local at = {}
    for i, name in ipairs(order or {}) do at[name] = at[name] or i end
    table.sort(list, function(a, b)
        local na, nb = tostring(nameOf(a)), tostring(nameOf(b))
        local ia, ib = at[na], at[nb]
        if ia ~= ib then
            if ia and ib then return ia < ib end
            return ia ~= nil
        end
        if na ~= nb then return na < nb end
        return tostring(type(a) == "table" and a.id or a) < tostring(type(b) == "table" and b.id or b)
    end)
    return list
end
-- Pure: the names with one moved. -> a new list, or nil when that's no move
function SO.Moved(names, from, to)
    if not (names[from] and names[to]) or from == to then return nil end
    local out = {}
    for i, n in ipairs(names) do out[i] = n end
    table.insert(out, to, table.remove(out, from))
    return out
end
-- Pure: where a set stands.
function SO.At(names, name)
    for i, n in ipairs(names or {}) do if n == name then return i end end
    return nil
end

-- Your sets' names now, in your order (the tests stand in for it).
function SO.Names()
    local out = {}
    local ids = ns.setIcons and ns.setIcons.Ids and ns.setIcons.Ids() or {}
    for _, id in ipairs(ids) do
        local ok, name = pcall(C_EquipmentSet.GetEquipmentSetInfo, id)
        if ok and type(name) == "string" and name ~= "" then out[#out + 1] = name end
    end
    return SO.Sort(out, SO.Saved())
end

-- (26.53.229) Those with an icon on your bags: not the set of a spec you've unticked (K.SetKept).
function SO.Shown()
    local out = {}
    for _, name in ipairs(SO.Names()) do if ns.keepSets.SetKept(name) then out[#out + 1] = name end end
    return out
end
-- Pure: all your sets, with those you see in their new order; the others stay where they are. all, shown: names
function SO.Merge(all, shown)
    local seen, out, n = {}, {}, 0
    for _, name in ipairs(shown) do seen[name] = true end
    for i, name in ipairs(all) do
        if seen[name] then n = n + 1; out[i] = shown[n] else out[i] = name end
    end
    return out
end

local function save(order, why)
    ns.db.gear.setOrder = order
    ns:Log("gear", "gear set order: " .. (order and table.concat(order, ", ") or "by name") .. " (" .. why .. ")")
    if ns.setMarks then ns.setMarks.Dirty() end
    if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
    if ns.setIcons then ns.setIcons.Refresh() end
end
-- The set at one place goes to another (the places as the icons stand). -> true when it moved
function SO.MoveTo(from, to)
    local order = SO.Moved(SO.Shown(), from, to)
    if not order then return false end
    save(SO.Merge(SO.Names(), order), order[to] .. " to place " .. to)
    return true
end
-- A set goes that many places on (-1: one to the left). -> true when it moved
function SO.Move(name, by)
    local at = SO.At(SO.Shown(), name)
    return at ~= nil and SO.MoveTo(at, at + by)
end
function SO.ByName() save(nil, "ordered by name") end
-- A set was renamed: it keeps its place.
function SO.Renamed(old, new)
    local at = SO.At(SO.Saved(), old)
    if at then SO.Saved()[at] = new end
end
