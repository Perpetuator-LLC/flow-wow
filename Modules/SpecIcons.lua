-- Spec icons (0.35.982): the picture on each spec's upgrade mark, tooltip line, tick box and gear set.
--
-- "The item upgrade marks show plain green, red and blue squares instead of a spec icon" (13 Dec 2026, a warlock
-- and a priest): only Paladin and Druid named an icon in their class data, so every other class's marks were
-- their coloured rim alone. Now, for each role, best first:
--   1. the game's own icon for the spec or talent tree whose name is in Flow's spec name
--      (GetSpecializationInfoForClassID for any class, else GetTalentTabInfo for your own; probed, behind pcall);
--   2. the class data's `icon`;
--   3. a built-in icon of that spec's signature spell (ns.SPEC_ICON_BUILTIN, Classes/ClassData.lua);
--   4. an icon for the role itself (ns.ROLE_ICON_FALLBACK), so a role a class hasn't got is never bare either.
-- Two roles the game would give the same picture (a druid's cat and bear are both Feral) skip the game's.
-- Answers are kept per class; nothing is read per frame. The diagnostics' "spec icons" says which source won.

local _, ns = ...

local SI = {}
ns.specIcons = SI

SI.ROLES = ns.roles.LIST
-- The game's class numbers, for GetSpecializationInfoForClassID.
SI.CLASS_ID = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }

local function usable(icon)
    return (type(icon) == "number" and icon > 0) or (type(icon) == "string" and icon ~= "")
end

-- Pure: which of the game's specs or trees ({ { name, icon } }) Flow's spec name means: the one whose name
-- comes first in it ("Arms / Fury" is Arms), case aside. nil when none is named.
function SI.Match(flowName, game)
    if type(flowName) ~= "string" then return nil end
    local lower, best, at = flowName:lower(), nil, nil
    for _, g in ipairs(game or {}) do
        if type(g.name) == "string" and g.name ~= "" and usable(g.icon) then
            local p = lower:find(g.name:lower(), 1, true)
            if p and (not at or p < at) then best, at = g, p end
        end
    end
    return best
end

-- Pure: every role's icon and where it came from ("game", "class data", "built-in", "role"), for a class's
-- data, the game's specs for it (may be empty) and the built-in table.
function SI.Resolve(class, data, game, builtin, fallback)
    local specs = type(data) == "table" and type(data.specs) == "table" and data.specs or {}
    builtin = builtin or ns.SPEC_ICON_BUILTIN or {}
    fallback = fallback or ns.ROLE_ICON_FALLBACK or {}
    local fromGame, used = {}, {}
    for _, role in ipairs(SI.ROLES) do
        local s = specs[role]
        local g = s and SI.Match(s.name, game)
        if g then
            fromGame[role] = g
            used[g.icon] = (used[g.icon] or 0) + 1
        end
    end
    local out = {}
    for _, role in ipairs(SI.ROLES) do
        local s, g = specs[role], fromGame[role]
        local own = builtin[class or ""] and builtin[class or ""][role]
        if g and used[g.icon] == 1 then out[role] = { icon = g.icon, from = "game", game = g.name }
        elseif s and usable(s.icon) then out[role] = { icon = s.icon, from = "class data" }
        elseif usable(own) then out[role] = { icon = own, from = "built-in" }
        else out[role] = { icon = fallback[role], from = "role" } end
    end
    return out
end

-- What the game says about a class's specs: { { name, icon } }, and which call said it. Never errors.
function SI.GameSpecs(class)
    local out, how = {}, nil
    local id = SI.CLASS_ID[class or ""]
    if id and GetSpecializationInfoForClassID then
        local n = 4
        if GetNumSpecializationsForClassID then
            local ok, c = pcall(GetNumSpecializationsForClassID, id)
            if ok and type(c) == "number" then n = c end
        end
        for i = 1, n do
            local ok, _, name, _, icon = pcall(GetSpecializationInfoForClassID, id, i)
            if ok and type(name) == "string" then out[#out + 1] = { name = name, icon = icon } end
        end
        if #out > 0 then return out, "GetSpecializationInfoForClassID" end
    end
    local _, mine = UnitClass("player")
    if class == mine and GetNumTalentTabs and GetTalentTabInfo then
        local okN, tabs = pcall(GetNumTalentTabs)
        for tab = 1, okN and tonumber(tabs) or 0 do
            local r = { pcall(GetTalentTabInfo, tab) }
            if r[1] then
                -- Classic gives (name, icon, ...); later clients (id, name, description, icon, ...).
                local name, icon = r[2], r[3]
                if type(r[2]) == "number" then name, icon = r[3], r[5] end
                if type(name) == "string" then out[#out + 1] = { name = name, icon = icon } end
            end
        end
        if #out > 0 then how = "GetTalentTabInfo" end
    end
    return out, how
end

local cache, ready = {}, false
-- Before the world is entered the talent tabs may not answer yet: nothing is kept until then.
ns:On("PLAYER_ENTERING_WORLD", function() if not ready then ready = true; cache = {} end end)

function SI.For(class)
    class = class or select(2, UnitClass("player"))
    local c = cache[class or ""]
    if c then return c end
    local game, how = SI.GameSpecs(class)
    c = { roles = SI.Resolve(class, ns:Get("class", class or ""), game), how = how, game = game }
    if ready then cache[class or ""] = c end
    return c
end

-- The icon for one of your roles: a path or file number, never nil.
function SI.Path(role, class)
    local r = SI.For(class).roles[role]
    return r and r.icon, r and r.from
end

-- The diagnostics' "spec icons": each role's icon and where it came from, for your class.
function SI.Lines(class)
    class = class or select(2, UnitClass("player"))
    local c = SI.For(class)
    local names = {}
    for _, g in ipairs(c.game or {}) do names[#names + 1] = string.format("%s=%s", tostring(g.name), tostring(g.icon)) end
    local out = { string.format("spec icons (SpecIcons.lua) %s: the game's specs %s%s", tostring(class),
        c.how and ("from " .. c.how .. ": ") or "none (GetSpecializationInfoForClassID and GetTalentTabInfo gave nothing)",
        table.concat(names, ", ")) }
    local d = ns:Get("class", class or "")
    for _, role in ipairs(ns.roles.For(d and d.specs)) do
        local r = c.roles[role]
        out[#out + 1] = string.format("  %s: %s (%s%s)", role, tostring(r.icon), r.from, r.game and (", the game's " .. r.game) or "")
    end
    return out
end
