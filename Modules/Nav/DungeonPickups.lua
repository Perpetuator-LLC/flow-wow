-------------------------------------------------------------------------------
-- Flow - Nav/DungeonPickups.lua (26.52.120)
-- Where the things to pick up inside a dungeon lie: learned as you pick them up, else a guide's words.
--
-- "I believe one of those books is just sitting in the library and I didn't get it. ... But where are these 2?"
-- The game gives no position inside a dungeon and Questie has none for these, so a spot on a map can't be had.
-- What the game does say is the name of the small area you stand in ("Gallery of Treasures"):
--
--   * LEARNED: a quest's count moves inside with no kill behind it: that area, the boss beaten last and the object's
--     name are kept (ns.db.facts.pickups, for the whole account) and shared as a fact like the others
--     (Facts.lua, "I|quest|objective|area|boss|object"): game facts, nothing about you.
--   * A HINT: DP.HINTS, a few words of our own for things guides know the place of. Said to be a guide's and not
--     checked, until what was learned names the same area. What was learned in another area wins over it.
-------------------------------------------------------------------------------

local _, ns = ...
local DP = {}
ns.dungeonPickups = DP

DP.MAX = 3          -- areas kept for one thing
DP.LOOT_SECS = 5    -- a loot window or an "Opening" this long before the count moved is what moved it
DP.KILL_SECS = 6    -- with neither seen: a kill this long before means a drop
DP.OPENING = 3365   -- the "Opening" cast on a thing that lies there (its name in your language comes from the game)

-- [quest] = { [objective] = { words, area = the game's name for the place, after = the boss before it, seen } }
-- words: our own, from public guides, not looked at in WoW: Forever. Adding one is the maintainer's call.
-- seen: what a player found there themself (26.52.122), so it's said as it is.
DP.HINTS = {
    [1160] = { [1] = { area = "Gallery of Treasures", after = 3974,
        words = "on a table in the first side room on the left of the hallway after Houndmaster Loksey" } },
    [1049] = { [1] = {
        seen = "The blue book on the bottom left shelf of a bookcase, not the reddish one in the same wall, which can't be clicked",
        words = "it's the bookcase in the corner at the last turn before Arcanist Doan's long hall" } },
}

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

local function word(s) return type(s) == "string" and s ~= "" and not s:find("[|\n\"\\%c]") and #s <= 64 end

-- Pure: an objective's count, from its words ("Beginnings: 0/1" -> 0), else 1 or 0 by whether it's finished.
function DP.Count(o)
    local n = type(o) == "table" and type(o.text) == "string" and o.text:match("(%d+)%s*/%s*%d+")
    return tonumber(n) or (o and o.finished and 1 or 0)
end

-- Pure: was it picked up, not dropped by something killed? ev: { type (the objective's), now, loot = { kind, t } (the
-- last loot window: whose it was), opened = { name, t } (the last "Opening" cast), kill = t, fight }.
-- -> true and the object's name (nil: not known), or false and why
function DP.Judge(ev)
    if ev.type ~= "item" and ev.type ~= "object" then return false, "not a thing" end
    local loot = ev.loot and ev.now - ev.loot.t <= DP.LOOT_SECS and ev.loot or nil
    local opened = ev.opened and ev.now - ev.opened.t <= DP.LOOT_SECS and ev.opened.name or nil
    if loot and loot.kind == "GameObject" then return true, opened end
    if loot then return false, "from a creature" end
    if opened then return true, opened end
    if ev.fight or (ev.kill and ev.now - ev.kill <= DP.KILL_SECS) then return false, "a kill just before" end
    return true, nil
end

-- Pure: keeps where a thing was picked up. store: [quest][objective] = { { area, after, name, n } }. -> true: new
function DP.Note(store, quest, index, area, after, name)
    if not (type(quest) == "number" and type(index) == "number" and word(area)) then return false end
    store[quest] = store[quest] or {}
    local list = store[quest][index] or {}
    store[quest][index] = list
    for _, e in ipairs(list) do
        if e.area == area then
            e.n = (e.n or 1) + 1
            e.after, e.name = e.after or after, e.name or (word(name) and name or nil)
            return false
        end
    end
    if #list >= DP.MAX then return false end
    list[#list + 1] = { area = area, after = type(after) == "number" and after or nil, name = word(name) and name or nil, n = 1 }
    return true
end

-- Pure: where it lies, in words, or nil. learned: a list of DP.Note's; hint: DP.HINTS'; nameOf(npc) -> a boss's name.
-- -> words, "learned" | "guide" | "both"
function DP.Words(learned, hint, nameOf)
    local e = learned and learned[1]
    if not e then
        if not hint then return nil end
        return (hint.seen and hint.seen .. ". " or "") .. "Guides say: " .. hint.words .. " (not checked)", "guide"
    end
    if hint and hint.area then
        for _, l in ipairs(learned) do
            if l.area == hint.area then return "In the " .. l.area .. ", " .. hint.words, "both" end
        end
    end
    local areas = {}
    for i, l in ipairs(learned) do areas[i] = l.area end
    local boss = e.after and nameOf and nameOf(e.after) or nil
    local s = "Picked up before in: " .. table.concat(areas, " or ") .. (boss and (", after " .. boss) or "")
    if hint and not hint.area then return s .. ". " .. (hint.seen and hint.seen .. ". " or "") .. "Guides say: " .. hint.words .. " (not checked)", "both" end
    return s, "learned"
end

-- Pure: the lines to share: "I|quest|objective|area|boss (0: none)|object (may be empty)".
function DP.ShareLines(store)
    local lines = {}
    for quest, by in pairs(type(store) == "table" and store or {}) do
        for index, list in pairs(type(by) == "table" and by or {}) do
            for _, e in ipairs(type(list) == "table" and list or {}) do
                if type(quest) == "number" and type(index) == "number" and word(e.area) then
                    lines[#lines + 1] = string.format("I|%d|%d|%s|%d|%s", quest, index, e.area, tonumber(e.after) or 0, word(e.name) and e.name or "")
                end
            end
        end
    end
    table.sort(lines)
    return lines
end

-- Pure: one shared list's pick-ups into `into.pickups` (Facts.lua F.Shared).
function DP.SharedInto(into, data)
    into.pickups = into.pickups or {}
    for quest, by in pairs(type(data) == "table" and type(data.pickups) == "table" and data.pickups or {}) do
        for index, list in pairs(type(by) == "table" and by or {}) do
            for _, e in ipairs(type(list) == "table" and list or {}) do
                if type(e) == "table" then DP.Note(into.pickups, quest, index, e.area, e.after, e.name) end
            end
        end
    end
    return into
end

-------------------------------------------------------------------------------
-- In the game
-------------------------------------------------------------------------------

local function own()
    if not ns.db then return {} end
    ns.db.facts = ns.db.facts or {}
    ns.db.facts.pickups = ns.db.facts.pickups or {}
    return ns.db.facts.pickups
end

local function bossName(npc)
    local s = ns.dungeonBosses and ns.dungeonBosses.Store and ns.dungeonBosses.Store()
    if s and s.names and s.names[npc] then return s.names[npc] end
    local q = ns.quests and ns.quests.QuestieGet and ns.quests:QuestieGet("GetNPC", npc)
    return type(q) == "table" and q.name or nil
end

-- Where a quest's thing lies, in words, or nil: what you learned, else what players shared, with the hint.
function DP.Where(quest, index)
    local function of(store) return store and store[quest] and store[quest][index] or nil end
    local mine = of(own())
    local list = mine and #mine > 0 and mine or of(ns.facts and ns.facts.Shared().pickups)
    return DP.Words(list, of(DP.HINTS), bossName)
end

local loot, opened, kill   -- what happened last: whose loot window, what was opened, when something died to you
local function lootKind()
    if not (GetLootSourceInfo and GetNumLootItems) then return nil end
    for slot = 1, ns.api.Safe(GetNumLootItems()) or 0 do
        local ok, guid = pcall(GetLootSourceInfo, slot)
        guid = ok and ns.api.Safe(guid) or nil
        local kind = type(guid) == "string" and guid:match("^(%a+)%-")
        if kind then return kind end
    end
    return nil
end
local function inside() return ns.dungeonLeft and ns.dungeonLeft.Inside() ~= nil end
for _, ev in ipairs({ "LOOT_READY", "LOOT_OPENED" }) do
    ns:On(ev, function()
        if not inside() then return end
        local ok, kind = pcall(lootKind)
        if ok and kind then loot = { kind = kind, t = GetTime() } end
    end)
end
ns:On("UNIT_SPELLCAST_SENT", function(unit, target, _, spellID)
    if unit ~= "player" or not inside() then return end
    -- (Only the cast that opens a thing: any other's target may be a person.)
    local open = ns.api.SpellInfo(DP.OPENING)
    local cast = ns.api.SpellInfo(ns.api.Safe(spellID) or 0)
    if open and cast == open then
        local name = ns.api.Safe(target)
        opened = { name = word(name) and name or nil, t = GetTime() }
    end
end)
ns:On("CHAT_MSG_COMBAT_XP_GAIN", function() kill = GetTime() end)

-- The counts of your quests here moved: log: the quests of this dungeon (DungeonLeft.lua DL.Log); after: the boss beaten last.
local counts = {}
function DP.Look(log, after)
    local now = GetTime()
    for _, q in ipairs(log or {}) do
        local at, was = {}, counts[q.id]
        for i, o in ipairs(q.objectives or {}) do at[i] = DP.Count(o) end
        for _, i in ipairs(ns.learnedSpots.Moved(was, at)) do
            local o = q.objectives[i]
            local yes, what = DP.Judge({ type = o.type, now = now, loot = loot, opened = opened, kill = kill, fight = ns.InFight() })
            local area
            for _, get in ipairs({ GetSubZoneText or false, GetMinimapZoneText or false }) do
                local z = get and ns.api.Safe(get()) or nil
                if not area and word(z) then area = z end
            end
            if yes and area then
                local new = DP.Note(own(), q.id, i, area, after, what)
                ns:Log("dungeon", string.format("pick-up: quest %d objective %d in \"%s\"%s%s", q.id, i, area,
                    what and (", from " .. what) or "", new and "" or " (known)"))
                if new and ns.facts and ns.facts.ResetShared then ns.facts.ResetShared() end
            elseif yes or o.type == "item" or o.type == "object" then
                ns:Log("dungeon", string.format("pick-up: quest %d objective %d moved, not learned: %s", q.id, i, yes and "the game names no area" or tostring(what)))
            end
        end
        counts[q.id] = at
    end
end
function DP.Forget() counts = {} end   -- (coming in: what you had before isn't a move)

function DP.Lines()
    local mine, came = #DP.ShareLines(own()), #DP.ShareLines(ns.facts and ns.facts.Shared().pickups)
    local out = { string.format("  things picked up in dungeons: %d place(s) learned by you, %d came with Flow", mine, came) }
    for i, l in ipairs(DP.ShareLines(own())) do if i <= 12 then out[#out + 1] = "    " .. l:gsub("|", " / ") end end
    return out
end
