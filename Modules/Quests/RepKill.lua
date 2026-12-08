-------------------------------------------------------------------------------
-- Flow - Quests/RepKill.lua
-- How much reputation a creature gives when you kill it, and what it costs (0.35.841).
--
-- "It would be really nice if we showed how much rep a user's going to get for killing mobs, so they
-- know whether the higher-level and lower-level ones give the same amount of rep. That can be a Ctrl
-- tooltip, the second tooltip." (Gelkis Alliance: "Slay Magram centaur to increase your reputation
-- with the Gelkis Clan", one step for every Magram kind that counts, 0.35.835.)
--
-- Where the numbers come from: the game's own words. After a kill it says each reputation change
-- in chat (CHAT_MSG_COMBAT_FACTION_CHANGE: "Reputation with Gelkis Clan Centaur increased by 5.");
-- Flow reads those with patterns made from the game's own format strings (FACTION_STANDING_*), and
-- ties each change to the creature that just died: the dead target's NPC number (its GUID), or the
-- creature the game's "X dies, you gain N experience" line names. (The combat log is closed to
-- add-ons on Forever: Compat.lua A.CombatLogAllowed.) Each kill counts each faction once, and a
-- change while a quest is being handed in isn't a kill's.
--
-- Kept per creature (its NPC number), not per player: a game fact (Facts.lua, FlowDB.facts.rep), shared
-- with /flow places share like the trainer lines, merged into Learned\Facts.lua by
-- tools\share-facts.ps1, so every Flow player sees the numbers before their first kill. A bonus the
-- message names ("(+2 bonus)") is taken off, so the base is kept; one it doesn't name (a racial one:
-- the game says whether you know Diplomacy) marks the record "with a reputation bonus".
--
-- Shown:
--   the step's tooltip with Ctrl (Flow's key for more): each kind, its levels and what a kill gives
--     and costs; whether every kind gives the same; about how many more kills to the next standing
--     (from your standing, as the game reports it);
--   the creature's own tooltip, when it counts for a step on your route: what a kill gives.
-- Not known yet: "Rep per kill: not seen yet. Kill one to learn it."
--   /flow rep    what Flow has learned, and the game's last reputation messages
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local RK = {}
ns.repKill = RK

RK.WINDOW = 2.5     -- seconds a kill and its reputation messages may be apart
RK.LINES = 8        -- kinds listed on a step's tooltip (then "and N more")
RK.SHARE_NONE = 3   -- kills with no change before "gives none" is shared
RK.heard = {}       -- the game's last reputation messages, as it said them (/flow rep, the diagnostics)

ns:OnLoad(function(saved)
    saved.facts = saved.facts or {}
    saved.facts.rep = saved.facts.rep or {}
end)
local function store() return ns.db and ns.db.facts and ns.db.facts.rep end

-------------------------------------------------------------------------------
-- Reading the game's messages
-------------------------------------------------------------------------------

-- Pure: a Lua pattern from one of the game's format strings ("Reputation with %s increased by %d."),
-- and which argument each capture is. %s -> any text, %d -> a number, %.1f -> a number with a point;
-- "%2$d" keeps its own place. -> pattern, { argIndex, ... }, { [argIndex] = "s" | "n" } or nil
function RK.Pattern(fmt, open)
    if type(fmt) ~= "string" or fmt == "" then return nil end
    local out, caps, kinds, i, nextArg = { "^" }, {}, {}, 1, 1
    while i <= #fmt do
        local c = fmt:sub(i, i)
        if c == "%" then
            if fmt:sub(i + 1, i + 1) == "%" then
                out[#out + 1] = "%%"; i = i + 2
            else
                -- (A place of its own, "%2$d", or the next argument; then flags, width, precision.)
                local pos = fmt:match("^%%(%d+)%$", i)
                local j = pos and (i + #pos + 2) or (i + 1)
                local spec, after = fmt:match("^[%-%+ #0]*%d*%.?%d*([sdfi])()", j)
                if not spec then return nil end
                local arg = tonumber(pos) or nextArg
                if not pos then nextArg = nextArg + 1 end
                caps[#caps + 1] = arg
                kinds[arg] = spec == "s" and "s" or "n"
                out[#out + 1] = spec == "s" and "(.-)" or (spec == "f" and "([%d%.]+)" or "(%d+)")
                i = after
            end
        else
            out[#out + 1] = c:find("[%^%$%(%)%.%[%]%*%+%-%?]") and ("%" .. c) or c
            i = i + 1
        end
    end
    if not open then out[#out + 1] = "$" end
    return table.concat(out), caps, kinds
end

-- The game's reputation messages: { global, sign }. The fallbacks are Classic's and the newer wording,
-- for a client that doesn't have a global.
RK.FORMATS = {
    { "FACTION_STANDING_INCREASED_ACH_BONUS", 1 }, { "FACTION_STANDING_INCREASED_BONUS", 1 },
    { "FACTION_STANDING_INCREASED_DOUBLE_BONUS", 1 }, { "FACTION_STANDING_INCREASED_ACCOUNT_WIDE", 1 },
    { "FACTION_STANDING_DECREASED_ACCOUNT_WIDE", -1 },
    { "FACTION_STANDING_INCREASED", 1 }, { "FACTION_STANDING_DECREASED", -1 },
}
RK.FALLBACK = {
    { "Reputation with %s increased by %d.", 1 }, { "Reputation with %s decreased by %d.", -1 },
    { "Your %s reputation has increased by %d.", 1 }, { "Your %s reputation has decreased by %d.", -1 },
}
-- Pure: the patterns, from the formats (get(name) -> the game's string or nil). -> { { pat, caps, kinds, sign } }
function RK.Patterns(get)
    local out, seen = {}, {}
    local function add(fmt, sign)
        if type(fmt) ~= "string" or seen[fmt] then return end
        seen[fmt] = true
        local pat, caps, kinds = RK.Pattern(fmt)
        if pat then out[#out + 1] = { pat = pat, caps = caps, kinds = kinds, sign = sign } end
    end
    for _, f in ipairs(RK.FORMATS) do add(get and get(f[1]), f[2]) end
    for _, f in ipairs(RK.FALLBACK) do add(f[1], f[2]) end
    return out
end
local patterns
local function gamePatterns()
    patterns = patterns or RK.Patterns(function(name) local v = _G[name]; return type(v) == "string" and v or nil end)
    return patterns
end

-- Pure: one reputation message -> { faction, amount (signed: a loss is below 0), bonus } or nil.
-- The first text argument is the faction, the first number the amount, a second number the bonus.
function RK.Parse(msg, pats)
    if type(msg) ~= "string" then return nil end
    for _, p in ipairs(pats or gamePatterns()) do
        local got = { msg:match(p.pat) }
        if #got > 0 then
            local byArg = {}
            for k, arg in ipairs(p.caps) do byArg[arg] = got[k] end
            local args = {}
            for arg in pairs(byArg) do args[#args + 1] = arg end
            table.sort(args)
            local faction, nums = nil, {}
            for _, arg in ipairs(args) do
                if p.kinds[arg] == "s" then faction = faction or byArg[arg]
                else nums[#nums + 1] = tonumber(byArg[arg]) end
            end
            if type(faction) == "string" and faction ~= "" and nums[1] then
                return { faction = faction, amount = p.sign * nums[1], bonus = nums[2] }
            end
        end
    end
    return nil
end

-- Pure: the pattern for the creature a kill's experience line names ("%s dies, you gain %d experience."):
-- the format up to the text after the name. -> pattern or nil
function RK.KillPattern(fmt)
    if type(fmt) ~= "string" then return nil end
    local s = fmt:find("%%%d*%$?s")
    if not s then return nil end
    local after = fmt:sub(s):gsub("^%%%d*%$?s", "")
    local stop = after:find("%%")
    local tail = stop and after:sub(1, stop - 1) or after
    local head = fmt:sub(1, s - 1)
    local function esc(t) return (t:gsub("[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0")) end
    if tail == "" then return nil end
    return "^" .. esc(head) .. "(.-)" .. esc(tail)
end
local killPats
local function killPatterns()
    if killPats then return killPats end
    killPats = {}
    for _, name in ipairs({ "COMBATLOG_XPGAIN_FIRSTPERSON", "COMBATLOG_XPGAIN_EXHAUSTION1", "COMBATLOG_XPGAIN_FIRSTPERSON_GROUP" }) do
        local p = RK.KillPattern(_G[name])
        if p then killPats[#killPats + 1] = p end
    end
    killPats[#killPats + 1] = "^(.-) dies, you gain"
    return killPats
end
-- Pure: the creature a kill's experience line names, or nil.
function RK.KillName(msg, pats)
    if type(msg) ~= "string" then return nil end
    for _, p in ipairs(pats or killPatterns()) do
        local name = msg:match(p)
        if name and name ~= "" then return name end
    end
    return nil
end

-------------------------------------------------------------------------------
-- Recording (pure: the state and the store are passed in)
-------------------------------------------------------------------------------
--   state: { kills = { [guid] = { npcId, name, t, got = { [faction] = true } } }, order = { guid, ... } }
--   store: { [npcId] = { name, k = kills seen, f = { [faction] = { lo, hi, n, b } } } }
function RK.NewState() return { kills = {}, order = {} } end

-- A kill: counted once a creature (by its GUID). -> the kill
function RK.SeeKill(state, rec, kill, now)
    if not (state and kill and kill.guid and type(kill.npcId) == "number") then return nil end
    local k = state.kills[kill.guid]
    if k then return k end
    k = { npcId = kill.npcId, name = kill.name, t = now, got = {} }
    state.kills[kill.guid] = k
    state.order[#state.order + 1] = kill.guid
    if rec then
        local r = rec[kill.npcId] or { f = {} }
        rec[kill.npcId] = r
        r.f = r.f or {}
        r.k = (r.k or 0) + 1
        if type(kill.name) == "string" and kill.name ~= "" then r.name = kill.name end
    end
    return k
end

-- The kill a change belongs to: the latest one within the window. -> guid, kill
function RK.Latest(state, now)
    for i = #(state and state.order or {}), 1, -1 do
        local guid = state.order[i]
        local k = state.kills[guid]
        if k and k.t <= now and now - k.t <= RK.WINDOW then return guid, k end
    end
    return nil
end

-- Pure: a change kept for a creature, the base where the message names the bonus. -> true if new or wider
function RK.Note(rec, npcId, change, bonus)
    if not (rec and type(npcId) == "number" and change and type(change.faction) == "string") then return false end
    local amount = change.amount
    if type(amount) ~= "number" or amount == 0 then return false end
    if type(change.bonus) == "number" and change.bonus > 0 and amount > 0 then
        amount = math.max(1, math.floor(amount - change.bonus + 0.5)); bonus = false
    end
    local r = rec[npcId] or { f = {}, k = 0 }
    rec[npcId] = r
    r.f = r.f or {}
    local f = r.f[change.faction]
    -- (A base amount wins over one seen with a bonus: the bonus one is dropped.)
    if f and f.b and not bonus then f = nil end
    if f and bonus and not f.b then return false end
    if not f then
        r.f[change.faction] = { lo = amount, hi = amount, n = 1, b = bonus or nil }
        return true
    end
    f.n = (f.n or 0) + 1
    local wider = false
    if amount < f.lo then f.lo, wider = amount, true end
    if amount > f.hi then f.hi, wider = amount, true end
    return wider
end

-- A reputation change heard: given to the latest kill, once a faction a kill. busy: a quest is being
-- handed in (its reward isn't a kill's). -> the kill's npcId or nil, and why not
function RK.OnChange(state, rec, change, now, busy, bonus)
    if not change then return nil, "not a reputation message" end
    if busy then return nil, "a quest was being handed in" end
    local _, k = RK.Latest(state, now)
    if not k then return nil, "no kill just before it" end
    if k.got[change.faction] then return nil, "this kill already gave " .. change.faction end
    k.got[change.faction] = true
    RK.Note(rec, k.npcId, change, bonus)
    return k.npcId
end

-- Old kills forgotten (they've had their window).
function RK.Settle(state, now)
    local keep = {}
    for _, guid in ipairs(state.order) do
        local k = state.kills[guid]
        if k and now - k.t <= RK.WINDOW * 4 then keep[#keep + 1] = guid else state.kills[guid] = nil end
    end
    state.order = keep
end

-------------------------------------------------------------------------------
-- What's known: yours, then what came with Flow
-------------------------------------------------------------------------------

-- Pure: one creature's record from yours and the shared one: each faction's lowest and highest
-- (a base amount wins over a bonus one), the kills seen, and whether it's known to give none.
-- -> { name, f = { [faction] = { lo, hi, b } }, k, none } or nil
function RK.Merge(own, shared, sharedNone)
    if not own and not shared and not sharedNone then return nil end
    local out = { f = {}, k = 0 }
    for _, src in ipairs({ own or {}, shared or {} }) do
        out.name = out.name or src.name
        out.k = out.k + (tonumber(src.k) or 0)
        for faction, f in pairs(src.f or {}) do
            local o = out.f[faction]
            if not o or (o.b and not f.b) then
                out.f[faction] = { lo = f.lo, hi = f.hi, b = f.b or nil }
            elseif not (f.b and not o.b) then
                o.lo, o.hi = math.min(o.lo, f.lo), math.max(o.hi, f.hi)
            end
        end
    end
    if sharedNone then out.k = math.max(out.k, sharedNone) end
    out.none = next(out.f) == nil and out.k > 0
    if next(out.f) == nil and out.k == 0 then return nil end
    return out
end
function RK.Of(npcId)
    if type(npcId) ~= "number" then return nil end
    local own = store()
    local sh = ns.facts and ns.facts.Shared and ns.facts.Shared() or {}
    return RK.Merge(own and own[npcId], sh.rep and sh.rep[npcId], sh.none and sh.none[npcId])
end

-------------------------------------------------------------------------------
-- Words
-------------------------------------------------------------------------------

local function num(lo, hi)
    local sign = lo >= 0 and "+" or "-"
    if lo == hi then return sign .. math.abs(lo) end
    if lo >= 0 then return string.format("+%d-%d", lo, hi) end
    return string.format("-%d-%d", math.abs(hi), math.abs(lo))
end
-- Pure: what a kill gives and costs: "+5 Gelkis Clan Centaur, -25 Magram Clan Centaur" (gains first,
-- the biggest first). -> text, bonus seen
function RK.Amounts(r)
    local list = {}
    for faction, f in pairs(r and r.f or {}) do list[#list + 1] = { faction = faction, lo = f.lo, hi = f.hi, b = f.b } end
    table.sort(list, function(a, b)
        if (a.hi > 0) ~= (b.hi > 0) then return a.hi > 0 end
        if math.abs(a.hi) ~= math.abs(b.hi) then return math.abs(a.hi) > math.abs(b.hi) end
        return a.faction < b.faction
    end)
    local parts, bonus = {}, false
    for _, f in ipairs(list) do
        parts[#parts + 1] = num(f.lo, f.hi) .. " " .. f.faction
        bonus = bonus or f.b == true
    end
    return table.concat(parts, ", "), bonus
end

-- Pure: a step's creatures: { { id, name, min, max } } from its droppers (with their numbers) and
-- its mobIds (named from what's known).
function RK.MobsOf(goal, of)
    local out, seen = {}, {}
    for _, m in ipairs(goal and goal.droppers or {}) do
        if type(m.id) == "number" and not seen[m.id] then
            seen[m.id] = true
            out[#out + 1] = { id = m.id, name = m.name, min = m.min, max = m.max }
        end
    end
    for _, id in ipairs(goal and goal.mobIds or {}) do
        if type(id) == "number" and not seen[id] then
            seen[id] = true
            local r = of and of(id)
            out[#out + 1] = { id = id, name = r and r.name or ("creature " .. id) }
        end
    end
    table.sort(out, function(a, b)
        if (a.min or 0) ~= (b.min or 0) then return (a.min or 0) < (b.min or 0) end
        return tostring(a.name) < tostring(b.name)
    end)
    return out
end

-- Pure: "Friendly", from the game's labels (label(n) -> its word or nil).
local function label(n, get)
    local w = get and get(n)
    return type(w) == "string" and w or ("standing " .. tostring(n))
end
-- Pure: "About 240 more kills to Friendly with Gelkis Clan Centaur (+5 a kill)." standing: { reaction, value,
-- top } (the game's: your standing number, where you are, where the next begins). nil when it can't say.
function RK.ToNext(faction, perKill, standing, labelOf)
    if not (type(perKill) == "number" and perKill > 0 and type(standing) == "table") then return nil end
    local reaction, value, top = standing.reaction, standing.value, standing.top
    if not (type(reaction) == "number" and type(value) == "number" and type(top) == "number") then return nil end
    if reaction >= 8 or top <= value then return nil end
    local kills = math.ceil((top - value) / perKill)
    return string.format("About %d more kill%s to %s with %s (+%d a kill).", kills, kills == 1 and "" or "s",
        label(reaction + 1, labelOf), faction, perKill)
end

RK.UNKNOWN = "Rep per kill: not seen yet. Kill one to learn it."

-- Pure: the lines for a step's tooltip. of(id) -> the creature's record; standingOf(faction); labelOf(n);
-- full: Ctrl held. -> lines, hidden (there's more with Ctrl), or nil when there's nothing to say.
function RK.StepLines(goal, of, standingOf, labelOf, full)
    if type(goal) ~= "table" then return nil end
    local mobs = RK.MobsOf(goal, of)
    if #mobs == 0 then return nil end
    local any, recs = false, {}
    for i, m in ipairs(mobs) do
        recs[i] = of(m.id)
        if recs[i] then any = true end
    end
    if not any and not goal.rep then return nil end
    if not full then return nil, true end
    if not any then return { RK.UNKNOWN } end
    local out = { "Reputation a kill (as the game said it):" }
    local best, texts, unknown = {}, {}, 0
    for i, m in ipairs(mobs) do
        local r = recs[i]
        local lv = ""
        if m.min and m.min > 0 then
            lv = (m.max and m.max > m.min) and string.format(" (%d-%d)", m.min, m.max) or string.format(" (%d)", m.min)
        end
        local text
        if not r then
            text, unknown = "not seen yet", unknown + 1
        elseif r.none then
            text = string.format("none (%d kill%s seen)", r.k, r.k == 1 and "" or "s")
        else
            local bonus
            text, bonus = RK.Amounts(r)
            if bonus then text = text .. " (with a reputation bonus)" end
            texts[#texts + 1] = text
            for faction, f in pairs(r.f) do
                if f.lo > 0 and (not best[faction] or f.lo > best[faction]) then best[faction] = f.lo end
            end
        end
        if i <= RK.LINES then out[#out + 1] = "  " .. tostring(m.name) .. lv .. ": " .. text end
    end
    if #mobs > RK.LINES then out[#out + 1] = string.format("  and %d more", #mobs - RK.LINES) end
    -- (The player's question: do the higher and lower levels give the same?)
    if #texts > 1 then
        local same = true
        for i = 2, #texts do if texts[i] ~= texts[1] then same = false end end
        if same then out[#out + 1] = "Every kind seen gives the same: the lowest level is as good as any." end
    end
    local factions = {}
    for faction in pairs(best) do factions[#factions + 1] = faction end
    table.sort(factions)
    for _, faction in ipairs(factions) do
        local l = RK.ToNext(faction, best[faction], standingOf and standingOf(faction), labelOf)
        if l then out[#out + 1] = l end
    end
    if unknown > 0 then out[#out + 1] = "Kill one of the others to learn theirs." end
    return out
end

-- Pure: the line for a creature's own tooltip. steps: the route's steps it counts for; r: its record.
-- -> lines or nil
function RK.UnitLines(steps, r, standingOf, labelOf, full)
    if type(steps) ~= "table" or #steps == 0 then return nil end
    local repStep = false
    for _, g in ipairs(steps) do if g.rep then repStep = true end end
    if r and not r.none then
        local text, bonus = RK.Amounts(r)
        local out = { "Flow: a kill gives " .. text .. (bonus and " (with a reputation bonus)" or "") }
        if full then
            local factions = {}
            for faction in pairs(r.f) do factions[#factions + 1] = faction end
            table.sort(factions)
            for _, faction in ipairs(factions) do
                local l = RK.ToNext(faction, r.f[faction].lo, standingOf and standingOf(faction), labelOf)
                if l then out[#out + 1] = "  " .. l end
            end
        end
        return out
    end
    if not repStep then return nil end
    if r and r.none then return { string.format("Flow: no reputation from it (%d kill%s seen)", r.k, r.k == 1 and "" or "s") } end
    return { "Flow: " .. RK.UNKNOWN }
end

-- Pure: the route's steps a creature counts for (its NPC number among theirs).
function RK.StepsFor(goals, npcId)
    local out = {}
    if type(npcId) ~= "number" then return out end
    for _, g in ipairs(goals or {}) do
        local hit = false
        for _, id in ipairs(g.mobIds or {}) do if id == npcId then hit = true; break end end
        if not hit then for _, m in ipairs(g.droppers or {}) do if m.id == npcId then hit = true; break end end end
        if hit then out[#out + 1] = g end
    end
    return out
end

-------------------------------------------------------------------------------
-- The game's side
-------------------------------------------------------------------------------

-- Your standing with a faction, as the game reports it: { reaction, value, top } or nil. (Collapsed
-- headers hide their factions: then nil, and no "more kills" line.)
function RK.Standing(faction)
    local S = A.Safe
    local C = C_Reputation
    if C and C.GetNumFactions and C.GetFactionDataByIndex then
        for i = 1, S(C.GetNumFactions()) or 0 do
            local d = C.GetFactionDataByIndex(i)
            if type(d) == "table" and S(d.name) == faction then
                return { reaction = S(d.reaction), value = S(d.currentStanding), top = S(d.nextReactionThreshold) }
            end
        end
        return nil
    end
    if GetNumFactions and GetFactionInfo then
        for i = 1, S(GetNumFactions()) or 0 do
            local name, _, standing, _, top, value = GetFactionInfo(i)
            if S(name) == faction then return { reaction = S(standing), value = S(value), top = S(top) } end
        end
    end
    return nil
end
function RK.Label(n)
    local w = _G["FACTION_STANDING_LABEL" .. tostring(n)]
    return type(w) == "string" and w or nil
end

-- Do you have a reputation bonus the message won't name? The game says whether you know Diplomacy.
function RK.HasBonus()
    local ok, name = pcall(function() return A.SpellInfo and A.SpellInfo("Diplomacy") end)
    return ok and type(name) == "string" or false
end

RK.state = RK.NewState()
local turnedIn = -100
local function busy(now)
    if now - turnedIn <= RK.WINDOW then return true end
    local frames = { QuestFrame, GossipFrame }
    for _, f in ipairs(frames) do
        if f and f.IsShown and f:IsShown() then return true end
    end
    return false
end

-- The creature that just died: the target, when it's a dead creature (nil when the game hides it).
function RK.DeadTarget()
    local S = A.Safe
    if not S(UnitExists("target")) or S(UnitIsPlayer("target")) or not S(UnitIsDead("target")) then return nil end
    local guid = S(UnitGUID("target"))
    local npcId = ns.dropTip and ns.dropTip.NpcId(guid)
    if not npcId then return nil end
    return { guid = guid, npcId = npcId, name = S(UnitName("target")) }
end

local function hear(msg, what)
    table.insert(RK.heard, 1, { t = date("%H:%M:%S"), msg = msg, what = what })
    while #RK.heard > 12 do table.remove(RK.heard) end
end

-- A reputation message: noted, then given to the kill a moment later (QUEST_TURNED_IN may come after it).
function RK.OnMessage(msg)
    msg = A.Safe(msg)
    if type(msg) ~= "string" then return end
    local change = RK.Parse(msg)
    if not change then
        hear(msg, "not read")
        ns:Log("rep", "a reputation message Flow couldn't read: " .. msg)
        return
    end
    local now = GetTime()
    RK.Settle(RK.state, now)
    local dead = RK.DeadTarget() or RK.RecentDead(now)
    if dead then RK.SeeKill(RK.state, store(), dead, now) end
    C_Timer.After(0.3, function()
        local npcId, why = RK.OnChange(RK.state, store(), change, now, busy(GetTime()), RK.HasBonus())
        hear(msg, npcId and ("creature " .. npcId) or why)
        -- (The game's own words, the first few a session, in the diagnostics: what Forever says and
        -- whether Flow tied it to a kill.)
        RK.logged = (RK.logged or 0) + 1
        if RK.logged <= 3 then
            ns:Log("rep", string.format("the game said \"%s\" -> %s", msg, npcId and ("creature " .. npcId) or tostring(why)))
        end
        if npcId then
            local r = store() and store()[npcId]
            local f = r and r.f and r.f[change.faction]
            if f and f.n == 1 then
                ns:Log("rep", string.format("learned: %s (%d) gives %s%d %s a kill", tostring(r.name), npcId,
                    change.amount > 0 and "+" or "", change.amount, change.faction))
            end
        end
    end)
end
-- A kill's experience line: the creature it names, when that's your dead target.
function RK.OnXP(msg)
    local name = RK.KillName(A.Safe(msg))
    if not name then return end
    local now = GetTime()
    local dead = RK.DeadTarget()
    if not (dead and dead.name == name) then dead = RK.RecentDead(now) end
    if dead and dead.name == name then RK.SeeKill(RK.state, store(), dead, now) end
end

ns:On("CHAT_MSG_COMBAT_FACTION_CHANGE", function(msg) RK.OnMessage(msg) end)
ns:On("CHAT_MSG_COMBAT_XP_GAIN", function(msg) RK.OnXP(msg) end)
ns:On("QUEST_TURNED_IN", function() turnedIn = GetTime() end)
-- Your target as it dies, kept a moment: the messages may come after you've moved on to the next one.
-- (Counted as a kill only once something says so: its XP line or a reputation change.)
function RK.RecentDead(now)
    local d = RK.lastDead
    return d and now - d.t <= RK.WINDOW and d.kill or nil
end
ns:On("UNIT_HEALTH", function(unit)
    if unit ~= "target" then return end
    local dead = RK.DeadTarget()
    if dead then RK.lastDead = { kill = dead, t = GetTime() } end
end)

-------------------------------------------------------------------------------
-- Showing it
-------------------------------------------------------------------------------

ns:Register("stepNote", "repKill", { order = 30, lines = function(goal, more)
    return RK.StepLines(goal, RK.Of, RK.Standing, RK.Label, more)
end })

local function unitOf(tt)
    if not tt.GetUnit then return nil end
    local ok, _, unit = pcall(tt.GetUnit, tt)
    unit = ok and A.Safe(unit) or nil
    return type(unit) == "string" and unit or nil
end
function RK.AddTip(tt)
    local unit = unitOf(tt)
    if not unit or A.Safe(UnitIsPlayer(unit)) then return false end
    local npcId = ns.dropTip and ns.dropTip.NpcId(A.Safe(UnitGUID(unit)))
    if not npcId then return false end
    local goals = ns.nav and ns.nav.Goals and ns.nav:Goals() or {}
    local lines = RK.UnitLines(RK.StepsFor(goals, npcId), RK.Of(npcId), RK.Standing, RK.Label,
        IsControlKeyDown and IsControlKeyDown() or false)
    if not lines then return false end
    for i, l in ipairs(lines) do
        if i == 1 then tt:AddLine(l, 1, 0.82, 0.25, true) else tt:AddLine(l, 0.75, 0.75, 0.75, true) end
    end
    tt:Show()
    return true
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt)
        if tt ~= GameTooltip then return end
        pcall(RK.AddTip, tt)
    end)
elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetUnit", function(tt) pcall(RK.AddTip, tt) end)
end

-------------------------------------------------------------------------------
-- /flow rep
-------------------------------------------------------------------------------
function RK.Lines()
    local out, ids = {}, {}
    for id in pairs(store() or {}) do ids[#ids + 1] = id end
    table.sort(ids)
    out[1] = string.format("Reputation a kill: %d creature(s) learned from the game's messages", #ids)
    for _, id in ipairs(ids) do
        local r = RK.Of(id)
        if r then
            local text, bonus = RK.Amounts(r)
            out[#out + 1] = string.format("  %s (%d): %s%s, %d kill(s) seen", tostring(r.name), id,
                r.none and "none" or text, bonus and " (with a reputation bonus)" or "", r.k or 0)
        end
    end
    if #RK.heard > 0 then out[#out + 1] = "  the game's last reputation messages:" end
    for _, h in ipairs(RK.heard) do out[#out + 1] = string.format("    %s %s -> %s", h.t, h.msg, tostring(h.what)) end
    out[#out + 1] = "  share them with every Flow player: /flow places share"
    return out
end
ns.commands.rep = function()
    for i, l in ipairs(RK.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
ns:Register("help", "rep", { order = 62, title = "Reputation a kill", lines = {
    "What each creature's kill gives and costs in reputation, learned from the game's own messages and shared like the other game facts.",
    "On a reputation step's tooltip with Ctrl, and on the creature's own tooltip. /flow rep: what's learned.",
} })
