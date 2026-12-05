-------------------------------------------------------------------------------
-- Flow - Crafting/Cultivation.lua
-- What the game says about Cultivation, before Flow suggests it (0.35.739).
--
-- "You're actually suggesting that I use Cultivation when I come up on plants ... it will create a
-- duplicate. During a duplicate, you can harvest without requiring Herbalism ... Do I need to be doing
-- that on all plants that I come by?" On WoW: Forever the tauren's Cultivation is a spell you cast (in
-- classic it was a passive +15 Herbalism). It reached button 4 only as one of your spells filling an
-- empty press. Whether it's worth casting at every herb depends on things Flow doesn't know yet: its
-- cooldown, its cast, whether it needs the herb in front of you, and whether the copy really gives a
-- second harvest. So first Flow asks the game and watches you use it:
--   * its own words, cast time and cooldown (the game's spell data), read at login;
--   * each time you cast it: what was in front of you (the game's soft target), the cooldown it then
--     shows, and how many gathers you made in the minute after (a copy should make that two).
-- The diagnostics carry it all ("cultivation"); then the Flow key can offer it at a herb when it's ready.
-- Kept per character (its uses) and nothing about you: a spell, a herb's name, seconds.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local CU = {}
ns.cultivation = CU

CU.SPELL = "Cultivation"
CU.KEEP = 6          -- uses remembered
CU.AFTER = 60        -- seconds after a cast whose gathers count for it
CU.GATHER = { ["Herb Gathering"] = true, Herbalism = true }

ns:OnLoad(function(saved) saved.cultivation = saved.cultivation or { uses = {} } end)
ns:PerCharacter("cultivation")

local function db() return ns.db and ns.db.cultivation end

-- Pure: keeps a use, the newest last, at most max. -> the list
function CU.Note(list, rec, max)
    list[#list + 1] = rec
    while #list > (max or CU.KEEP) do table.remove(list, 1) end
    return list
end

-- Pure: seconds as words ("45 s", "2 min", "1 h 30 min"; nil: "not known").
function CU.Span(s)
    if type(s) ~= "number" then return "not known" end
    if s <= 0 then return "none" end
    if s < 120 then return string.format("%d s", math.floor(s + 0.5)) end
    if s < 3600 then return string.format("%d min", math.floor(s / 60 + 0.5)) end
    local h = math.floor(s / 3600)
    local m = math.floor((s - h * 3600) / 60 + 0.5)
    return m > 0 and string.format("%d h %d min", h, m) or string.format("%d h", h)
end

-- What the game's spell data says (nil fields: it didn't say).
function CU.Facts()
    local out = { known = ns.rotation and ns.rotation.Knows and ns.rotation:Knows(CU.SPELL) or false }
    local _, _, _, id = A.SpellInfo(CU.SPELL)
    id = A.Safe(id)
    out.id = id
    if not id then return out end
    local okD, desc = pcall(A.Description, CU.SPELL)
    desc = okD and A.Safe(desc) or nil
    if type(desc) == "string" and desc ~= "" then out.desc = desc:gsub("[\r\n]+", " ") end
    if GetSpellBaseCooldown then
        local ok, ms = pcall(GetSpellBaseCooldown, id)
        ms = ok and A.Safe(ms) or nil
        if type(ms) == "number" then out.baseCd = ms / 1000 end
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, id)
        local cast = ok and type(info) == "table" and A.Safe(info.castTime) or nil
        if type(cast) == "number" then out.cast = cast / 1000 end
    end
    local okC, start, dur = pcall(A.CooldownRaw, CU.SPELL)
    start, dur = okC and A.Safe(start) or nil, okC and A.Safe(dur) or nil
    if type(start) == "number" and type(dur) == "number" then
        out.left = (start > 0 and dur > 0) and math.max(0, start + dur - GetTime()) or 0
    end
    return out
end

-- A cast: what was in front of you, then (a second later) the cooldown it shows.
local open   -- the latest use, while its gathers are counted
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local d = db()
    if not d then return end
    local name = A.Safe(A.SpellInfo(A.Safe(spellID) or 0))
    if name == CU.SPELL then
        local X = ns.actions
        local o = X and X.SoftObject and X.SoftObject()
        local rec = { at = date("%m-%d %H:%M"), t = GetTime(), front = o and o.name or nil, object = o and o.object or nil, gathers = 0 }
        CU.Note(d.uses, rec)
        open = rec
        ns:Log("cultivation", "cast Cultivation; in front of you: " .. tostring(rec.front or "nothing the game names"))
        if C_Timer and C_Timer.After then
            C_Timer.After(1, function()
                local f = CU.Facts()
                rec.cd = f.left
                if f.left and f.left > 0 then d.cooldown = f.left end
            end)
        end
    end
end)
-- A gather in the minute after a cast counts for it (a copy should make it two).
ns:On("UNIT_SPELLCAST_START", function(unit, _, spellID)
    if unit ~= "player" or not open then return end
    local name = A.Safe(A.SpellInfo(A.Safe(spellID) or 0))
    if not CU.GATHER[name or ""] then return end
    if GetTime() - (open.t or 0) > CU.AFTER then open = nil return end
    open.gathers = (open.gathers or 0) + 1
end)

-- The diagnostics.
function CU.Lines()
    local f = CU.Facts()
    local d = db() or { uses = {} }
    local out = {}
    if not f.id then
        out[1] = "Flow: Cultivation: the game has no such spell for you"
        return out
    end
    out[1] = string.format("Flow: Cultivation (spell %s): known %s; cast %s; cooldown from the game's data %s, seen after a cast %s; ready in %s",
        tostring(f.id), tostring(f.known), f.cast and (f.cast == 0 and "instant" or CU.Span(f.cast)) or "not known",
        CU.Span(f.baseCd), CU.Span(d.cooldown), CU.Span(f.left))
    out[#out + 1] = "  its words: " .. tostring(f.desc or "(not loaded yet)")
    if #(d.uses or {}) == 0 then
        out[#out + 1] = "  cast this session or before: never seen"
    else
        for i = #d.uses, 1, -1 do
            local u = d.uses[i]
            out[#out + 1] = string.format("  %s: in front of you %s; cooldown after %s; gathers in the minute after: %d",
                tostring(u.at), u.front and (tostring(u.front) .. (u.object and " (an object)" or "")) or "nothing named",
                CU.Span(u.cd), u.gathers or 0)
        end
    end
    return out
end
ns.commands.cultivation = function()
    for i, l in ipairs(CU.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
