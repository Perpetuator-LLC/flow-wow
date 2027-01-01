-------------------------------------------------------------------------------
-- Flow - Rotation/PotionNow.lua
-- (26.53.104) The healthstone and the potion you carry: when they come before every other advice, and what a death says
-- of the ones you still had.
--
-- 30 Dec 2026, Kurzen compound: a druid in Cat Form died with 4 Superior Healing Potions. Three enemies were on them, so
-- the advice for several (E:Overwhelmed) had the icon: Regrowth, then Healing Touch, 3 seconds each, and only then the
-- potion; 2 seconds later War Stomp took the icon back though it had been cast 3 seconds before. The low-health warning
-- came 7 seconds before the end, the potion was up for 2 of them, and the verdict was "Nothing stands out".
--
-- The rule, for every class (PN.Why). A potion or healthstone goes off at once, can't be cut off and keeps your form, so
-- it comes first
--   "low":     the moment the game's low-health warning is on (about a third of your health), and stays;
--   "several": alone with E.OVERWHELMED or more on you, badly hurt by Flow's estimate, and a heal has been on the icon
--              longer than E.OW_PATIENCE seconds since your last one. One you don't drink steps aside as other advice does.
-- From this player's own combat logs (4,263 fights of 5 s or more, 51 logs, 5 Nov to 30 Dec), alone:
--   low with 1 on you: 400 fights, 29 died;  with 2: 137, 41 died;  with 3 or more: 55, 31 died.
--   The two rules with 3 or more on you: 62 fights, 31 died, 5 lived with a potion, 26 lived without. Of those 26, 22 got
--   below a third anyway and 16 below a fifth: about 4 potions in two months that weren't needed. The rule spoke up 8.5 s
--   before death (half the deaths: less), and the old order gave 6 of those to two heals.
--   In a group the "several" rule would have come up in 116 fights and 91 of them never got low (a healer is there): so
--   it's for when you're alone; the warning counts in a group too.
--
-- In a fight the game hides cooldowns, an item's too: what you drank is remembered here (PN.Cooling), or the potion would
-- be asked for again for as long as you're low. (Your spells' the same way: Compat.lua A.Cooldown.)
-------------------------------------------------------------------------------
local _, ns = ...
local A, E = ns.api, ns.rotation

local PN = {}
ns.potionNow = PN

PN.COOLDOWN = 120                                 -- a potion's and a healthstone's, each their own
PN.WORTH = 15                                     -- what one takes off Flow's estimate (E.HEAL_VALUE: as much as a big heal)
PN.TURN = "your healthstone or potion"            -- its name among the advice that takes turns (E.TakeTurn)
PN.drank = {}                                     -- [kind] = when you last did
PN.shown = 0                                      -- seconds a heal has been on the icon since your last one, this fight
PN.seen = { named = 0, hidden = 0, none = 0, refused = 0, names = {} }

-- Pure: why it comes first now. s: { inCombat, low, several (that many on you), alone, badly, shown, healing }
function PN.Why(s)
    if not s.inCombat then return nil end
    if s.low then return "low" end
    if s.several and s.alone and s.badly and not s.healing and E.OutOfPatience(s.shown) then return "several" end
    return nil
end
-- The same from the engine's look at the fight.
function PN.WhyNow(ctx)
    local low = ctx.lowHealth == true or ((ctx.maxHp or 0) > 0 and (ctx.hpPct or 1) <= E.EMERGENCY_PCT)
    if low or not ctx.inCombat then return PN.Why({ inCombat = ctx.inCombat, low = low }) end
    if not E.OutOfPatience(PN.shown) then return nil end   -- (nothing else to ask, most of a fight)
    return PN.Why({ inCombat = true, alone = not ctx.inGroup, shown = PN.shown, badly = E.Critical(ctx),
        several = E.IsOverwhelmed(true, ctx.attackers, nil, E.OverwhelmedOn()),
        healing = ctx.casting ~= nil and E.IsHeal({ spell = ctx.casting, kind = "emergency" }, E:Definition()) })
end

-- What's on the icon, each time it's chosen (E:Evaluate): the time a heal is.
function PN.NoteShown(s, ctx, now)
    local was = PN.at
    PN.at = nil
    if not (ctx and ctx.inCombat) then PN.shown = 0 return end
    if not (s and s.kind == "heal" and s.spell) then return end
    if was and now - was <= E.OW_GAP then PN.shown = PN.shown + (now - was) end
    PN.at = now
end
function PN.Healed() PN.shown = 0 end   -- (you cast one, or drank)

function PN.Cooling(kind, now)
    local at = PN.drank[kind]
    return at ~= nil and (now or GetTime()) - at < PN.COOLDOWN
end
-- other: a potion that doesn't heal (mana): all potions share one cooldown.
function PN.Drank(kind, now, other)
    PN.drank[kind] = now or GetTime()
    if other then return end
    PN.Healed()
    local before = E.hurt
    E.hurt = math.max(0, E.hurt - PN.WORTH)
    ns:Log("heal", string.format("%s used: hurt %.0f -> %.0f", kind, before, E.hurt))
    E.NoteUsed(kind)
end

-- Which of yours is this the spell of? (Asked as it's sent: the last one of a stack is gone from your bags once it went off.)
local sent = {}
function PN.SpellOf(id)
    local f = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not f then return nil end
    local ok, _, spell = pcall(f, id)
    return ok and spell or nil
end
function PN.OnSent(unit, _, _, spellID)
    if unit ~= "player" then return end
    local id = A.Safe(spellID)
    sent.id, sent.kind, sent.other = nil, nil, nil
    if not id then return end
    for _, it in ipairs(ns.buffItems.HealItems()) do
        if (it.kind == "healthstone" or it.kind == "potion") and PN.SpellOf(it.id) == id then sent.id, sent.kind = id, it.kind return end
    end
    for name, item in pairs(ns.buffItems.BagByName()) do
        if type(name) == "string" and name:find("Potion", 1, true) and PN.SpellOf(item) == id then sent.id, sent.kind, sent.other = id, "potion", true return end
    end
end
function PN.OnWent(unit, _, spellID)
    if unit ~= "player" or not sent.id or A.Safe(spellID) ~= sent.id then return end
    local kind, other = sent.kind, sent.other
    sent.id, sent.kind, sent.other = nil, nil, nil
    PN.Drank(kind, nil, other)
end
ns:On("UNIT_SPELLCAST_SENT", PN.OnSent)
ns:On("UNIT_SPELLCAST_SUCCEEDED", PN.OnWent)
ns:On("PLAYER_REGEN_DISABLED", function() PN.shown, PN.at = 0, nil end)

-------------------------------------------------------------------------------
-- What you could still have used (the death's verdict: Engine.lua E.DeathFindings)
-------------------------------------------------------------------------------
PN.READY_SECS = 2   -- there and usable at least this long while you were in trouble: else there was no time for it

-- The press of an item or a spell of yours, in words, or nil: it's on none.
function PN.PressOf(id)
    local item = id:match("^item:(%d+)$")
    local press = ns.emergencyHeals.PressOf(id)
    if press then return press end
    local K, C = ns.careKeys, ns.cast
    if item and K and K.Holds and K.Holds(id) and K.PressFor then return K.PressFor({ item = id }, true) end
    if item and C and C.EmergencyItem and C:EmergencyItem() == id then
        local first = C.Keys and C:Keys()[1]
        local alt = first and C.ItemKeyFor and C.ItemKeyFor(first)
        return alt and ns.keyNames.Short(alt) or nil
    end
    return item and ns.ItemOnBar and ns.ItemOnBar(item) and "it's on your bar" or nil
end
-- What's there and usable right now: { { kind, name, count, id } }. hit: an enemy is hitting you (a bandage stops then).
function PN.Ready(hit)
    local BI, EH, out = ns.buffItems, ns.emergencyHeals, {}
    local function usable(id, kind) return BI.ItemReady(id) and not PN.Cooling(kind) end
    if ns.db.rotation.emergencyItems ~= false then
        for _, kind in ipairs(EH.ITEMS) do
            local it = (kind ~= "bandage" or not (hit or BI.Bandaged())) and BI.PickKind(BI.HealItems(), kind, false, usable) or nil
            if it then out[#out + 1] = { kind = kind, name = it.name, count = A.Count(it.id), id = "item:" .. it.id } end
        end
    end
    local own = EH.InForm(A.Form())
    if own and E:Ready(own) then out[#out + 1] = { kind = own, name = own, id = own } end
    for _, spell in ipairs(EH.ClassSpells()) do
        if E:Ready(spell) then out[#out + 1] = { kind = spell, name = spell, id = spell } end
    end
    return out
end
-- One look, while you're in trouble. could: { [kind] = { secs, name, count, press } }, kept by the death's record.
function PN.Look(could, dt, hit)
    for _, r in ipairs(PN.Ready(hit)) do
        local c = could[r.kind] or { secs = 0 }
        could[r.kind] = c
        c.secs, c.name, c.count, c.press = c.secs + dt, r.name, r.count, PN.PressOf(r.id)
    end
end
-- Pure: "4 Superior Healing Potions", "a Major Healthstone". (Only an English name takes an s.)
function PN.CountWords(name, count)
    count = tonumber(count) or 1
    if count <= 1 then return "a " .. name end
    if name:find("Potion$") or name:find("Bandage$") or name:find("[Ss]tone$") then return count .. " " .. name .. "s" end
    return count .. " x " .. name
end
-- Pure: a sentence for the first one you had and didn't use, or nil. used: { [kind] = true }; order: the kinds, best first.
function PN.Unused(could, used, order)
    for _, kind in ipairs(order) do
        local c = could and could[kind]
        if c and c.secs >= PN.READY_SECS and not (used and used[kind]) then
            local press = c.press and (": " .. c.press .. ".") or ", and it was on none of your presses."
            if not c.count then return c.name .. " was ready and you didn't cast it" .. press end
            return string.format("You had %s and %s%s", PN.CountWords(c.name, c.count),
                kind == "potion" and (c.count > 1 and "drank none" or "didn't drink it") or (c.count > 1 and "used none" or "didn't use it"), press)
        end
    end
    return nil
end
-- The order for the sentence: items first (they keep your form and go off at once), then your spells.
function PN.Order(could)
    local out, rest = { "healthstone", "potion" }, {}
    for kind in pairs(could or {}) do if kind ~= "healthstone" and kind ~= "potion" and kind ~= "bandage" then rest[#rest + 1] = kind end end
    table.sort(rest)
    for _, kind in ipairs(rest) do out[#out + 1] = kind end
    out[#out + 1] = "bandage"
    return out
end

-------------------------------------------------------------------------------
-- Can an enemy's own effects be read in a fight? (Not known yet: asked once a second, out in the world only)
-------------------------------------------------------------------------------
-- The same enemies wear "Violent Shield Effect" (3260) in turns of 8 s: whoever hits one loses 85 health a hit. It took
-- 1,360 of that druid's health, over half a full bar. If the game names it, Flow can say so on the icon; till then it doesn't guess.
function PN.LookAtEnemy()
    if not UnitAffectingCombat("player") or not (UnitExists("target") and UnitCanAttack("player", "target")) or ns.inside.Where() then return end
    local s = PN.seen
    for i = 1, 3 do
        local how, name = A.AuraAt("target", i, "HELPFUL")
        if how ~= "on" then
            if i == 1 then local k = how == "over" and "none" or "refused"; s[k] = s[k] + 1 end
            return
        end
        if name == nil then s.hidden = s.hidden + 1 return end
        s.named = s.named + 1
        s.names[name] = (s.names[name] or 0) + 1
    end
end
ns.perf.NewTicker(1, function() if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then PN.LookAtEnemy() end end)

function PN.Lines()
    local s, names = PN.seen, {}
    for name, n in pairs(s.names) do names[#names + 1] = name .. " x" .. n end
    table.sort(names)
    local out = { string.format("  first of all advice: at the low-health warning; alone with %d or more on you, badly hurt and a heal shown over %d s (now %.1f s)",
        E.OVERWHELMED, E.OW_PATIENCE, PN.shown) }
    for _, kind in ipairs({ "healthstone", "potion" }) do
        if PN.drank[kind] then out[#out + 1] = string.format("  %s used %.0f s ago", kind, GetTime() - PN.drank[kind]) end
    end
    out[#out + 1] = string.format("  an enemy's own effects in a fight, out in the world: named %d, hidden %d, none on it %d, refused %d%s", s.named, s.hidden, s.none, s.refused,
        #names > 0 and (" (" .. table.concat(names, ", ") .. ")") or "")
    return out
end

ns:Register("testAside", "potion now", { of = function() return PN end, none = { "at" }, empty = { "drank" }, keep = { "shown", "seen" } })
