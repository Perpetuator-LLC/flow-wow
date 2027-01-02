-- API shims so the rotation code runs on both modern (C_Spell / C_SpellBook /
-- C_UnitAuras) and classic-style (GetSpellInfo / UnitBuff) clients.

local _, ns = ...
local A = {}
ns.api = A

local C_Spell, C_SpellBook, C_UnitAuras = C_Spell, C_SpellBook, C_UnitAuras

-- Modern clients (Forever included) can hand addons "secret" values in
-- combat: you can display them but any maths or comparison errors. A.Safe
-- turns a secret into nil so callers treat it as "unknown".
local issecret = issecretvalue
function A.Safe(v)
    -- Ask issecretvalue first: it takes nil, and it's the one thing that's
    -- always allowed on a secret (no comparison before it).
    if issecret and issecret(v) then return nil end
    return v
end

-- (26.51.46) Pure: what shape a map position the game handed back is in (the diagnostics' "api" says it):
-- "a vector (GetXY)", "a plain table (no GetXY)", "nothing" or "something else".
function A.PosShape(p)
    if p == nil then return "nothing" end
    if type(p) ~= "table" then return "something else" end
    if type(p.GetXY) == "function" then return "a vector (GetXY)" end
    if A.Safe(p.x) ~= nil and A.Safe(p.y) ~= nil then return "a plain table (no GetXY)" end
    return "something else"
end
-- The player's map position as the game gives it, for that line (nil: none here).
function A.PlayerMapPos()
    local CM = C_Map
    if not (CM and CM.GetBestMapForUnit and CM.GetPlayerMapPosition) then return nil end
    local okM, map = pcall(CM.GetBestMapForUnit, "player")
    if not (okM and map) then return nil end
    local ok, pos = pcall(CM.GetPlayerMapPosition, map, "player")
    return ok and pos or nil
end

-- Pure: the straight line between two world spots, in yards (26.51.34: one for
-- the 16 files that each had their own `dist`). A file takes it as a local
-- (`local dist = ns.api.Dist`), so a hot loop pays no more than before.
-- DistPt takes two { wx, wy } spots.
local sqrt = math.sqrt
function A.Dist(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    return sqrt(dx * dx + dy * dy)
end
function A.DistPt(a, b)
    local dx, dy = a.wx - b.wx, a.wy - b.wy
    return sqrt(dx * dx + dy * dy)
end

-- Item functions: WoW: Forever moved some of the old globals into C_Item
-- (GetItemCount is gone as a global). One place that finds each wherever
-- this client has it; nil if neither exists. (Before this, Flow counted 0
-- of every item: crafting, lures and putting your weapon back all broke.)
local CI = C_Item or {}
A.ItemCount   = GetItemCount or CI.GetItemCount
A.ItemInfo    = GetItemInfo or CI.GetItemInfo
A.ItemIcon    = GetItemIcon or CI.GetItemIconByID
A.IsUsableItem = IsUsableItem or CI.IsUsableItem
-- What an open vendor sells, item `i` (0.35.535): { id, price, stack, available, extended, purchasable }
-- (available: how many are left of a limited stock; -1 or nil: no limit; 26.53.92: extended: it costs
-- tokens or other items too; purchasable: false when you may not buy it), or
-- nil. On Forever the window is read with C_MerchantFrame.GetItemInfo, which
-- answers a table; the older GetMerchantItemInfo isn't there, so the vendor
-- prices Flow meant to record (SkillPlan.lua) never were.
function A.MerchantItem(i)
    local price, stack, available, extended, purchasable
    local CMF = C_MerchantFrame
    if CMF and CMF.GetItemInfo then
        local ok, info = pcall(CMF.GetItemInfo, i)
        if ok and type(info) == "table" then
            price, stack, available, extended, purchasable = info.price, info.stackCount, info.numAvailable, info.hasExtendedCost, info.isPurchasable
        end
    end
    if price == nil and GetMerchantItemInfo then
        local ok, _, _, p, q, n, may, _, ext = pcall(GetMerchantItemInfo, i)
        if ok then price, stack, available, extended, purchasable = p, q, n, ext, may end
    end
    local id
    if GetMerchantItemID then
        local ok, v = pcall(GetMerchantItemID, i)
        id = ok and tonumber(v) or nil
    end
    if not id and GetMerchantItemLink then
        local ok, link = pcall(GetMerchantItemLink, i)
        id = ok and type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
    end
    price = tonumber(price)
    if not (id and price) then return nil end
    return { id = id, price = price, stack = tonumber(stack) or 1, available = tonumber(available), extended = extended and true or false, purchasable = purchasable }
end
-- How many items the open vendor sells (0 when none is open).
function A.MerchantCount()
    local n = GetMerchantNumItems and select(2, pcall(GetMerchantNumItems))
    return tonumber(n) or 0
end
-- How many you carry (bags; 0 if the client can't say).
function A.Count(id)
    if not (A.ItemCount and id) then return 0 end
    local ok, n = pcall(A.ItemCount, id)
    return ok and tonumber(n) or 0
end
local Safe = A.Safe

-- name, icon, castTimeMs, spellID
function A.SpellInfo(spell)
    if C_Spell and C_Spell.GetSpellInfo then
        local i = C_Spell.GetSpellInfo(spell)
        if i then return i.name, i.iconID, i.castTime or 0, i.spellID end
        return nil
    end
    local name, _, icon, castTime, _, _, id = GetSpellInfo(spell)
    if name then return name, icon, castTime or 0, id end
end

-------------------------------------------------------------------------------
-- (26.53.88) The same thing asked twice in one frame
-------------------------------------------------------------------------------
-- The spell choice asks for your effects, the target's and the cooldowns dozens of times in one look, and the game makes a
-- new table for every answer: most of what Flow threw away in a fight (0.6 MB a second in The Drowned City, 30 Dec), which the
-- game then stops to clear up. Nothing of it changes within a frame but by an event, so an answer is kept until the frame is
-- over or an event says otherwise (these handlers are the first to hear of it: this file loads before all that ask).
local cools = { at = -1, start = {}, dur = {}, hidden = {} }
local function coolsMoved() cools.at = -1 end
for _, ev in ipairs({ "SPELL_UPDATE_COOLDOWN", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_STOP",
    "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
    ns:On(ev, coolsMoved)
end

-- start, duration of the spell's cooldown (including GCD)
function A.CooldownRaw(spell)
    local now = GetTime()
    if cools.at ~= now then
        cools.at = now
        wipe(cools.start)
    elseif spell and cools.start[spell] then
        return cools.start[spell], cools.dur[spell], cools.hidden[spell]
    end
    local start, dur
    if C_Spell and C_Spell.GetSpellCooldown then
        local c = C_Spell.GetSpellCooldown(spell)
        if c then start, dur = c.startTime, c.duration end
    else
        start, dur = GetSpellCooldown(spell)
    end
    local hidden = issecret ~= nil and issecret(start) or false   -- (asked before anything is compared)
    start, dur = Safe(start) or 0, Safe(dur) or 0
    if spell then
        cools.start[spell], cools.dur[spell], cools.hidden[spell] = start, dur, hidden
        if start > 0 and dur > 1.5 then A.ownCools.real[spell] = dur end
    end
    return start, dur, hidden
end

-- (26.53.104) In a fight the game hides cooldowns, and hidden read as "ready": War Stomp was advised 3 seconds after it was
-- cast, for the last seconds of a lost fight (30 Dec). What Flow does know is your own cast, and how long the spell takes
-- to come back: its length as last read out of a fight, or the time between two casts of yours (a talent may shorten it),
-- else the game's own number for it.
A.ownCools = { back = {}, real = {}, at = {} }   -- [spell] = when it's back; its length as read; when you last cast it
A.COOLDOWN_RESETS = { ["Preparation"] = true, ["Cold Snap"] = true, ["Readiness"] = true }   -- (they bring the others back: nothing known then)
function A.NoteOwnCast(spell, base, now)
    local own = A.ownCools
    if A.COOLDOWN_RESETS[spell] then own.back, own.at = {}, {} end
    base, now = type(base) == "number" and base or 0, now or GetTime()
    if type(spell) ~= "string" or base <= 1.5 then return end
    local since = own.at[spell] and now - own.at[spell]
    if since and since > 1.5 and since < math.min(base, own.real[spell] or base) then own.real[spell] = since end   -- (it was back sooner)
    own.at[spell], own.back[spell] = now, now + math.min(base, own.real[spell] or base)
end
function A.OwnCooldown(spell, now) return math.max(0, (A.ownCools.back[spell] or 0) - (now or GetTime())) end
ns:Register("testAside", "own cooldowns", { of = function() return A.ownCools end, empty = { "back", "real", "at" } })
-- (Just out of a fight the game says it again: the length of those still coming back.)
ns:On("PLAYER_REGEN_ENABLED", function()
    for spell, back in pairs(A.ownCools.back) do if back > GetTime() then A.CooldownRaw(spell) end end
end)

-- Effects: read one by one as they're asked for, each once. reads[filter][unit] = { at, n, names, ends, over, refused }
local reads = {}
local function auraMoved(unit)
    for _, byUnit in pairs(reads) do
        if byUnit[unit] then byUnit[unit].at = -1 end
    end
end
local function aurasMoved()
    for _, byUnit in pairs(reads) do
        for _, l in pairs(byUnit) do l.at = -1 end
    end
end
ns:On("UNIT_AURA", auraMoved)
ns:On("UPDATE_MOUSEOVER_UNIT", function() auraMoved("mouseover") end)
for _, ev in ipairs({ "PLAYER_TARGET_CHANGED", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do ns:On(ev, aurasMoved) end
-- Effect i of a unit. -> "on", its name, when it ends (each nil when the game hides it); "over": no more; "refused"
function A.AuraAt(unit, i, filter)
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return "refused" end
    local byUnit = reads[filter]
    if not byUnit then byUnit = {}; reads[filter] = byUnit end
    local l = byUnit[unit]
    if not l then l = { at = -1, names = {}, ends = {} }; byUnit[unit] = l end
    local now = GetTime()
    if l.at ~= now then l.at, l.n, l.over, l.refused = now, 0, false, false end
    while l.n < i and not l.over and not l.refused do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, l.n + 1, filter)
        if not ok then l.refused = true
        elseif not a then l.over = true
        else
            l.n = l.n + 1
            l.names[l.n], l.ends[l.n] = Safe(a.name), Safe(a.expirationTime)
        end
    end
    if i <= l.n then return "on", l.names[i], l.ends[i] end
    return l.over and "over" or "refused"
end

-- Seconds until the spell's own cooldown is up, ignoring the GCD.
function A.Cooldown(spell)
    local start, dur, hidden = A.CooldownRaw(spell)
    if hidden then return A.OwnCooldown(spell) end
    if start == 0 or dur <= 1.5 then return 0 end
    return math.max(0, start + dur - GetTime())
end

-- (0.35.838) Does this spell hurt an enemy? true / false; nil when the game won't say. (The buttons
-- sort your other spells into fight spells and the rest by it: ButtonPlan.lua BP.OtherKind.)
function A.Harmful(spell)
    if type(spell) ~= "string" and type(spell) ~= "number" then return nil end
    if C_Spell and C_Spell.IsSpellHarmful then
        local ok, v = pcall(C_Spell.IsSpellHarmful, spell)
        if ok then
            v = Safe(v)
            if v ~= nil then return v and true or false end
        end
    end
    if IsHarmfulSpell then
        local ok, v = pcall(IsHarmfulSpell, spell)
        if ok then return Safe(v) and true or false end
    end
    return nil
end

-- usable, notEnoughMana
-- Unknown (secret) counts as usable: better to suggest than to go silent.
function A.Usable(spell)
    local usable, noMana
    if C_Spell and C_Spell.IsSpellUsable then
        usable, noMana = C_Spell.IsSpellUsable(spell)
    else
        usable, noMana = IsUsableSpell(spell)
    end
    if usable ~= nil and Safe(usable) == nil then return true, false end
    return usable, Safe(noMana)
end

-- true when in range, or when the spell has no range to check.
function A.InRange(spell, unit)
    local r
    if C_Spell and C_Spell.IsSpellInRange then
        r = C_Spell.IsSpellInRange(spell, unit)
    elseif IsSpellInRange then
        r = IsSpellInRange(spell, unit)
    end
    r = Safe(r)
    if r == nil then return true end
    return r == true or r == 1
end

function A.Description(spell)
    if C_Spell and C_Spell.GetSpellDescription then
        return C_Spell.GetSpellDescription(spell)
    end
    if GetSpellDescription then
        local _, _, _, id = A.SpellInfo(spell)
        if id then return GetSpellDescription(id) end
    end
end

-- Your own buffs from what you cast, for when the game won't let addons read
-- auras (Forever hides them, often in combat: "Auras cannot be accessed when
-- secret"). Seals and blessings are timed; auras last until changed.
-- Righteous Fury 30 min (without it, hidden auras read it as missing and
-- Flow asked for it again after every cast). Druid: Mark of the Wild 30 min,
-- Thorns 10 min.
local DURATION = { ["^Seal of"] = 30, ["^Blessing of"] = 300, [" Aura$"] = math.huge,
                   ["^Righteous Fury$"] = 1800, ["^Mark of the Wild$"] = 1800, ["^Thorns$"] = 600 }
local cast = {}   -- [spell name] = { at, ends }
local function remember(name)
    for pat, d in pairs(DURATION) do
        if name:find(pat) then
            if pat == " Aura$" then for n in pairs(cast) do if n:find(pat) then cast[n] = nil end end end
            local was = cast[name]
            if was then was.was = nil end
            cast[name] = { at = GetTime(), ends = GetTime() + d, was = was }
            return
        end
    end
end
A.RememberCast = remember
-- (26.53.41) It went on somebody else: yours is as it was (BuffCycle.lua knows who a press was for).
function A.CastOnOther(name)
    if cast[name] then cast[name] = cast[name].was end
end
-- (26.53.41) Dying takes your buffs with it. Where the game hides your list, one cast before you died still counted as on
-- you, and wasn't asked for again until its time had run out. (An aura, with no end, may stay.)
function A.ForgetCasts()
    for name, c in pairs(cast) do if c.ends ~= math.huge then cast[name] = nil end end
end
A._castMemory = cast  -- for /flow test

local function fromMemory(match)  -- also A._fromMemory (tests)
    local now = GetTime()
    for name, c in pairs(cast) do
        local hit
        if type(match) == "function" then hit = match(name) else hit = (name == match) end
        if hit and c.ends > now then return true, c.ends - now end
    end
    return false, 0
end
A._fromMemory = fromMemory

-- Finds a helpful aura on unit. match is an exact name or a function(name).
-- Returns found, secondsRemaining (math.huge for no expiry). When the game
-- refuses to show auras, falls back to what you cast (player only).
function A.Buff(unit, match)
    for i = 1, 40 do
        local name, expires
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local how
            how, name, expires = A.AuraAt(unit, i, "HELPFUL")
            if how == "refused" then
                if unit == "player" then return fromMemory(match) end
                return false, 0
            end
            if how == "over" then break end
            if name == nil and unit == "player" then return fromMemory(match) end
        else
            local n, _, _, _, _, e = UnitBuff(unit, i)
            if not n then break end
            name, expires = n, e
        end
        local hit
        if name == nil then hit = false
        elseif type(match) == "function" then hit = match(name) else hit = (name == match) end
        if hit then
            if expires and expires > 0 then return true, expires - GetTime() end
            return true, math.huge
        end
    end
    return false, 0
end

-- Pure: is an aura always on (a form, tracking, an aura)? Only when the game says both its length and its end are 0:
-- one it hides (nil here) or gives a length for isn't called always on.
function A.AlwaysOn(duration, expires) return duration == 0 and expires == 0 end

-- Every helpful aura on unit, for a list (Your Buffs): { { name, icon, at } }, `at` the time it runs out by
-- GetTime(), math.huge for one with no end. nil when the game won't say: a refused read, or any name or
-- time it hides (in a fight), so a caller keeps what it had rather than showing a part as the whole.
-- into: a list of an earlier call to fill again (its rows are used again; no new tables each read).
-- (26.52.1) One read for both kinds: A.Auras(unit, "HELPFUL" | "HARMFUL", into); A.Debuffs is Flow Buffs'
-- debuffs. A harmful row carries harm = true.
-- (26.52.18) A row also carries inst (the aura's ID on the unit) and spell (its spell ID) for its tooltip
-- (AuraTip.lua), each nil when the game doesn't say: that alone never spoils the read.
-- (26.53.247) lasts: how long it lasts in full, nil when the game doesn't say or it has no end (Flow Buffs' order, BuffOrder.lua).
-- A row carries always = true when the game says it has no time to count (A.AlwaysOn), for Flow Buffs' collapsed icons.
function A.Auras(unit, filter, into)
    local harm = filter == "HARMFUL"
    local older = harm and UnitDebuff or UnitBuff
    local out, n = into or {}, 0
    for i = 1, 40 do
        local name, icon, expires, lasts, inst, spell
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, harm and "HARMFUL" or "HELPFUL")
            if not ok then return nil end
            if not a then break end
            name, icon, expires = Safe(a.name), Safe(a.icon), Safe(a.expirationTime)
            lasts, inst, spell = Safe(a.duration), Safe(a.auraInstanceID), Safe(a.spellId)
        elseif older then
            local ok, nm, ic, _, _, d, e, _, _, _, id = pcall(older, unit, i)
            if not ok then return nil end
            if issecret and issecret(nm) then return nil end
            if not nm then break end
            name, icon, expires, lasts, spell = nm, Safe(ic), Safe(e), Safe(d), Safe(id)
        else
            return nil
        end
        if type(name) ~= "string" or type(expires) ~= "number" then return nil end
        n = n + 1
        local row = out[n] or {}
        row.name, row.icon, row.harm = name, icon, harm or nil
        row.inst, row.spell = inst, spell
        row.at = (expires > 0) and expires or math.huge
        row.always = A.AlwaysOn(lasts, expires) or nil
        row.lasts = type(lasts) == "number" and lasts > 0 and lasts or nil
        out[n] = row
    end
    for i = #out, n + 1, -1 do out[i] = nil end
    return out
end
function A.Buffs(unit, into) return A.Auras(unit, "HELPFUL", into) end
function A.Debuffs(unit, into) return A.Auras(unit, "HARMFUL", into) end

-- Set of spell names the player actually knows (active, not future/passive).
function A.KnownSpells()
    local known = {}
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines
        and Enum and Enum.SpellBookSpellBank then
        local bank = Enum.SpellBookSpellBank.Player
        local SPELL = Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
        for t = 1, C_SpellBook.GetNumSpellBookSkillLines() do
            local line = C_SpellBook.GetSpellBookSkillLineInfo(t)
            if line and not line.offSpecID then
                for i = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                    local info = C_SpellBook.GetSpellBookItemInfo(i, bank)
                    if info and info.name and not info.isPassive
                        and (not SPELL or info.itemType == SPELL) then
                        known[info.name] = true
                    end
                end
            end
        end
    else
        local bt = BOOKTYPE_SPELL or "spell"
        for t = 1, GetNumSpellTabs() do
            local _, _, offset, num = GetSpellTabInfo(t)
            for i = offset + 1, offset + num do
                local kind = GetSpellBookItemInfo and GetSpellBookItemInfo(i, bt)
                local name = GetSpellBookItemName(i, bt)
                if name and kind ~= "FUTURESPELL"
                    and not (IsPassiveSpell and IsPassiveSpell(i, bt)) then
                    known[name] = true
                end
            end
        end
    end
    return known
end

-- True while the spell is active/queued (e.g. auto attack switched on).
function A.IsCurrent(spell)
    local r
    if C_Spell and C_Spell.IsCurrentSpell then
        local _, _, _, id = A.SpellInfo(spell)
        if id then r = C_Spell.IsCurrentSpell(id) end
    elseif IsCurrentSpell then
        r = IsCurrentSpell(spell)
    end
    return Safe(r) and true or false
end


-- Auto attack switched on (either name: "Auto Attack" on newer clients,
-- "Attack" on older ones).
function A.Swinging()
    return A.IsCurrent("Auto Attack") or A.IsCurrent("Attack")
end

-- Your health is hidden from add-ons on Forever, but the game's own
-- low-health warning (the red screen flash, about a third of your health or
-- less) is drawn by Blizzard's code, and whether it's showing can be read.
-- true / false, or nil when this client has no such warning (or hides it).
function A.LowHealthWarning()
    local f = _G.LowHealthFrame
    if not f then return nil end
    local ok, shown = pcall(f.IsShown, f)
    shown = ok and Safe(shown)
    if shown == nil then return nil end
    if not shown then return false end
    local okA, alpha = pcall(f.GetAlpha, f)
    alpha = okA and Safe(alpha)
    return alpha == nil or alpha > 0.05
end

-- What's stopping you right now (stunned, feared...): the game's
-- loss-of-control type ("STUN", "FEAR", "CHARM", "ROOT"...), or nil.
function A.LossOfControl()
    local L = C_LossOfControl
    if not (L and L.GetActiveLossOfControlDataCount and L.GetActiveLossOfControlData) then return nil end
    local okN, n = pcall(L.GetActiveLossOfControlDataCount)
    n = okN and Safe(n)
    for i = 1, (n or 0) do
        local okD, d = pcall(L.GetActiveLossOfControlData, i)
        local t = okD and d and Safe(d.locType)
        if t then return t end
    end
end
-- Can this client give addons the combat log? Newer clients (the ones with
-- "secret" values, which includes Forever) treat registering for it as an
-- action only the Blizzard UI may take, and show an "Interface action
-- failed because of an AddOn" error. Default: off on those clients.
-- /flow api combatlog on|off overrides it.
function A.CombatLogAllowed()
    local force = ns.db and ns.db.api and ns.db.api.combatLog
    if force ~= nil then return force end
    if issecretvalue then return false end
    return CombatLogGetCurrentEventInfo ~= nil
end

-- Spells on the stance bar (paladin auras live there on newer clients).
-- Returns { { name, active, index }, ... }.
function A.StanceSpells()
    local out = {}
    if not GetNumShapeshiftForms then return out end
    for i = 1, GetNumShapeshiftForms() or 0 do
        local _, active, _, spellID = GetShapeshiftFormInfo(i)
        local name = spellID and A.SpellInfo(spellID)
        if name then out[#out + 1] = { name = name, active = Safe(active) and true or false, index = i } end
    end
    return out
end

-- Where a profession should be at your level (from the levelling guide):
-- 75 by 10, 125 by 20, 175 by 30, 200 by 35, 225 by 40, 275 by 50, 300 by 60.
function A.ProfessionTarget(level)
    local marks = { { 1, 1 }, { 10, 75 }, { 20, 125 }, { 30, 175 }, { 35, 200 },
                    { 40, 225 }, { 50, 275 }, { 60, 300 } }
    for i = 2, #marks do
        local a, b = marks[i - 1], marks[i]
        if level <= b[1] then
            return math.floor(a[2] + (b[2] - a[2]) * (level - a[1]) / (b[1] - a[1]))
        end
    end
    return 300
end

-- Skill rank and max from the skills window; nil if you don't have it.
-- Your professions: { { name, rank, max, primary } }. Uses the newer
-- profession API where it exists (Forever), else the classic skills window.
-- (Reading only the classic API made Flow miss professions you'd learned.)
-- The professions you have, by name: { ["Mining"] = true } (no weapon skills).
function A.ProfessionSet()
    local set = {}
    for _, p in ipairs(A.Professions()) do
        if p.name and not p.other then set[p.name] = true end
    end
    return set
end

-- Your professions come from more than one place, so that one the game's
-- profession slots leave out is never taken for unlearned (and the route
-- never sent to its trainer to "learn" it). Every source is read, and merged
-- by name. (Written in 0.35.173 on the guess that the slots had missed a
-- druid's Skinning; /flow skills then showed the slots had it all along, at
-- 58 of 75. The merge stays as a safeguard; the trainer trips were fixed in
-- 0.35.174, Trainer.lua TR.ReadTier.)
--   1. slots    the profession slots (GetProfessions)
--   2. lines    every profession line the trade skill API knows, when it has
--               a cap (learned)
--   3. window   the classic skills window, where a client still has it
--   4. spells   the profession's own spell in your spellbook: you have it,
--               even where Flow can't read its skill (rank 0, cap 0, unsure)
-- /flow skills prints what each source says (also in the diagnostics).
A.PROFESSION_NAMES = { "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Herbalism", "Leatherworking",
                       "Mining", "Skinning", "Tailoring", "Cooking", "First Aid", "Fishing" }
local PRIMARY = { Alchemy = true, Blacksmithing = true, Enchanting = true, Engineering = true, Herbalism = true,
                  Leatherworking = true, Mining = true, Skinning = true, Tailoring = true }
-- The spell that shows you have a profession (its own name, unless listed).
local PROFESSION_SPELLS = { Mining = { "Mining", "Smelting", "Find Minerals" },
                            Herbalism = { "Herbalism", "Herb Gathering", "Find Herbs" } }

-- Pure: "Classic Skinning", "Skinning (Kalimdor)" -> "Skinning"; a name
-- that holds none of the professions comes back as it is.
function A.BaseProfession(name)
    if type(name) ~= "string" then return nil end
    for _, n in ipairs(A.PROFESSION_NAMES) do
        if name == n then return n end
    end
    for _, n in ipairs(A.PROFESSION_NAMES) do
        if name:find(n, 1, true) then return n end
    end
    return name
end

-- Pure: merges lists of { name, rank, max, primary, other, unsure } by name.
-- The first to name a profession lists it; a later one that knows its cap
-- fills in the numbers for one that only knew you have it.
function A.MergeProfessions(...)
    local out, at = {}, {}
    for _, list in ipairs({ ... }) do
        for _, p in ipairs(list) do
            local i = p.name and at[p.name]
            if p.name and not i then
                out[#out + 1] = { name = p.name, rank = p.rank or 0, max = p.max or 0, primary = p.primary,
                                  other = p.other, unsure = p.unsure }
                at[p.name] = #out
            elseif i and (out[i].max or 0) == 0 and (p.max or 0) > 0 then
                out[i].rank, out[i].max, out[i].unsure = p.rank or 0, p.max, nil
            end
        end
    end
    return out
end

local function fromSlots()
    local out = {}
    if not (GetProfessions and GetProfessionInfo) then return out end
    local list = { GetProfessions() }
    for i = 1, 6 do
        local idx = list[i]
        if idx then
            -- (mod: what gear, a food or a lure adds, as the game has it; line: the number its window opens by.)
            local name, _, rank, max, _, _, line, mod = GetProfessionInfo(idx)
            if name then
                out[#out + 1] = { name = name, rank = rank or 0, max = max or 0, primary = i <= 2,
                                  line = tonumber(Safe(line)), mod = tonumber(Safe(mod)) }
            end
        end
    end
    return out
end
A.ProfessionSlots = fromSlots   -- (read now, never kept: { name, rank, max, primary, line, mod })

local function fromLines()
    local out = {}
    local T = C_TradeSkillUI
    if not (T and T.GetAllProfessionTradeSkillLines and T.GetProfessionInfoBySkillLineID) then return out end
    local ok, ids = pcall(T.GetAllProfessionTradeSkillLines)
    if not ok or type(ids) ~= "table" then return out end
    for _, id in ipairs(ids) do
        local ok2, info = pcall(T.GetProfessionInfoBySkillLineID, id)
        if ok2 and type(info) == "table" and info.professionName and (info.maxSkillLevel or 0) > 0 then
            local name = A.BaseProfession(info.parentProfessionName or info.professionName)
            out[#out + 1] = { name = name, rank = info.skillLevel or 0, max = info.maxSkillLevel,
                              primary = PRIMARY[name] or false, raw = info.professionName }
        end
    end
    return out
end

local function fromWindow()
    local out = {}
    if not (GetNumSkillLines and GetSkillLineInfo) then return out end
    local section
    for i = 1, GetNumSkillLines() do
        local n, isHeader, _, rank, _, _, maxRank = GetSkillLineInfo(i)
        if isHeader then section = n
        elseif section == "Professions" or section == "Secondary Skills" then
            out[#out + 1] = { name = n, rank = rank or 0, max = maxRank or 0, primary = section == "Professions" }
        elseif n then
            -- Other sections (weapons etc.) aren't professions, but keep
            -- them findable by name for A.Skill.
            out[#out + 1] = { name = n, rank = rank or 0, max = maxRank or 0, other = true }
        end
    end
    return out
end

-- Do you know a spell, by its number? true / false, or nil when this client
-- has no way to ask.
local function knowsSpell(id)
    if not id then return nil end
    for _, fn in ipairs({ C_SpellBook and C_SpellBook.IsSpellKnown or false, IsPlayerSpell or false, IsSpellKnown or false }) do
        if fn then
            local ok, known = pcall(fn, id)
            if ok and known ~= nil then return known and true or false end
        end
    end
    return nil
end

-- Pure: is a profession's spell proof that you have it? Its name has to
-- resolve (the game only resolves the names of spells in your spellbook),
-- and where the game can be asked "do you know this spell", it mustn't say
-- no (so a client that resolved every name wouldn't hand you every
-- profession).
function A.SpellProves(resolves, known)
    return resolves == true and known ~= false
end

local function fromSpells()
    local out = {}
    for _, name in ipairs(A.PROFESSION_NAMES) do
        for _, spell in ipairs(PROFESSION_SPELLS[name] or { name }) do
            local ok, found, _, _, id = pcall(A.SpellInfo, spell)
            local resolves = ok and found ~= nil
            local known = resolves and knowsSpell(id) or nil
            if A.SpellProves(resolves, known) then
                out[#out + 1] = { name = name, rank = 0, max = 0, primary = PRIMARY[name] or false, unsure = true,
                                  spell = spell, id = id, known = known }
                break
            end
        end
    end
    return out
end

-- What each source says, for /flow skills: { { source, list } }.
function A.ProfessionSources()
    return { { "slots", fromSlots() }, { "lines", fromLines() }, { "window", fromWindow() }, { "spells", fromSpells() } }
end

-- Read at most once a second (it's asked for by name from many places), and
-- again when your skills change.
local professions, professionsAt
function A.Professions()
    local now = GetTime and GetTime() or 0
    if professions and professionsAt and now - professionsAt < 1 then return professions end
    professions = A.MergeProfessions(fromSlots(), fromLines(), fromWindow(), fromSpells())
    professionsAt = now
    return professions
end
function A.ForgetProfessions() professions = nil end

-- Rank and cap of a profession (or a weapon skill, where the client lists
-- them); nil when you don't have it. A profession Flow knows you have but
-- can't read the skill of: 0, 0, true.
function A.Skill(name)
    for _, p in ipairs(A.Professions()) do
        if p.name == name then return p.rank, p.max, p.unsure end
    end
end

-- (26.52.118) What an item asks of you: "Requires Blacksmithing (125)", in the game's own words
-- (ITEM_MIN_SKILL, "Requires %s (%d)"). The one pattern: Actions.lua (recipes), LockedBox.lua (keys).
A.MIN_SKILL = "^" .. (ITEM_MIN_SKILL or "Requires %s (%d)"):gsub("[%(%)%.%-%+%[%]%?%*]", "%%%0")
    :gsub("%%s", "(.-)"):gsub("%%d", "(%%d+)") .. "$"
-- Pure: { { name, need } } for every skill these tooltip lines ({ left } or text) ask for. A profession named with no
-- number ("Requires Engineering"): need 1, you must have it.
function A.SkillNeeds(lines)
    local out = {}
    for _, l in ipairs(lines or {}) do
        local text = type(l) == "table" and l.left or l
        if type(text) == "string" then
            text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+$", "")
            local name, need = text:match(A.MIN_SKILL)
            local plain = not name and text:match("^Requires (.+)$")
            for _, n in ipairs(plain and A.PROFESSION_NAMES or {}) do
                if plain == n then name, need = n, 1 end
            end
            if name then out[#out + 1] = { name = name, need = tonumber(need) or 1 } end
        end
    end
    return out
end
-- Pure: the first of those needs you don't meet, or nil: { name, need, have = your skill, 0 without it,
-- unsure = you have it and the game doesn't say how far }. skill(name) -> rank, max, unsure (A.Skill)
function A.SkillShort(needs, skill)
    for _, n in ipairs(needs or {}) do
        local rank, _, unsure = skill(n.name)
        if unsure and n.need > 1 then return { name = n.name, need = n.need, have = 0, unsure = true } end
        if not unsure and (rank or 0) < n.need then return { name = n.name, need = n.need, have = rank or 0 } end
    end
    return nil
end

for _, ev in ipairs({ "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL", "TRADE_SKILL_SHOW", "SPELLS_CHANGED",
                      "PLAYER_ENTERING_WORLD", "TRAINER_CLOSED" }) do
    ns:On(ev, A.ForgetProfessions)
end

-- One line a source: "slots: Herbalism 13/75, Cooking 32/75".
function A.ProfessionLines(sources)
    local out = {}
    for _, s in ipairs(sources) do
        local bits = {}
        for _, p in ipairs(s[2]) do
            if not p.other then
                bits[#bits + 1] = p.unsure and (p.name .. " (you have it; skill not readable here)"
                        .. (p.id and string.format(" [spell %s, known: %s]", tostring(p.id), tostring(p.known)) or ""))
                    or string.format("%s %d/%d%s", p.name, p.rank or 0, p.max or 0,
                        (p.raw and p.raw ~= p.name) and (" [" .. p.raw .. "]") or "")
            end
        end
        out[#out + 1] = s[1] .. ": " .. (#bits > 0 and table.concat(bits, ", ") or "nothing")
    end
    return out
end

ns.commands.skills = function()
    ns:Print("your professions, as each part of the game reports them:")
    for _, line in ipairs(A.ProfessionLines(A.ProfessionSources())) do print("  " .. line) end
    local bits = {}
    for _, p in ipairs(A.Professions()) do
        if not p.other then bits[#bits + 1] = p.unsure and (p.name .. " ?") or string.format("%s %d/%d", p.name, p.rank, p.max) end
    end
    print("  Flow goes by: " .. (#bits > 0 and table.concat(bits, ", ") or "none"))
end

-- World latency in seconds.
function A.Latency()
    local _, _, home, world = GetNetStats()
    local ms = (world and world > 0 and world) or home or 100
    return ms / 1000
end

-- Name of the spell the player is currently casting, if any.
function A.Casting()
    local name, _, _, _, endMs = UnitCastingInfo("player")
    name, endMs = Safe(name), Safe(endMs)
    if name then return name, endMs and ((endMs / 1000) - GetTime()) or 0 end
end

-- Your own debuffs on a target (Moonfire, Rake...): found, seconds left.
-- When the game hides the target's auras, falls back to what you cast on
-- it (A.RememberDebuff): the same target, within the debuff's duration.
local DEBUFF_DURATION = { ["Moonfire"] = 9, ["Rake"] = 9, ["Rip"] = 12,
                          ["Demoralizing Roar"] = 30, ["Faerie Fire"] = 40, ["Insect Swarm"] = 12,
                          -- (0.35.983) The other classes' (first guesses, the shortest rank's: only used when the game hides
                          -- the target's effects; too short only means the ring comes back a little early.)
                          ["Corruption"] = 12, ["Curse of Agony"] = 24, ["Immolate"] = 15, ["Siphon Life"] = 30,
                          ["Curse of Weakness"] = 120, ["Shadow Word: Pain"] = 18, ["Devouring Plague"] = 24,
                          ["Serpent Sting"] = 15, ["Hunter's Mark"] = 120, ["Flame Shock"] = 12, ["Rend"] = 9 }
-- How long a debuff of yours lasts, or nil: not a spell Flow knows to leave one.
function A.DebuffLasts(name) return DEBUFF_DURATION[name] end
local debuffs = {}   -- [spell] = { guid, ends }
function A.RememberDebuff(name, guid, now)
    local d = DEBUFF_DURATION[name]
    if not d then return end
    now = now or GetTime()
    debuffs[name] = { guid = guid, ends = now + d }
end
function A.DebuffFromMemory(name, guid, now)
    local e = debuffs[name]
    now = now or GetTime()
    if not (e and e.ends > now) then return false, 0 end
    if e.guid and guid and e.guid ~= guid then return false, 0 end   -- a different mob
    return true, e.ends - now
end
A._debuffMemory = debuffs  -- (tests)
-- (26.53.84) Another target, and the game won't say which one: what Flow remembers is about the last one, so it goes. In a
-- dungeon the game hides the target's effects and its ID, and without an ID the memory above fits any enemy: Faerie Fire on
-- one that died 3 s later counted as on the next three, for its whole 40 s, and Rake for 9 (The Drowned City, 30 Dec).
-- With both IDs known it stays: turn back to the first and its Rake still counts. A roar lands on all of them round you.
local ROUND_YOU = { ["Demoralizing Roar"] = true }
function A.ForgetLastTarget(guid)
    for name, e in pairs(debuffs) do
        if not (e.guid and guid) and not ROUND_YOU[name] then debuffs[name] = nil end
    end
end
ns:On("PLAYER_TARGET_CHANGED", function() A.ForgetLastTarget(Safe(UnitGUID("target"))) end)

function A.Debuff(unit, name)
    local guid = Safe(UnitGUID(unit))
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local how, n, expires = A.AuraAt(unit, i, "HARMFUL|PLAYER")
            if how == "refused" then return A.DebuffFromMemory(name, guid) end
            if how == "over" then return false, 0 end
            if n == nil then return A.DebuffFromMemory(name, guid) end
            if n == name then
                if expires and expires > 0 then return true, expires - GetTime() end
                return true, math.huge
            end
        end
        return false, 0
    end
    if UnitDebuff then
        for i = 1, 40 do
            local n, _, _, _, _, e, caster = UnitDebuff(unit, i)
            if not n then break end
            if n == name and (caster == nil or caster == "player") then
                return true, (e and e > 0) and (e - GetTime()) or math.huge
            end
        end
        return false, 0
    end
    return A.DebuffFromMemory(name, guid)
end

-- Combo points on your target (Cat Form), 0 if hidden.
function A.ComboPoints()
    local n
    if GetComboPoints then n = Safe(GetComboPoints("player", "target")) end
    if not n and UnitPower and Enum and Enum.PowerType and Enum.PowerType.ComboPoints then
        n = Safe(UnitPower("player", Enum.PowerType.ComboPoints))
    end
    return tonumber(n) or 0
end

-- The shapeshift form you're in (its spell name), or nil.
-- (26.53.88) Asked by nearly every rule of a druid's, so it makes nothing: a spell's name by its ID doesn't change.
local formName = {}
function A.Form()
    if not GetNumShapeshiftForms then return nil end
    for i = 1, GetNumShapeshiftForms() or 0 do
        local _, active, _, id = GetShapeshiftFormInfo(i)
        if id and Safe(active) then
            local name = formName[id]
            if not name then name = A.SpellInfo(id); formName[id] = name end
            if name then return name end
        end
    end
end

-- Minimap tracking (Find Minerals, Find Fish, Track Beasts...), as the client
-- lists it. Newer clients' C_Minimap.GetTrackingInfo(i) returns one table
-- ({ name, active, type }), older ones name, texture, active, category.
-- town = the town kinds (Flight Master, Repair, Mailbox): no spell you cast,
-- and on by themselves on clients that have them, so they aren't tracking
-- you chose. Only a kind the client names as one is counted out; anything
-- it doesn't name counts as yours (Flow then leaves it alone).
local TOWN = { townsfolk = true, other = true }
-- Pure: one entry from what GetTrackingInfo(i) returned, or nil.
-- active: true/false, nil when the game hides it.
function A.TrackingEntry(a, _, c, cat)
    local name, raw, kind
    if type(a) == "table" then name, raw, kind = Safe(a.name), a.active, Safe(a.type)
    else name, raw, kind = Safe(a), c, Safe(cat) end
    if type(name) ~= "string" then return nil end
    local active
    if not (issecret and issecret(raw)) then active = raw and true or false end
    return { name = name, active = active, town = TOWN[kind] == true }
end
-- Pure: the list from a count and a reader (C_Minimap's two functions, or a
-- test's). nil = can't tell (no reader, it errored, or it lists nothing).
function A.ReadTracking(num, info)
    if type(num) ~= "function" or type(info) ~= "function" then return nil end
    local ok, n = pcall(num)
    n = ok and tonumber(Safe(n)) or 0
    if n <= 0 then return nil end
    local list = {}
    for i = 1, n do
        local okI, a, b, c, d = pcall(info, i)
        if not okI then return nil end
        list[#list + 1] = A.TrackingEntry(a, b, c, d)
    end
    return list
end
-- The list now, read at most twice a second (the Flow key asks ten times a
-- second, and each read builds a table per entry on newer clients), and
-- again as soon as the game says tracking changed.
local trackList, trackAt = nil, -1
function A.Tracking(now)
    now = now or GetTime()
    if now - trackAt >= 0.5 or now < trackAt then
        local M = C_Minimap
        trackList, trackAt = A.ReadTracking(M and M.GetNumTrackingTypes, M and M.GetTrackingInfo), now
    end
    return trackList
end
function A.ForgetTracking() trackAt = -1 end
ns:On("MINIMAP_UPDATE_TRACKING", A.ForgetTracking)
-- The one-at-a-time clients' tracking icon: the icon, nil when nothing is
-- tracked, false when this client can't say (no such function, or hidden).
function A.TrackingTexture()
    if type(GetTrackingTexture) ~= "function" then return false end
    local ok, tex = pcall(GetTrackingTexture)
    if not ok or (issecret and issecret(tex)) then return false end
    return tex
end

ns:On("PLAYER_DEAD", A.ForgetCasts)
-- Feeds A.Buff's and A.Debuff's fallbacks: your successful casts.
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local id = A.Safe(spellID)
    local name = id and A.SpellInfo(id)
    if type(name) == "string" then
        A.RememberCast(name)
        A.RememberDebuff(name, Safe(UnitGUID("target")))
        local ok, ms = pcall(GetSpellBaseCooldown or function() end, id)
        ms = ok and Safe(ms)
        if type(ms) == "number" then A.NoteOwnCast(name, ms / 1000) end
    end
end)

-- (0.35.565) A heal's unit "auto": no unit on the secure button, so the game decides
-- at the press: a friendly player you have targeted, else you (with "Heals land on you
-- with no target", Flow's setup suggestion). Every place that writes a button's unit
-- goes through this. ("I would really prefer that it just self-heal unless you have a
-- target. And then if you have a target, then it heals them for all of the heals.")
function ns.SecureUnit(u)
    if u == "auto" then return nil end
    return u
end
-- (0.35.875) The unit for a click with the mouse on one of a button's small icons. "Clicking one of the
-- smaller buttons to heal didn't cast on me": the icons beside buttons 1 and 2 wrote "auto" itself as the
-- unit, a name the game doesn't know, so the heal went nowhere; and with hover on, the mouse is over the
-- icon, so "mouseover" is nobody. Both become the game's own choice: a friendly player you target, else
-- you (or you, when the game is set not to put a heal on you by itself). autoSelf: that game setting
-- (nil: read it).
function ns.ClickUnit(u, autoSelf)
    if u == "auto" or u == "mouseover" then
        if autoSelf == nil then
            local J = ns.buttons
            autoSelf = not (J and J.AutoSelfCast) or J.AutoSelfCast()
        end
        return (not autoSelf) and "player" or nil
    end
    return u
end
