-- Rotation engine: each tick, work out the single best thing to press.
--
-- 1. Self-preservation: should I heal myself right now?
--    - "efficient" heal: by the time the cast lands, I'll be missing at least
--      as much health as the heal restores (crits ignored), so nothing is wasted.
--    - "emergency" heal: at the current incoming damage I die before I could
--      safely act later, and the mob won't die first.
-- 2. Otherwise the class priority list (buffs, then damage).
--
-- This only SUGGESTS. WoW doesn't allow addons to cast for you; you press the key.

local _, ns = ...
local A, T = ns.api, ns.tracker
local E = {}
ns.rotation = E

-- In an inn or city (resting)? One place to ask, so tests can stand in for
-- it on E: never on the game's own IsResting (that taints it).
function E.Resting() return IsResting and IsResting() and true or false end

-- Pure: one rule list from several, in order (a rotation's priority from its parts). 26.51.40: one for the
-- Druid, Paladin and other classes' rotations, which each had a copy.
function E.JoinRules(...)
    local out = {}
    for _, list in ipairs({ ... }) do
        for _, rule in ipairs(list) do out[#out + 1] = rule end
    end
    return out
end

-- (26.52.113) A buff you keep up, in two halves, so that "it's off" and "the key may offer it now" are two answers:
--   rule.missing(ctx) -> it's off you, or about to run out
--   rule.held(ctx)    -> why the key doesn't offer it this moment, in words (hidden, on the move, a fight), or nil
-- They were one `when`: prowling between pulls, a druid had Mark of the Wild and Thorns both off and nothing said so
-- ("there's no indicator. It used to pop up and say, hey, cast this because your buff's down"). The key still goes by
-- `when`; the diagnostics say what's missing by `missing`, whatever holds the key (BuffWatch.lua).
function E.KeepRule(rule)
    rule.kind = "buff"
    rule.when = function(c)
        if rule.held and rule.held(c) then return false end
        return rule.missing(c) and true or false
    end
    return rule
end
-- The `held` of every buff you keep up, whatever your class (26.53.4: BuffCycle.lua BC.Held; it was a fight only here, and
-- a rule of the druid's own that kept Thorns off the key in every form but Cat and Bear).
function E.HeldInFight(c) return ns.buffCycle.HeldNow(c) end

local known = {}
local GCD = 1.5
local REACTION = 1.0  -- seconds we allow you to notice and press the key

-- The rotation definition for your class, registered with
-- ns:Register("rotation", CLASS_TOKEN, def). See docs/ARCHITECTURE.md.
function E:Definition()
    local _, class = UnitClass("player")
    return E.InUse(ns:Get("rotation", class))
end

-- (0.35.897, review of pull request 57) A rotation written from general knowledge and never
-- run in the game (def.untested: Classes/Others/Rotations.lua) is used only once you turn it on
-- (Flow HUD, Key rules): until then your class has no rotation, as before. Stable over
-- flaky: a key that casts a wrong first guess is worse than a key you know is empty.
E.UNTESTED = "not checked in game yet"
E.FIRST_GUESS_LABEL = "A first rotation for your class (" .. E.UNTESTED .. ")"
function E.FirstGuessOn()
    return ns.db and ns.db.rotation and ns.db.rotation.firstGuess == true or false
end
-- Pure but for the setting: the rotation if Flow may use it, else nil.
function E.InUse(def, on)
    if type(def) ~= "table" then return nil end
    if def.untested then
        if on == nil then on = E.FirstGuessOn() end
        if not on then return nil end
    end
    return def
end

function E:KnownSpells() return known end

function E:RefreshSpells()
    known = A.KnownSpells()
    T:ResetTooltipCache()
end

function E:Knows(spell) return known[spell] == true end
function E:KnownCount()
    local n = 0
    for _ in pairs(known) do n = n + 1 end
    return n
end

-- Ready = known, usable (mana/resources/conditions), off cooldown, in range.
function E:Ready(spell, unit)
    if not known[spell] then return false end
    local usable = A.Usable(spell)
    if not usable then return false end
    if A.Cooldown(spell) > A.Latency() then return false end
    if unit and not A.InRange(spell, unit) then return false end
    return true
end

local function hostileTarget()
    return UnitExists("target") and UnitCanAttack("player", "target")
        and not UnitIsDead("target")
end

-- Snapshot of the situation that class rules can read.
function E:Context()
    -- Health can be hidden from addons in combat; then heal advice is skipped
    -- (maxHp = 0) but damage and buff suggestions still work.
    -- If either value is hidden, health is UNKNOWN: report maxHp = 0 so no
    -- heal is suggested. (Treating hidden health as 0 made Flow think you
    -- were dying at full health.)
    local hp = A.Safe(UnitHealth("player"))
    local maxHp = A.Safe(UnitHealthMax("player"))
    if not hp or not maxHp or maxHp <= 0 then hp, maxHp = 0, 0 end
    local ok, dtps = pcall(T.DTPS, T)
    if not ok then dtps = 0 end
    local okT, ttd = pcall(T.TargetTTD, T)
    -- (How many enemies are on you: the fight's kind goes by it, and so does E:Overwhelmed.)
    local okI, info = pcall(function() return ns.fight and ns.fight:Info() or nil end)
    if not okI then info = nil end
    local hostile, inCombat, near = hostileTarget(), UnitAffectingCombat("player"), nil
    if hostile and not inCombat then near = ns.buffCycle.EnemyNear() end   -- (26.53.4: true, false, nil = not said)
    return {
        attackers = info and tonumber(info.attackers) or 0,
        onYou = info and tonumber(info.onYou) or nil,   -- (26.53.84: those of them that are on you, GroupFight.lua)
        inGroup = info and info.inGroup and true or false,
        hp = hp,
        maxHp = maxHp,
        hpPct = maxHp > 0 and hp / maxHp or 1,
        dtps = dtps,
        selfTTD = dtps > 0 and hp / dtps or math.huge,
        targetTTD = okT and ttd or math.huge,
        latency = A.Latency(),
        inCombat = inCombat,
        hostile = hostile,
        near = near,
        casting = A.Casting(),
        fightType = ns.fight and ns.fight:Classify(info) or "normal",
        role = ns.FightRole and ns:FightRole() or "dps",
        lowHealth = A.LowHealthWarning(),   -- the game's red low-health warning is on
        loc = A.LossOfControl(),            -- "STUN", "FEAR"... when something holds you
        -- (26.53.30) You tank, and this healer of your group has you (nil: heal yourself as ever). TankHeal.lua.
        healer = inCombat and ns.tankHeal and ns.tankHeal.Healer(self:Definition()) or nil,
        engine = self,
    }
end

-------------------------------------------------------------------------------
-- Heal decision
-------------------------------------------------------------------------------

-- Returns suggestion table or nil.
function E:HealDecision(ctx, heals)
    local cfg = ns.db.rotation
    if ctx.maxHp <= 0 or UnitIsDeadOrGhost("player") then return nil end

    -- Already casting a heal: let it land before suggesting another.
    if ctx.casting then
        for _, h in ipairs(heals) do
            if h == ctx.casting then return nil end
        end
    end

    local bestEfficient, bestEfficientAmt, fastest, fastestLand
    for _, spell in ipairs(heals) do
        if self:Ready(spell) then
            local amount = T:HealAmount(spell)
            local _, _, castMs = A.SpellInfo(spell)
            -- Time until the heal actually lands: cast + network round trip.
            local land = (castMs or 0) / 1000 + ctx.latency
            if amount and amount > 0 then
                local deficitAtLand = ctx.maxHp - (ctx.hp - ctx.dtps * land)
                if deficitAtLand >= amount * (1 - cfg.overheal) then
                    -- Prefer the biggest heal that still fits fully.
                    if not bestEfficientAmt or amount > bestEfficientAmt then
                        bestEfficient, bestEfficientAmt = spell, amount
                    end
                end
            end
            if not fastestLand or land < fastestLand then
                fastest, fastestLand = spell, land
            end
        end
    end
    if not fastest then return nil end

    -- Emergency: we'd die before we could finish this heal plus one more
    -- global cooldown of reaction time, unless the mob dies first.
    if ctx.inCombat then
        local danger = ctx.dtps > 0 and ctx.selfTTD < fastestLand + GCD + REACTION
        local mobDiesFirst = ctx.hostile and ctx.targetTTD + 0.5 < ctx.selfTTD
        -- Below the panic line always heal, even if incoming damage reads as 0.
        if (danger and not mobDiesFirst) or ctx.hpPct < cfg.panicPct then
            return { spell = fastest, kind = "emergency",
                     reason = ctx.selfTTD < math.huge
                         and string.format("Emergency: %.1fs to live", ctx.selfTTD)
                         or "Emergency: health very low" }
        end
    end

    if bestEfficient then
        -- In combat, don't stop to top up if the mob is about to die anyway
        -- and we're not under pressure: heal after (or let regen do it).
        if ctx.inCombat and ctx.hostile and ctx.targetTTD < ctx.selfTTD
            and ctx.targetTTD < 3 then
            return nil
        end
        return { spell = bestEfficient, kind = "heal",
                 reason = string.format("Heal: no overheal (%d)", bestEfficientAmt) }
    end
    return nil
end

-------------------------------------------------------------------------------
-- Main evaluation
-------------------------------------------------------------------------------

-- A rotation can give a different priority list per fight type
-- (def.priorities.boss, .elite, .aoe, ...), falling back to def.priority.
local function priorityFor(def, ctx)
    return (def.priorities and def.priorities[ctx.fightType]) or def.priority or {}
end

-- (26.53.30) A heal your group's healer is there for, while you tank (TankHeal.lua): noted once a fight, and not suggested.
local function heldBack(ctx, rule)
    if not (ctx.healer and rule.kind == "heal" and ns.tankHeal.Holds(rule.spell, rule.shift)) then return false end
    ns.tankHeal.Note(ctx, rule.spell)
    return true
end

local function ruleReady(self, rule, ctx)
    -- No buff nagging in inns and cities (resting): you rebuff on the way out.
    if rule.kind == "buff" and not ctx.inCombat and E.Resting() then return false end
    if not self:Knows(rule.spell) then return false end
    if rule.when then
        -- One failing check (e.g. a buff the game hides in combat) skips that
        -- rule only, instead of stopping every suggestion.
        local ok, w = pcall(rule.when, ctx)
        if not ok then self.lastError, self.lastErrorAt = tostring(w), GetTime() return false end
        if not w then return false end
    end
    return self:Ready(rule.spell, rule.target and "target" or nil) and not heldBack(ctx, rule)
end

local function suggest(rule, ctx, note)
    return { spell = rule.spell, kind = rule.kind or "damage",
             reason = (rule.reason or rule.spell) .. (note or ""),
             keepUp = rule.missing and true or nil,   -- (26.53.41: a buff of yours you keep up: before the rest, BP.BuffsFirst)
             fightType = ctx.fightType }
end

-------------------------------------------------------------------------------
-- Healing early, without seeing your health
-------------------------------------------------------------------------------
-- Forever hides your health from add-ons, in fights and out (Flow reads
-- "0/0"), and its combat log is off, so Flow can't see damage either. Waiting
-- for the game's red low-health warning (about a third left) was far too
-- late. So Flow keeps an estimate, E.hurt, in "seconds of being hit":
--   + 1 a second while an enemy is on you (you have its attention, or your
--     target targets you); in a fight where the game won't say: half that
--   - your heals (HEAL_VALUE), natural regen out of combat (1 every 3 s;
--     eating or drinking: 3 a second); all of it when you level up
--   = at least 40 while the game's low-health warning is on
-- and heals on it, early (E.HURT):
--   out of combat, hurt 6+: heal before the next pull, even with an enemy
--     targeted (healing first is the point). The small one (your HoT, or the
--     fastest heal) when a little hurt or about to pull; the big one at 15+.
--   in a fight, hurt 8+: your HoT if it isn't on you; 20+: your fastest heal.
--     The key can't change mid-fight, so they show on the icon with a green
--     "Shift+key": Shift + your key casts your fastest heal on you.
-- Each fight's estimate goes in the log ("[heal]" lines, diagnostics).

E.HURT = { outStart = 6, outBig = 15, inHot = 8, inHeal = 20, low = 40, regen = 1 / 3, eat = 3, max = 60 }
-- (0.35.838) Pure: is your health critical, the danger worth leaving your form, stance or stealth for?
-- The game's low-health warning, or Flow's estimate at the "low" mark (sooner where your fights this
-- size go badly: k, Adapt.lua's scale).
function E.CriticalOf(hurt, lowHealth, k)
    if lowHealth == true then return true end
    return (tonumber(hurt) or 0) >= E.HURT.low * (tonumber(k) or 1)
end
function E.Critical(ctx, hurt)
    ctx = ctx or E.lastCtx or {}
    local AD = ns.adapt
    local k = 1
    if AD and AD.On and AD.On() and AD.For and AD.Scale then
        local okS, s = pcall(AD.For, ctx.attackers)
        k = okS and AD.Scale(s) or 1
    end
    return E.CriticalOf(hurt or E.hurt, ctx.lowHealth == true or (A.LowHealthWarning and A.LowHealthWarning() == true), k)
end
-- (0.35.838) May a heal be suggested in this fight? Not one that drops your form, stance or stealth,
-- unless your health is critical: "E cast a heal in combat that pulled me out of cat form" (and Flow
-- advised Regrowth thousands of times in Cat Form where you went on clawing).
function E.FormHealOK(spell, ctx, hurt)
    local FS = ns.formSpells
    if not (FS and FS.Drops) then return true end
    local okD, drops = pcall(FS.Drops, { spell = spell, kind = "heal" })
    if not (okD and drops) then return true end
    return E.Critical(ctx, hurt)
end
-- How much a heal takes off the estimate (seconds of being hit it makes up
-- for). Lowered in 0.35.95: after a 2-minute fight (low-health warning on)
-- one Rejuvenation and one Healing Touch took the estimate to nearly 0, yet
-- the player went on casting Rejuvenation four more times: still hurt.
E.HEAL_VALUE = { Rejuvenation = 8, Regrowth = 12, ["Healing Touch"] = 15,
                 ["Flash of Light"] = 10, ["Holy Light"] = 15, ["Word of Glory"] = 12, ["Lay on Hands"] = 60,
                 ["First Aid"] = 15 }   -- (a bandage)
E.hurt = 0

-- How much an enemy is on you right now: 1 yes, 0 no, 0.5 the game won't say.
function E.BeingHit()
    local threat = A.Safe(UnitThreatSituation and UnitThreatSituation("player"))
    if threat ~= nil then return threat >= 2 and 1 or 0 end
    if UnitExists("targettarget") then
        local me = A.Safe(UnitIsUnit("targettarget", "player"))
        if me ~= nil then return me and 1 or 0 end
    end
    return 0.5
end

-- (26.53.315) Meal.lua knows, where the game shows your buffs and where it doesn't.
function E.EatingNow() return ns.meal.Any() end      -- eating or drinking
function E.EatingFood() return ns.meal.Eating() end   -- eating, whether or not you drink with it

-- Well Fed food: the buff comes after 10 seconds of eating. When the key's
-- last suggestion was such a food and you start eating, the button counts
-- down to Well Fed. Display only: the key never eats a second one.
E.WELL_FED_SECS = 10
local wellFed = { at = nil, lastShown = nil, item = nil, icon = nil }
-- Each tick: what the key would do now (s: its suggestion, or nil).
function E.NoteKeyShown(s, now)
    if s and s.wellFed then wellFed.lastShown, wellFed.item, wellFed.icon = now, s.item, s.icon end
end
-- Seconds until Well Fed, or nil. isEating / isFed: what the game says now.
-- Starts when eating begins within 3 s of the key showing Well Fed food.
function E.WellFedIn(now, isEating, isFed)
    if isFed or not isEating then wellFed.at = nil return nil end
    if not wellFed.at and wellFed.lastShown and now - wellFed.lastShown < 3 then
        wellFed.at = now + E.WELL_FED_SECS
    end
    if not wellFed.at then return nil end
    return math.max(0, wellFed.at - now)
end
E._wellFed = wellFed   -- (tests)
-- Is a countdown running, or could one start (the key showed Well Fed food
-- within the last 3 s)? Asked every tick before reading your buffs: reading
-- them for nothing ten times a second cost 0.9 ms a second (0.35.156).
function E.WellFedWatch(now)
    return wellFed.at ~= nil or (wellFed.lastShown ~= nil and now - wellFed.lastShown < 3)
end
-- The button's view while it counts down, or nil.
function E.WellFedView(now)
    local left = E.WellFedIn(now, E.EatingFood(), (A.Buff("player", "Well Fed")) and true or false)
    if not left then return nil end
    return { item = wellFed.item, icon = wellFed.icon, kind = "buff", label = "Well Fed in", countdown = left,
             reason = "Eating Well Fed food: keep eating until the buff lands" }
end

-- One step of the estimate. inCombat, hit (0..1), eat, low: what the game says now.
function E.StepHurt(hurt, dt, inCombat, hit, eat, low)
    local H = E.HURT
    if inCombat then hurt = hurt + dt * hit
    else hurt = hurt - dt * (eat and H.eat or H.regen) end
    if low then hurt = math.max(hurt, H.low) end
    return math.max(0, math.min(H.max, hurt))
end

-- Your HoT counts as on you for its duration after you cast it (its buff
-- may be hidden in a fight).
local hotCastAt = {}
local function hotUp(spell, def, now)
    if A.Buff("player", spell) then return true end
    local dur = def.hotDuration and def.hotDuration[spell] or 12
    return hotCastAt[spell] ~= nil and now - hotCastAt[spell] < dur
end

-- Your heal for when you're really hurt: the fastest to cast that heals at
-- once. A heal over time (def.hots) only when it's all you have: by the
-- time you stop to heal, twelve seconds of ticks don't answer it.
-- (0.35.163, from the player's own casts: 6 heals in fights, every one a
-- Healing Touch where Flow advised Rejuvenation, and 48 Rejuvenation
-- prompts left alone; in one death Rejuvenation was advised 65 times.)
-- ok(spell): usable (or known); castMs(spell): its cast time.
function E.DirectHeal(heals, hots, ok, castMs)
    local isHot = {}
    for _, sp in ipairs(hots or {}) do isHot[sp] = true end
    local function fastest(direct)
        local best, bestMs
        for _, sp in ipairs(heals or {}) do
            if not (direct and isHot[sp]) and ok(sp) then
                local ms = castMs(sp) or 0
                if not best or ms < bestMs then best, bestMs = sp, ms end
            end
        end
        return best
    end
    return fastest(true) or fastest(false)
end

-- How you press your heal in a fight, in words: Shift + Flow's key, or the
-- second key when your heals live there (CareKeys.lua).
function E.HealPress()
    local K = ns.careKeys
    if K and K.Moved and K.Moved() then return "your second key" end
    return "Shift + key"
end

-- Pure: is a lingering heal still on you? up: its buff shows; castAt: when
-- you last cast it (nil: never); lasts: its seconds.
function E.Lingers(up, castAt, lasts, now)
    if up then return true end
    return castAt ~= nil and (now - castAt) < (lasts or 0)
end

-- The heal to suggest for the estimate, or nil. hurt defaults to E.hurt.
function E:EarlyHeal(ctx, def, hurt, now)
    hurt, now = hurt or E.hurt, now or GetTime()
    local heals = def and def.heals
    if not heals or UnitIsDeadOrGhost("player") then return nil end
    if ctx.casting then
        for _, h in ipairs(heals) do if h == ctx.casting then return nil end end
    end
    local H = E.HURT
    local hot, ticking, isHot = nil, false, {}
    for _, sp in ipairs(def.hots or {}) do
        isHot[sp] = true
        if hotUp(sp, def, now) then ticking = true
        elseif not hot and self:Ready(sp) then hot = sp end
    end
    -- A heal that goes on healing after it lands (def.lingers: Regrowth, 21 s)
    -- and is still on you: not that one again ("the target button tells me to
    -- cast Regrowth again even though it is active on me", 0.35.205). Another
    -- heal if you're hit a lot; out of a fight it counts as healing you.
    local lingering, again = {}, nil
    for sp, dur in pairs(def.lingers or {}) do
        if E.Lingers(A.Buff("player", sp) and true or false, hotCastAt[sp], dur, now) then
            lingering[sp] = true
            ticking = true
            if self:Ready(sp) then again = again or sp end
        end
    end
    -- (A HoT already on you isn't cast again.)
    local fast, fastMs, big, bigMs
    for _, sp in ipairs(heals) do
        if self:Ready(sp) and not (isHot[sp] and sp ~= hot) and not lingering[sp] then
            local _, _, ms = A.SpellInfo(sp)
            ms = ms or 0
            if not fastMs or ms < fastMs then fast, fastMs = sp, ms end
            if not bigMs or ms > bigMs then big, bigMs = sp, ms end
        end
    end
    local function heal(spell, why)
        if not spell then return nil end
        -- (0.35.838: in a fight, not one that drops your form or stealth unless your health is critical.)
        if ctx.inCombat and not E.FormHealOK(spell, ctx, hurt) then return nil end
        return { spell = spell, kind = "heal", fightType = ctx.fightType, early = true,
                 reason = string.format("%s (Flow's estimate: about %d s of hits since you last healed; it can't see your health)", why, hurt) }
    end
    if ctx.inCombat then
        -- (0.35.590) Tuned from your own fights (Adapt.lua): sooner where fights this size go badly; an
        -- instant heal, or War Stomp first, where cast heals get cut off.
        local AD = ns.adapt
        local s = AD and AD.On() and AD.For(ctx.attackers) or nil
        local k = AD and AD.Scale(s) or 1
        local swarmed = (tonumber(ctx.attackers) or 1) >= 2
        -- Hit a lot: a heal that lands at once (E.DirectHeal), not twelve
        -- seconds of ticks. The same heal Shift + key casts (Cast.lua HealFor).
        if hurt >= H.inHeal * k then
            local direct = E.DirectHeal(heals, def.hots, function(sp) return not lingering[sp] and self:Ready(sp) end,
                function(sp) return select(3, A.SpellInfo(sp)) end)
            local castMs = direct and select(3, A.SpellInfo(direct)) or 0
            if swarmed and AD and AD.InstantFirst(s) and (castMs or 0) > 0 then
                if AD.StompFirst(s) and self:Knows("War Stomp") and self:Ready("War Stomp") then
                    return { spell = "War Stomp", kind = "damage", fightType = ctx.fightType, early = true,
                             reason = "Swarmed: War Stomp first, so your heal isn't cut off (your fights say it helps); then heal" }
                end
                if hot then return heal(hot, "Swarmed: " .. hot .. ", it can't be cut off (your cast heals were, in fights like this)") end
            end
            -- (Only the lingering heal to cast: again, then. Its first part lands at once.)
            return heal(direct or fast or again, "You've been hit a lot: heal now (" .. E.HealPress() .. ")")
        end
        if hurt >= H.inHot * k and hot then return heal(hot, "Hit for a while: " .. hot .. " now, before it's a problem (" .. E.HealPress() .. ")") end
        return nil
    end
    if hurt < H.outStart then return nil end
    if hurt < H.outBig then
        local why = ctx.hostile and "Top up before you pull" or "A little hurt: top up"
        if hot then return heal(hot, why) end
        if ticking then return nil end          -- your HoT is on: it's healing you
        return heal(fast, why)                  -- (no HoT: the quick heal)
    end
    return heal(big or fast, ctx.hostile and "Hurt: heal up before you pull" or "Hurt from your fights: heal up before the next pull")
end


-------------------------------------------------------------------------------
-- When your health is hidden: the game's low-health warning
-------------------------------------------------------------------------------

-- Heal when the game's low-health warning is on (your health itself is
-- hidden from add-ons on Forever). The fastest heal that lands at once
-- (E.DirectHeal; hots: the class's heals over time, which don't answer a
-- third of your health). In combat it shows on the Flow icon; Shift + key
-- casts it (the key is locked for the fight).
function E:LowHealthHeal(ctx, heals, hots)
    if ctx.maxHp > 0 or not ctx.lowHealth or UnitIsDeadOrGhost("player") then return nil end
    if ctx.casting then
        for _, h in ipairs(heals) do if h == ctx.casting then return nil end end
    end
    local best = E.DirectHeal(heals, hots, function(sp) return self:Ready(sp) end,
        function(sp) return select(3, A.SpellInfo(sp)) end)
    if not best then return nil end
    return { spell = best, kind = ctx.inCombat and "emergency" or "heal",
             reason = "Low health (the game's warning is on): heal now" }
end

-------------------------------------------------------------------------------
-- Healing items: a healthstone or potion in a fight, bandages and food after
-- (BuffItems.lua finds them in your bags)
-------------------------------------------------------------------------------

-- Low health in a fight (the game's warning, or a third of your health where
-- it's shown): your healthstone, else your best healing potion, before any
-- heal spell. Every class. The key is locked in a fight, so it shows on the
-- Flow icon and glows on your bar: press it there.
-- (26.53.104) Also before that, alone with several on you when the heal shown isn't cast: when, and why: PotionNow.lua.
E.EMERGENCY_PCT = 0.35
function E:Emergency(ctx, now)
    local BI, PN = ns.buffItems, ns.potionNow
    if not (BI and ctx.inCombat) or ns.db.rotation.emergencyItems == false then return nil end
    if UnitIsDeadOrGhost("player") or E.HealthFine(ctx) then return nil end
    local why = PN.WhyNow(ctx)
    local s = why and BI.EmergencyStep(why)
    if not s or (why == "several" and not E.TakeTurn(E.turns, PN.TURN, now or GetTime())) then return nil end
    s.fightType = ctx.fightType
    return s
end
-- Is this piece of advice a heal spell? (War Stomp and Bash are "emergency" too.)
function E.IsHeal(s, def)
    if not (s and s.spell) then return false end
    if s.kind == "heal" then return true end
    if s.kind ~= "emergency" then return false end
    for _, field in ipairs({ "heals", "hots" }) do
        for _, spell in ipairs(def and def[field] or {}) do if spell == s.spell then return true end end
    end
    return false
end

-- Out of a fight and hurt (Flow's estimate): your recovery steps in the
-- order you chose (right-click the Flow key), by default bandage, then food,
-- then a heal spell. A step you have nothing for is skipped. Not while you
-- eat, cast or channel (a bandage is a channel); food only when you're quite
-- hurt and no enemy is targeted (you'd sit down at the pull).
-------------------------------------------------------------------------------
-- After a fight: eat and drink together, or bandage (0.35.197)
-------------------------------------------------------------------------------
-- "Can't the items after combat swap, so it could say to eat, and then drink
-- one right after the other? Else bandage, if only health and the bandage
-- covers it?"
--   * You'll sit to drink (low on mana, or you've cast a few spells and
--     carry a drink): food comes before the bandage, lightly hurt or not, and
--     the drink is offered the moment you're eating. One sit does both.
--   * No drink needed and a bandage covers what you're missing: the bandage
--     comes before food (eight seconds on your feet, not thirty sitting).
--   * Otherwise: your own order (right-click the Flow key).
-- The game hides your mana here, so "a few spells" is counted in casts:
-- each cast that costs mana adds one; out of a fight one comes back every
-- 12 seconds, drinking one every 3.
-- (0.35.837) low: this many casts unspent-back is "low on mana" where the game hides it. "It has
-- stopped suggesting my drink": a cat's mana was hidden, and a heal still read "can cast" (it shifts
-- you out), so nothing ever said low. Every class that spends mana counts its casts the same way.
E.SPENT = { drink = 3, back = 12, drinking = 3, max = 30, low = 8 }
E.spent = 0
-- Pure: the count after `dt` seconds.
function E.StepSpent(spent, dt, inCombat, drinking)
    if drinking then return math.max(0, spent - dt / E.SPENT.drinking) end
    if inCombat then return spent end
    return math.max(0, spent - dt / E.SPENT.back)
end
-- Pure: worth a drink with your food? (You're sitting anyway.)
function E.DrinkWithFood(spent, min) return (spent or 0) >= (min or E.SPENT.drink) end
-- Pure: the recovery order for right now.
--   order: yours, { "bandage", "food", "heal" } in some order
--   sitting: you'll drink; covers: a bandage of yours fills what you're missing
-- manaLow (0.35.837): a heal spell costs the mana you're short of, so resting is cheaper: the heal
-- goes after the food and the bandage, whatever your order ("a heal when mana is plentiful, drink or
-- food when it's cheaper to rest").
function E.SmartRecover(order, sitting, covers, manaLow)
    local out = {}
    if manaLow then
        local heal = false
        for _, s in ipairs(order or {}) do
            if s == "heal" then heal = true else out[#out + 1] = s end
        end
        if heal then out[#out + 1] = "heal" end
        order, out = out, {}
    end
    for _, s in ipairs(order or {}) do out[#out + 1] = s end
    local function before(a, b)
        local ia, ib
        for i, s in ipairs(out) do
            if s == a then ia = i elseif s == b then ib = i end
        end
        if ia and ib and ia > ib then
            table.remove(out, ia)
            table.insert(out, ib, a)
        end
    end
    if sitting then before("food", "bandage")
    elseif covers then before("bandage", "food") end
    return out
end
-- Pure: does a bandage cover it? missing: health you lack (nil: hidden);
-- best: the most one of your bandages heals (nil: none); hurt: Flow's
-- estimate, used where your health is hidden (a bandage is worth
-- E.HEAL_VALUE["First Aid"] of it).
function E.BandageCovers(missing, best, hurt, worth)
    if not best then return false end
    if missing then return best >= missing end
    return (hurt or 0) > 0 and (hurt or 0) <= (worth or 0)
end

-- Above this share of your health (where the game shows it) Flow suggests
-- no heal of any kind: no spell, bandage, food or Cannibalize. Its own
-- estimate (E.hurt) only counts while your health is hidden.
E.HEAL_ABOVE_NONE = 0.8
function E.HealthFine(ctx)
    return ctx ~= nil and (ctx.maxHp or 0) > 0 and (ctx.hpPct or 0) > E.HEAL_ABOVE_NONE
end
E.FOOD_PCT = 0.6   -- eat at or below this share of your health (where it's shown)
-- (26.53.41) Hurt enough that healing up comes before your buffs: Flow's estimate at the big mark, the game's low-health
-- warning, or your real health where it shows. One answer for the food, the plan and the check of both (RestWhy.lua).
function E.QuiteHurt(ctx)
    ctx = ctx or {}
    return (E.hurt or 0) >= E.HURT.outBig or ctx.lowHealth == true or ((ctx.maxHp or 0) > 0 and (ctx.hpPct or 1) <= E.FOOD_PCT) or false
end
-- (Two small looks at the game, on their own so the tests can stand in.)
-- (26.53.315: eating, not drinking: a drink going down leaves room for the food, E:Recover.)
function E.RecoverBusy(ctx)
    return UnitIsDeadOrGhost("player") or E.EatingFood() or ctx.casting or (UnitChannelInfo and UnitChannelInfo("player")) or false
end
function E.Mounted() return ns.going.Mounted() or false end
-- (26.51.23) Dead or a ghost: Flow's own check, so a self-test can stand in for it (the rest test failed while
-- the character lay dead, 26.51.21: the drink step rightly gives nothing then).
function E.Dead() return UnitIsDeadOrGhost("player") and true or false end

-- Fights ahead (a kill step, or just after a fight) and not Well Fed: food
-- that makes you Well Fed comes first when you eat (one meal does both).
function E.WantWellFed()
    local BI, X = ns.buffItems, ns.actions
    if not (BI and BI.Killing) or A.Buff("player", "Well Fed") then return false end
    local ok, ctx = pcall(function() return X and X:Context() end)
    return BI.Killing(ok and ctx or nil) == true
end

-- Drinking: out of a fight at or below this share of your mana, with no
-- enemy targeted (you'd sit down at the pull). You can drink while you eat.
E.DRINK_PCT = 0.5
function E.ManaShare()
    local max = A.Safe(UnitPowerMax and UnitPowerMax("player", 0))
    if not (max and max > 0) then return nil end
    local mana = A.Safe(UnitPower and UnitPower("player", 0))
    return mana and mana / max or nil
end
function E.Drinking() return ns.meal.Drinking() end   -- (26.53.315: Meal.lua)
-- The game may hide your mana as it hides your health (then ManaShare is
-- nil, and the drink step used to give up: "the target button never suggests
-- to drink water"). What it still says is whether you can afford a spell:
-- when one of your heals is "usable, but no mana", you're low.
--   def: your rotation (def.heals). -> true / false
E.manaSeen = { checks = 0, noMana = 0, hidden = 0 }   -- (0.35.762: what the game said, this session)
function E.CantAfford(def)
    local seen = E.manaSeen
    seen.checks = seen.checks + 1
    local hidden = false
    for _, spell in ipairs(def and def.heals or {}) do
        if known[spell] then
            local state = E.UsableState and E.UsableState(spell)
            if state == "not enough mana" then seen.noMana = seen.noMana + 1; seen.lastNoMana = date("%H:%M:%S"); return true end
            if state == "hidden" then hidden = true end
        end
    end
    if hidden then seen.hidden = seen.hidden + 1 end
    return false
end
-- Pure: low on mana? share: your mana's share where the game shows it
-- (nil: hidden); cantAfford: a heal of yours is out of reach; spent: the casts Flow counted
-- (E.spent), what's left to go by when both are hidden or say nothing.
function E.ManaLow(share, cantAfford, pct, spent)
    if share ~= nil then return share <= (pct or E.DRINK_PCT) end
    return cantAfford == true or (spent or 0) >= E.SPENT.low
end
-- Low on mana now, by whatever the game lets Flow see (the share, a heal out of reach, the casts).
function E.ManaLowNow(def)
    local share = E.ManaShare()
    return E.ManaLow(share, share == nil and E.CantAfford(def), nil, share == nil and E.spent or nil)
end
-- (0.35.762) What the game says of a spell now: "can cast", "not enough mana", "can't cast", or "hidden"
-- (it gave a value Flow may not read). "I just ran myself out of mana, and I did not get a suggestion at
-- any time to start drinking": with your mana hidden, a heal "not enough mana" is the only sign, and a
-- hidden answer reads as "can cast". This says which it is, for the diagnostics.
function E.UsableState(spell)
    local f = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
    if not f then return "unknown" end
    local ok, usable, noMana = pcall(f, spell)
    if not ok then return "unknown" end
    local u, m = A.Safe(usable), A.Safe(noMana)
    if (usable ~= nil and u == nil) or (noMana ~= nil and m == nil) then return "hidden" end
    if m == true then return "not enough mana" end
    if u then return "can cast" end
    return "can't cast"
end
-- Why the drink step would or wouldn't fire now, in words (/flow rot why).
function E:DrinkWhy(ctx)
    local r = ns.db.rotation
    local share = E.ManaShare()
    local BI = ns.buffItems
    local drink = BI and BI.DrinkItem and BI.DrinkItem()
    local def = self:Definition()
    local cant = E.CantAfford(def)
    local heals = {}
    for _, spell in ipairs(def and def.heals or {}) do
        if known[spell] then heals[#heals + 1] = spell .. " " .. E.UsableState(spell) end
    end
    return string.format("Drink: %s; your mana %s; a heal out of reach %s (the game says: %s); in your bags %s; %s",
        r.recoverDrink == false and "turned off (right-click the Flow key)" or "on",
        share and string.format("%d%% (drinks at %d%% or less)", share * 100 + 0.5, E.DRINK_PCT * 100)
            or string.format("hidden by the game (casts spent by Flow's count %.1f, low at %d)", E.spent or 0, E.SPENT.low),
        cant and "yes" or "no", #heals > 0 and table.concat(heals, ", ") or "no heals known", drink or "nothing Flow takes for a drink",
        (ctx and ctx.hostile) and "an enemy is targeted (no drinking then)" or "no enemy targeted")
        .. string.format("; this session, looked %d time(s): a heal \"not enough mana\" %d (last %s), the game's answer hidden %d",
            E.manaSeen.checks, E.manaSeen.noMana, tostring(E.manaSeen.lastNoMana or "never"), E.manaSeen.hidden)
end
function E:DrinkStep(ctx)
    local r = ns.db.rotation
    -- (26.53.315: you sit there eating: whoever you target, the drink goes with it.)
    local sitting = E.EatingFood()
    if ctx.inCombat or (ctx.hostile and not sitting) or ctx.casting or r.recoverDrink == false then return nil end
    if E.Dead() or E.Mounted() or E.Drinking() then return nil end
    -- Low on mana; or you're eating and your mana isn't known to be full: one sit does both. (Until 26.53.315 three
    -- spells had to be counted first, and the count starts anew at each /reload: you ate, and no drink came.)
    local low = E.ManaLowNow(self:Definition())
    local withFood = r.recoverSmart ~= false and sitting and ns.meal.WorthNow()
    if not (low or withFood) then return nil end
    local BI = ns.buffItems
    local s = BI and BI.DrinkStep and BI.DrinkStep()
    if not (s and BI.Offer(s)) then return nil end   -- (26.52.25: not while you move)
    if withFood and not low then s.reason = "You're eating: drink with it, one sit does both" end
    s.fightType, s.withMeal = ctx.fightType, sitting or nil   -- (withMeal: at once, ButtonPlan.lua)
    -- (0.35.531) An enemy in sight: hide first, when eating keeps you hidden (HideToEat.lua).
    if ns.hideToEat and not sitting then
        local okH, h = pcall(ns.hideToEat.Before, s, ctx)
        if okH and h then s = h end
    end
    return s
end

-- Cannibalize (Undead racial): heals 7% of your health every 2 s for 10 s
-- from a humanoid or undead corpse within 5 yards; 2 min cooldown. It costs
-- nothing, so when it's ready and the corpse you just killed fits, it comes
-- before your recovery order. The game can't tell an add-on where corpses
-- are, so Flow goes by your target: dead, humanoid or undead. Close (about
-- 10 yards, the nearest the game will say): eat it; farther: walk to it.
E.CANNIBALIZE = "Cannibalize"
E.CORPSE_TYPES = { [6] = "Undead", [7] = "Humanoid" }   -- creature type IDs, English names as a fallback
function E.CorpseFits(typeName, localName)
    if not typeName then return false end
    for id, en in pairs(E.CORPSE_TYPES) do
        if typeName == en or (localName and typeName == localName(id)) then return true end
    end
    return false
end
local function creatureTypeName(id)
    local CI = C_CreatureInfo
    if not (CI and CI.GetCreatureTypeInfo) then return nil end
    local ok, info = pcall(CI.GetCreatureTypeInfo, id)
    return ok and info and info.name or nil
end
-- A usable corpse targeted: true, close (within about 10 yards).
function E.CannibalCorpse()
    if not (UnitExists("target") and A.Safe(UnitIsDead("target"))) then return false end
    if A.Safe(UnitIsPlayer and UnitIsPlayer("target")) and not A.Safe(UnitCanAttack("player", "target")) then return false end
    local kind = A.Safe(UnitCreatureType and UnitCreatureType("target"))
    if not E.CorpseFits(kind, creatureTypeName) then return false end
    -- (E.Near: in a fight the game forbids asking how far a corpse is; it asks only when it may.)
    local close = E.Near("target")
    return true, close and true or false
end
function E:CannibalizeStep(ctx)
    if ns.db.rotation.recoverCannibalize == false or E.Mounted() then return nil end
    if not self:Ready(E.CANNIBALIZE) then return nil end
    local fits, close = E.CannibalCorpse()
    if not fits then return nil end
    return { spell = E.CANNIBALIZE, kind = "heal", fightType = ctx.fightType,
             reason = close and "Hurt after your fight: Cannibalize the corpse (free, heals over 10 s; stay within 5 yards)"
                 or "Hurt after your fight: walk onto the corpse and Cannibalize it (free; within 5 yards)" }
end

-- part: with the self button on (BuffButton.lua) the bandage and food are
-- on it and only the heal spell is on the Flow key. nil = this is the Flow
-- key ("heal" when the self button is on, else "all"); "items" = the buff
-- button asking. Your order still holds across the two: the heal spell waits
-- while a bandage or food you put first is there to use, and the other way.
-- all: a list to fill with EVERY step you could take now, in your order,
-- instead of returning the first (E:RecoverOptions).
function E:Recover(ctx, def, part, all)
    if ctx.inCombat or E.RecoverBusy(ctx) or E.HealthFine(ctx) then return nil end
    if part == nil then part = (ns.buffButton and ns.buffButton.On()) and "heal" or "all" end
    -- Hurt: Flow's estimate, your real health where the game shows it, or
    -- the game's low-health warning. All three go through the same order,
    -- so a heal spell never jumps ahead of the bandage you put first, and
    -- "Cast heals" off means no heal spell at all out of a fight.
    local direct = def.heals and (self:HealDecision(ctx, def.heals) or self:LowHealthHeal(ctx, def.heals, def.hots)) or nil
    local quite = E.QuiteHurt(ctx)
    if not (E.hurt >= E.HURT.outStart or direct or quite) then return nil end
    local BI, r = ns.buffItems, ns.db.rotation
    local mounted = E.Mounted()
    -- (26.53.315) You sit there drinking: the food goes with it, and nothing that would stand you up.
    local drinking = E.Drinking()
    -- Cannibalize first (free, on the self button with your bandages).
    local can = not drinking and self:CannibalizeStep(ctx) or nil
    if can then
        -- (Listing every option for the queue: it's the first of them, and
        -- the others still follow; returning here left the queue with none.)
        if all then
            all[#all + 1] = can
        else
            if part == "heal" then return nil end
            return can
        end
    end
    local order = BI and BI.Order(r.recoverOrder) or { "heal" }
    -- Eat and drink together, or bandage when it covers it (above).
    local sitting, manaLow = false, false
    if BI and r.recoverSmart ~= false then
        local okS, sit, covers, low = pcall(E.RecoverNow, self, ctx, def)
        if okS then
            sitting, manaLow = sit and true or false, low and true or false
            order = E.SmartRecover(order, sitting, covers, manaLow)
        end
    end
    for _, step in ipairs(order) do
        local s, waits
        if drinking and step ~= "food" then s = nil
        elseif step == "bandage" and BI and r.recoverBandage ~= false and not mounted then
            s = BI.BandageStep(r.bandageRank == "low")
            waits = s and not BI.Offer(s)
        elseif step == "food" and BI and r.recoverFood ~= false and not mounted and not ctx.hostile and (quite or sitting or manaLow or drinking) then
            s = BI.FoodStep(r.recoverBuffFood ~= false, E.WantWellFed())
            if s then s.withMeal = drinking or nil end
            waits = s and not BI.Offer(s)
            -- (0.35.531) An enemy in sight: hide first, when eating keeps you hidden (HideToEat.lua).
            if s and ns.hideToEat and not all and not waits and not drinking then
                local okH, h = pcall(ns.hideToEat.Before, s, ctx)
                if okH and h then s = h end
            end
        elseif step == "heal" and r.recoverHeal ~= false then
            s = direct or self:EarlyHeal(ctx, def)
        end
        -- (26.52.25) You're moving: nothing to press for it now, and it keeps its place in your order (a heal spell
        -- you put after it doesn't jump in, spending mana on every run between two mobs).
        if waits then
            if not all then return nil end
        elseif s then
            s.fightType = ctx.fightType
            if all then
                all[#all + 1] = s
            else
                if part ~= "all" and part ~= (step == "heal" and "heal" or "items") then return nil end
                return s
            end
        end
    end
    return nil
end

-- Right now: will you sit to drink (and so eat with it), and does a bandage
-- cover what you're missing? -> sitting, covers
function E:RecoverNow(ctx, def)
    local BI, r = ns.buffItems, ns.db.rotation
    local canDrink = r.recoverDrink ~= false and not ctx.hostile and BI.DrinkItem and BI.DrinkItem() ~= nil
    local low = E.ManaLowNow(def)
    local sitting = canDrink and (low or E.DrinkWithFood(E.spent)) or false
    local missing = BI.MissingHealth(UnitHealth("player"), UnitHealthMax("player"), nil, nil)
    local best = BI.BestBandage and BI.BestBandage() or nil
    return sitting, E.BandageCovers(missing, best, E.hurt, E.HEAL_VALUE["First Aid"]), low
end

-- Every way to heal up right now, in your recovery order (bandage, food,
-- heal spell: the ones you carry or know). The first is what the key does;
-- the target button's queue puts the others on Ctrl and Alt (Queue.lua), so
-- you choose with a modifier. Empty when you aren't hurt, or in a fight.
function E:RecoverOptions(ctx, def)
    local out = {}
    if ctx and def then self:Recover(ctx, def, "all", out) end
    return out
end

-------------------------------------------------------------------------------
-- Breaking free (stuns, fears...)
-------------------------------------------------------------------------------

-- Spells that get you out, and what they break. "any" = every kind of loss of
-- control. Racials first; extend with ns.rotation.BREAKERS.
E.BREAKERS = {
    { spell = "Will to Survive", any = true },             -- human (newer clients)
    { spell = "Every Man for Himself", any = true },       -- human
    { spell = "Will of the Forsaken", types = { FEAR = true, FEAR_MECHANIC = true, CHARM = true, SLEEP = true } },
    { spell = "Escape Artist", types = { ROOT = true } },  -- gnome
    { spell = "Blessing of Freedom", types = { ROOT = true } },
    -- Druid: changing form frees you from roots (not into the form you're in:
    -- that would only take you out of it).
    { spell = "Travel Form", types = { ROOT = true }, form = true },
    { spell = "Cat Form", types = { ROOT = true }, form = true },
    { spell = "Bear Form", types = { ROOT = true }, form = true },
    { spell = "Dire Bear Form", types = { ROOT = true }, form = true },
}

-------------------------------------------------------------------------------
-- Stopping a cast
-------------------------------------------------------------------------------

-- Spells that step your target's cast. near = it hits everything around you
-- (War Stomp: 8 yards), so it needs the target close, not in spell range.
-- Classes add theirs: table.insert(ns.rotation.INTERRUPTS, { spell = ... }).
E.INTERRUPTS = {
    { spell = "Bash" },                     -- druid, Bear Form: a stun in melee reach (0.35.212)
    { spell = "Hammer of Justice" },        -- paladin: a stun at 10 yd
    { spell = "War Stomp", near = true },   -- tauren: stuns everything within 8 yd for 2 s
}
-- What the target is casting or channelling (nil: nothing, or the game hides it).
function E.TargetCasting()
    local name = A.Safe(UnitCastingInfo and UnitCastingInfo("target"))
    if not name then name = A.Safe(UnitChannelInfo and UnitChannelInfo("target")) end
    -- (Counted, for /flow stops: whether the game lets Flow see a cast at all.)
    if name and name ~= E.castNow then E.castSeen, E.castLast = (E.castSeen or 0) + 1, name end
    E.castNow = name
    return name
end
-- Is the unit within about 10 yards? (the game's duel range; nil: can't
-- tell, or may not ask: in a fight only about an enemy, HowNear.lua)
function E.Near(unit) return (ns.howNear.Within(unit, ns.howNear.TEN)) end
-- The interrupt to press now: your target is casting, and one you know is
-- ready and reaches it. (In a fight the key is locked, so it shows on the
-- icon; press it on your bar: it glows there.)
function E:Interrupt(ctx, casting, near)
    if not (ctx.inCombat and ctx.hostile) then return nil end
    casting = casting or E.TargetCasting()
    if not casting then return nil end
    for _, r in ipairs(E.INTERRUPTS) do
        local reach = true
        if r.near then
            local n = near
            if n == nil then n = E.Near("target") end
            reach = n == true   -- (can't tell: no, it would stomp at nothing)
        end
        if reach and self:Ready(r.spell, not r.near and "target" or nil) then
            if casting ~= E.stopFor then E.stopFor, E.stopAdvised = casting, (E.stopAdvised or 0) + 1 end
            return { spell = r.spell, kind = "damage", fightType = ctx.fightType,
                     reason = string.format("Stop its %s: %s", casting, r.spell) }
        end
    end
end

function E:BreakFree(ctx)
    local t = ctx.loc
    if not t then return nil end
    local form = A.Form()
    for _, b in ipairs(E.BREAKERS) do
        if (b.any or (b.types and b.types[t])) and not (b.form and form == b.spell) and self:Ready(b.spell) then
            return { spell = b.spell, kind = "emergency", fightType = ctx.fightType,
                     reason = string.format("You're held (%s): break free", t:lower():gsub("_", " ")) }
        end
    end
end
-- A heal spell for right now in a fight, or nil: by your real health, the game's low-health warning, then Flow's estimate.
function E:FightHeal(ctx, def)
    -- Your health is hidden (Forever): the game's own low-health warning
    -- says when you're at about a third or less: heal now, fastest first.
    local h = def.heals and (self:HealDecision(ctx, def.heals) or self:LowHealthHeal(ctx, def.heals, def.hots)) or nil
    return h or self:EarlyHeal(ctx, def)
end
-- The heal to suggest now, or nil. In a fight: a healthstone or potion at
-- low health, then heal spells (real health, the game's low-health warning,
-- then Flow's estimate). Out of one: only your recovery order.
function E:HealStep(ctx, def)
    -- Above 80% health (where the game shows it): no heal, food or bandage.
    if E.HealthFine(ctx) then return (not ctx.inCombat) and self:DrinkStep(ctx) or nil end
    -- Out of a fight: your recovery order, then a drink if you're low on mana
    -- (also while you eat: Recover waits while you eat, drinking doesn't).
    if not ctx.inCombat then return self:Recover(ctx, def) or self:DrinkStep(ctx) end
    local h = self:Emergency(ctx) or self:FightHeal(ctx, def)
    -- (26.53.30) You tank with a healer there: only a heal that keeps you at it (TankHeal.lua).
    local TH = ns.tankHeal
    if h and ctx.healer and TH.IsHeld(h) then
        TH.Note(ctx, h.spell)
        h = self:FightHeal(ctx, TH.Kept(def))
    end
    if h then h.fightType = ctx.fightType end
    return h
end

-------------------------------------------------------------------------------
-- Auto attack at the pull
-------------------------------------------------------------------------------
-- WoW: Forever doesn't turn your auto attack on when you cast at an enemy,
-- and the key can't change once the fight is on, so a caster's key (Wrath all
-- fight) never started it: "it still doesn't enable auto-attack after I
-- engage an enemy". So the first press at a new enemy, before the fight,
-- turns auto attack on: the key is the game's own Start Attack then (on,
-- never off; Cast.lua), it's instant, and your opener comes with the next
-- press. Only where the game has Start Attack: the Attack spell toggles, and
-- a second press would turn it off again.
--   Off: "Start auto attack at the pull" (Flow HUD, Key rules).
--   Not for one enemy (a boss whose shield hurts whoever hits it):
--     ns:Register("noAutoAttack", "<its name>", { why = "..." })
-- If two presses don't start it (the game refused), Flow lets it go for that
-- enemy and shows your opener, so the key is never stuck.
function E.AutoAttackOn() return ns.db.rotation.autoAttack ~= false end

-- Pure: should the pull start with auto attack? s = { on (the setting),
-- hostile, inCombat, attacking, canStart (the game has Start Attack),
-- barred (this enemy is on the noAutoAttack list) }.
-- Not while stealthed (0.35.462): "when I'm in Cat Form and then I go prowl,
-- [the first thing] is auto attack when I have an enemy targeted ... that
-- will break it." With auto attack on you swing the moment you're in reach,
-- which ends stealth before the opener. The opener starts your swings itself.
function E.EngageFirst(s)
    if s.stealthed then return false end
    return (s.on and s.hostile and not s.inCombat and not s.attacking and s.canStart and not s.barred) and true or false
end
-- Stealthed (a prowling druid, a rogue)? The game may hide the answer: then "no".
function E.Stealthed()
    if not IsStealthed then return false end
    local ok, hidden = pcall(IsStealthed)
    return ok and A.Safe(hidden) == true
end

local engage = { unit = nil, presses = 0, gaveUp = false }
E._engage = engage   -- (tests)
E.ENGAGE_TRIES = 2

-- A press of the Flow key (Cast.lua tells): counted while it's Start Attack.
function E.NoteKeyPress()
    if E.current and E.current.engage then engage.presses = engage.presses + 1 end
end

function E:EngageStep(ctx)
    if not ctx.hostile or ctx.inCombat then return nil end
    local name = A.Safe(UnitName("target"))
    local id = A.Safe(UnitGUID and UnitGUID("target")) or name
    -- (26.53.100: also once it's on: stopped by a click on the badge, the next press starts it again.)
    if id ~= engage.unit or A.Swinging() then engage.unit, engage.presses, engage.gaveUp = id, 0, false end
    if engage.gaveUp then return nil end
    local spell = (known["Auto Attack"] and "Auto Attack") or (known["Attack"] and "Attack") or nil
    if not spell then return nil end
    local want = E.EngageFirst({
        on = E.AutoAttackOn(), hostile = true, inCombat = false, attacking = A.Swinging(),
        canStart = (ns.cast and ns.cast.HasStartAttack and ns.cast.HasStartAttack()) and true or false,
        barred = name ~= nil and ns:Get("noAutoAttack", name) ~= nil,
        stealthed = E.Stealthed(),
    })
    if not want then return nil end
    if engage.presses >= E.ENGAGE_TRIES then
        engage.gaveUp = true
        ns:Log("cast", string.format("auto attack didn't start after %d presses: on with your opener", engage.presses))
        return nil
    end
    return { spell = spell, kind = "damage", engage = true, fightType = ctx.fightType,
             reason = "Start attacking: auto attack on now, your opener with the next press" }
end

-------------------------------------------------------------------------------
-- Several enemies on you (0.35.439)
-------------------------------------------------------------------------------
-- "I accidentally pulled like 5 guys ... they're just taking my health down
-- so much that I just have to sit there and heal." In that 58 s fight the
-- icon said Regrowth or Healing Touch for 101 of 115 looks: with several
-- enemies on you the heal advice won every time, and a heal cast under five
-- attackers doesn't keep up.
-- A class can now say what to do instead: def.overwhelmed, a list of rules
-- like its priority list (spell, when, reason), tried in order while
-- E.OVERWHELMED or more enemies are on you (def.overwhelmedAt: its own
-- number). The first that's ready is the advice, ahead of the heals; with
-- none ready the usual order goes on (so a rule can step aside for a heal
-- by not matching). The key itself can't change in a fight: this is the
-- icon's advice, for a press on your bars or on one of the key's modifiers.
-- Flow HUD, Key rules: "With several enemies on you, advise getting out
-- of trouble first".
E.OVERWHELMED = 3
function E.OverwhelmedOn() return not (ns.db and ns.db.rotation and ns.db.rotation.overwhelmed == false) end
-- Pure: is it that kind of fight?
function E.IsOverwhelmed(inCombat, attackers, at, on)
    return on ~= false and inCombat == true and (attackers or 0) >= (at or E.OVERWHELMED)
end
-- Advice that isn't taken doesn't hold the icon (0.35.443). A piece of this
-- advice shown for E.OW_PATIENCE seconds and not cast steps aside for
-- E.OW_REST seconds, and the next one that's ready is shown. (Flow can't
-- always tell that a spell can't be cast: the game hides some of what it
-- would go by, and then one line would sit on the icon for the whole fight.)
-- rule.shift: a spell that's cast by leaving the form you're in (a druid's
-- heal in Bear Form): it's advised without asking the game whether it's
-- usable now, which in the form it isn't.
-- (26.53.34) What counts is the time it was shown since you last cast it. It was the time since it first showed, and a
-- cast didn't count: a bear pressing Swipe on every global cooldown was moved off it after 3 seconds, "not cast" in the
-- log (Razorfen Downs, 28 Dec). Now, for every class's list and every rank:
--   a cast of it by you starts its patience over, and brings it back if it had stepped aside;
--   time another piece of advice was the one shown isn't counted;
--   one you've pressed that hasn't gone off yet is not "not cast": a long cast or channel, or a spell waiting for your
--     next swing (Maul, Heroic Strike), as far as the game lets Flow see it.
-- A spell that leaves something on you or the enemy (Demoralizing Roar, a heal over time) is asked for only while that's
-- missing: cast and still missing (your target is out of its reach, or the game hides it), only its first cast counts.
-- Or a cast that never lands would hold the icon for the whole fight.
E.OW_PATIENCE, E.OW_REST = 3, 12
E.OW_GAP = 1   -- two looks further apart than this: it wasn't on the icon in between (you were stunned, a hitch)
function E.OutOfPatience(shown, patience) return (shown or 0) > (patience or E.OW_PATIENCE) end
-- shown: seconds on the icon since its last cast; rest: until when it steps aside; cast: you cast it, and it's still asked
-- for; last, at: what was shown at the last look, and when; def: the rotation it's from (nil: not that kind of fight).
local ow = { shown = {}, rest = {}, cast = {} }
local function owForget()
    if not ow.def then return end
    ow.def, ow.last, ow.at = nil, nil, nil
    wipe(ow.shown) wipe(ow.rest) wipe(ow.cast)
end
-- Does this spell leave something behind that its advice waits for?
local function owLeaves(def, spell)
    if A.DebuffLasts(spell) or (def.lingers and def.lingers[spell]) then return true end
    for _, hot in ipairs(def.hots or {}) do if hot == spell then return true end end
    for _, rule in ipairs(def.overwhelmed or {}) do if rule.spell == spell and rule.kind == "buff" then return true end end
    return false
end
local function owSpent(spell) return ow.cast[spell] and owLeaves(ow.def, spell) end   -- (its one cast has counted)
-- Pressed, and not gone off yet: being cast or channelled, or waiting for your next swing.
local function owUnderWay(ctx, spell)
    if ctx.casting == spell or A.IsCurrent(spell) then return true end
    local _, _, _, name = ns.castEdge.Now()
    return name == spell
end
-- You cast this (OnOwnCast, below).
function E.OverwhelmedCast(spell)
    if not ow.def or owSpent(spell) then return end
    ow.cast[spell], ow.shown[spell], ow.rest[spell] = true, nil, nil
    if ow.last == spell then ow.last = nil end   -- (counted from here)
end
local function owReady(self, rule, ctx)
    if not rule.shift then return ruleReady(self, rule, ctx) end
    if not self:Knows(rule.spell) then return false end
    if rule.when then
        local ok, w = pcall(rule.when, ctx)
        if not (ok and w) then return false end
    end
    return not heldBack(ctx, rule)
end
-- now: the time (nil: the game's; tests give their own).
function E:Overwhelmed(ctx, def, now)
    local list = def and def.overwhelmed
    -- (26.53.84) In a group, for anyone who isn't tanking: how many are on you, not how many your tank holds.
    local many = list and ns.groupFight.OnYou(ctx, def) or 0
    if not (list and E.IsOverwhelmed(ctx.inCombat and true or false, many, def.overwhelmedAt, E.OverwhelmedOn())) then
        E.overwhelmedSaid = nil
        owForget()
        return nil
    end
    now = now or GetTime()
    ow.def = def
    for _, rule in ipairs(list) do
        local spell = rule.spell
        local resting = (ow.rest[spell] or 0) > now
        if not resting and not owReady(self, rule, ctx) then
            ow.shown[spell], ow.cast[spell] = nil, nil
        elseif not resting then
            local shown = ow.shown[spell] or 0
            if ow.last == spell and now - ow.at <= E.OW_GAP then shown = shown + (now - ow.at) end
            -- (The game is asked only as it runs out, not at every look.)
            if (ctx.casting == spell or E.OutOfPatience(shown)) and owUnderWay(ctx, spell) and not owSpent(spell) then shown = 0 end
            ow.shown[spell] = shown
            if not E.OutOfPatience(shown) then
                ow.last, ow.at = spell, now
                if E.overwhelmedSaid ~= spell then
                    E.overwhelmedSaid = spell
                    ns:Log("rotation", string.format("several on you (%d): advising %s", many, tostring(spell)))
                end
                return suggest(rule, ctx, string.format(" (%d on you)", many))
            end
            -- Shown and not pressed: the next piece of advice gets its turn.
            ow.rest[spell], ow.shown[spell] = now + E.OW_REST, nil
            ns:Log("rotation", string.format(owSpent(spell) and "several on you: %s cast, and still missing %d s later, moving on"
                or "several on you: %s shown %d s and not cast, moving on", tostring(spell), E.OW_PATIENCE))
        end
    end
    ow.last = nil
    return nil
end

-- (26.53.84) The same for a rule of the usual list that says `patience`: a spell that costs nothing of what you fight with
-- (a cat's Faerie Fire costs no energy) is always ready, so one you don't press would hide all that comes after it: 25 of
-- 39 s of a fight. Shown E.OW_PATIENCE seconds in all and not cast, it steps aside for E.OW_REST. Your cast of it, another
-- target and a new fight start it over.
E.turns = {}   -- [spell] = { shown, at, rest }
-- Pure: may this one be shown now? (Asked each time it would be, and counts that as shown.)
function E.TakeTurn(turns, spell, now)
    local t = turns[spell]
    if not t then t = { shown = 0 }; turns[spell] = t end
    if t.rest and t.rest > now then return false end
    if t.at and now - t.at <= E.OW_GAP then t.shown = t.shown + (now - t.at) end
    t.at = now
    if not E.OutOfPatience(t.shown) then return true end
    t.shown, t.at, t.rest = 0, nil, now + E.OW_REST
    return false
end
ns:On("PLAYER_TARGET_CHANGED", function() wipe(E.turns) end)
ns:On("PLAYER_REGEN_DISABLED", function() wipe(E.turns) end)
ns:Register("testAside", "rotation turns", { of = function() return E end, empty = { "turns" } })

-- (26.53.84) Nothing ready, only because your energy isn't back yet: what comes next, before you have it. The key's own
-- spell is on the icon already then, greyed; so this speaks up only for another one (Rake, while you press Claw: pressed
-- on, Claw takes the energy Rake was waiting for). Energy comes back by itself in a second or two; mana and rage don't.
E.ENERGY = 3
function E.OnEnergy() return A.Safe(UnitPowerType("player")) == E.ENERGY end
function E:WaitingFor(list, ctx, held)
    for _, rule in ipairs(list or {}) do
        if rule.target and rule.kind ~= "buff" and self:Knows(rule.spell) then
            local okW, w = true, true
            if rule.when then okW, w = pcall(rule.when, ctx) end
            local _, short = A.Usable(rule.spell)
            if okW and w and short == true and A.Cooldown(rule.spell) <= A.Latency() and A.InRange(rule.spell, "target") then
                if rule.spell == held then return nil end
                local s = suggest(rule, ctx, " (next, as soon as you have the energy)")
                s.waiting = true
                return s
            end
        end
    end
end

-- (0.35.805) By part in /flow perf: choosing the spell was 3.3 ms/s and 204 KB/s of garbage, the most
-- after buttons 3 and 4, and its row didn't say where.
local chooseMark = ns.perf.Marker("rotation: choosing the spell")
-- (0.35.956) No rotation in use (a class whose first rotation is still off): nothing to fight with, but
-- healing up after a fight is nobody's class: food, a bandage and a drink are still worked out, from an
-- empty rotation. "ON NO BUTTON though button 4 has the Rest job", 56 times on a level 1 warlock: the
-- engine stopped at "no rotation", so the buttons were never told (BuffButton.lua reads it here).
E.NO_ROTATION = {}
E.bareRuns = 0
function E:ChooseBare()
    local ok, ctx = pcall(self.Context, self)
    if not ok or type(ctx) ~= "table" then return nil end
    self.lastCtx = ctx
    E.bareRuns = E.bareRuns + 1
    if ctx.inCombat then return nil end
    return self:HealStep(ctx, E.NO_ROTATION)
end
-- A heal or a potion advised: once in the log each time it changes.
local function adviseHeal(h, ctx)
    local key = (h.spell or h.label or "item") .. (ctx.inCombat and " (in a fight)" or "")
    if key ~= E.lastEarlyLog then
        E.lastEarlyLog = key
        ns:Log("heal", string.format("suggest %s: hurt %.0f%s", key, E.hurt, ctx.hostile and ", enemy targeted" or ""))
    end
    return h
end
function E:Choose()
    local def = self:Definition()
    if not def then return self:ChooseBare() end

    chooseMark()
    pcall(T.SampleTarget, T)
    local ctx = self:Context()
    chooseMark("reading the fight")
    self.lastCtx = ctx   -- (OnDeck reads it: same moment, no second look)

    -- Stunned, feared, charmed...: break free first, if you can.
    local brk = self:BreakFree(ctx)
    chooseMark("break free")
    if brk then return brk end

    -- (26.53.104) Your healthstone or potion when it's time for it: before the plan for several, which hid it (PotionNow.lua).
    local item = self:Emergency(ctx)
    chooseMark("a potion")
    if item then return adviseHeal(item, ctx) end

    -- Several enemies on you: your class's plan for that, before the heals.
    local many = self:Overwhelmed(ctx, def)
    chooseMark("several enemies")
    if many then return many end

    -- Healing: items and spells in a fight, your recovery order out of one.
    local h = self:HealStep(ctx, def)
    chooseMark("heals")
    if h then return adviseHeal(h, ctx) end
    E.lastEarlyLog = nil

    -- Your target is casting: stop it (War Stomp when it's close).
    local int = self:Interrupt(ctx)
    chooseMark("interrupt")
    if int then return int end

    -- A curse, poison, disease or magic you can remove, on you or your group.
    local d = self:Dispel(ctx, def)
    chooseMark("cures")
    if d then return d end

    -- A new enemy, no fight yet: auto attack on first (one instant press).
    local atk = self:EngageStep(ctx)
    chooseMark("auto attack")
    if atk then return atk end

    local list = priorityFor(def, ctx)
    local i = 1
    while i <= #list do
        local rule = list[i]
        if rule.adaptive then
            -- A run of adaptive rules is a group of roughly equal options. Pick
            -- the ready one the profiler found most linked to your best fights of
            -- this type. Ties keep the written order.
            local best, bestBias
            local j = i
            while list[j] and list[j].adaptive do
                local r = list[j]
                if ruleReady(self, r, ctx) then
                    local b = ns.profiler and ns.profiler:Bias(ctx.fightType, r.spell) or 0
                    if not best or b > bestBias + 0.05 then best, bestBias = r, b end
                end
                j = j + 1
            end
            if best then
                local note = (bestBias or 0) > 0.05 and " (learned)" or nil
                return suggest(best, ctx, note)
            end
            i = j
        else
            if ruleReady(self, rule, ctx)
                and (not (rule.patience and ctx.inCombat) or E.TakeTurn(E.turns, rule.spell, GetTime())) then return suggest(rule, ctx) end
            i = i + 1
        end
    end
    -- (26.53.4) One too far off to pull holds nobody's buffs: your group's go on before what you'd open with.
    if ctx.hostile and ctx.near == false and not ctx.inCombat then
        local okG, g = pcall(self.GroupBuff, self, ctx, def)
        if okG and g then return g end
    end
    -- An enemy targeted but too far for anything: show what you'd open with,
    -- red (out of range), so the button is up as soon as you pick a target.
    if ctx.hostile then
        local far = self:FarOpener(list, ctx)
        if far then return far end
        if ctx.inCombat and E.OnEnergy() then
            local key = ns.cast and ns.cast.Held and ns.cast:Held() or nil
            local soon = self:WaitingFor(list, ctx, key and key.spell)
            if soon then return soon end
        end
    end
    -- Nothing for you to press. A friendly player targeted: your buffs for
    -- them, then a heal.
    local okF, friend = pcall(self.FriendTarget, self, ctx, def)
    if okF and friend then return friend end
    if not okF then self.lastError, self.lastErrorAt = tostring(friend), GetTime() end
    -- Else: buff your party or raid.
    return self:GroupBuff(ctx, def)
end

-- The first spell on your target that's ready but for range: your opener
-- once you're close enough. nil when one is in range, or none would do.
-- (The button tints it red while you're too far: Display.lua tintOf.)
function E:FarOpener(list, ctx)
    for _, rule in ipairs(list or {}) do
        if rule.target and rule.kind ~= "buff" and self:Knows(rule.spell) then
            local okW, w = true, true
            if rule.when then okW, w = pcall(rule.when, ctx) end
            if okW and w and self:Ready(rule.spell) and A.InRange(rule.spell, "target") == false then
                local s = suggest(rule, ctx, " (out of range)")
                s.outOfRange, s.label = true, "Out of range"
                return s
            end
        end
    end
end

-------------------------------------------------------------------------------
-- Buffing your group: the right buff on the right person
-------------------------------------------------------------------------------
-- A rotation lists who gets what (def.groupBuffs):
--   { spell, aura = { names that count } (default the spell), minutes (how
--     long it lasts; when it's due again: E.DueAt), who = fn(u) -> bool,
--     group = "blessing" (one of the group per person: the first that fits) }
--   groupBuffs.canHeal = fn() -> bool: may a friend you target be healed now? (a druid in caster form)
--   groupBuffs.canCast = fn() -> bool: may you buff others at all now? (nil: by the rule for your own, BuffCycle.lua)
-- u = { unit, name, guid, class, kind = "tank" | "healer" | "melee" | "caster" | "ranged" }.
-- Out of combat, with no enemy near targeted, not resting, and nothing else to
-- press: each buff in order, for everyone it fits who's missing it (or it's
-- running out), alive and in range: one buff for everybody, then the next. In a
-- raid your own party gets all of it first. Yourself: your own priority list.
-- Setting: "Target button buffs your group" (/flow settings).

-- What someone in your group does, for picking their buff: the role they
-- chose in the group finder first, then their class (a druid by its form).
--   assigned: UnitGroupRolesAssigned ("TANK", "HEALER", "DAMAGER", "NONE")
--   power: UnitPowerType (1 = rage, 3 = energy)
local MELEE = { WARRIOR = true, ROGUE = true, PALADIN = true, DEATHKNIGHT = true }
local CASTER = { MAGE = true, WARLOCK = true, PRIEST = true, SHAMAN = true }
function E.UnitKind(class, assigned, power)
    if assigned == "TANK" then return "tank" end
    if assigned == "HEALER" then return "healer" end
    if class == "HUNTER" then return "ranged" end
    if class == "DRUID" then
        if power == 1 then return "tank" end          -- Bear Form
        if power == 3 then return "melee" end         -- Cat Form
        return "caster"
    end
    if MELEE[class] then return "melee" end
    if CASTER[class] then return "caster" end
    return "melee"
end

-- A yes/no from the game, or `unknown` when it hides the answer. Forever can
-- hand back a "secret" true/false, and even testing one (`if checked then`)
-- errors. That stopped the target button choosing anything out of a fight
-- whenever you were in a group (0.35.123).
function E.Yes(v, unknown)
    v = A.Safe(v)
    if v == nil then return unknown end
    return v and true or false
end
-- Too far to buff? Only when the game plainly says it checked and you're out
-- of range; when it won't say, they count as near (the cast checks range).
function E.TooFar(inRange, checked)
    return E.Yes(checked, false) and E.Yes(inRange, true) == false
end

-- Pure: can you reach this person of your group now? (The game's answers in, as E.Yes gives them.)
function E.Reachable(there, you, online, dead, seen, friend, far)
    return (there and not you and online and not dead and seen and friend and not far) and true or false
end
-- Your party or raid, without you: only people you can buff now (online,
-- alive, near enough to see, friendly). Anything the game hides counts in
-- their favour; the cast itself is checked before Flow suggests it.
function E.GroupUnits()
    local out = {}
    local raid = IsInRaid and IsInRaid()
    local n = raid and GetNumGroupMembers() or (GetNumSubgroupMembers and GetNumSubgroupMembers() or 0)
    local Yes = E.Yes
    local mine = raid and E.SubgroupNow(n) or nil
    for i = 1, n do
        local unit = (raid and "raid" or "party") .. i
        if E.Reachable(Yes(UnitExists(unit), true), Yes(UnitIsUnit(unit, "player"), false),
            Yes(UnitIsConnected(unit), true), Yes(UnitIsDeadOrGhost(unit), false),
            Yes(UnitIsVisible(unit), true), Yes(UnitIsFriend("player", unit), true), E.TooFar(UnitInRange(unit))) then
            local _, class = UnitClass(unit)
            class = A.Safe(class)
            local assigned = A.Safe(UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit)) or "NONE"
            out[#out + 1] = { unit = unit, name = A.Safe(UnitName(unit)) or unit, guid = A.Safe(UnitGUID(unit)),
                              class = class, kind = E.UnitKind(class, assigned, A.Safe(UnitPowerType(unit))),
                              rest = mine and not mine[i] or nil }
        end
    end
    return out
end
-- In a raid: who's in your own party ({ [raid number] = true }; nil: the game won't say).
function E.SubgroupNow(n)
    if not GetRaidRosterInfo then return nil end
    local sub, me = {}, nil
    for i = 1, n do
        local ok, _, _, party = pcall(GetRaidRosterInfo, i)
        sub[i] = ok and A.Safe(party) or nil
        if E.Yes(UnitIsUnit("raid" .. i, "player"), false) then me = sub[i] end
    end
    if not me then return nil end
    local out = {}
    for i = 1, n do out[i] = sub[i] == me or nil end
    return out
end

-- Is one of these buffs on the unit? true/false and seconds left, or nil
-- when the game won't say (then Flow goes by what it cast: E.buffMemory).
local function auraOn(unit, names)
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
        for i = 1, 40 do
            local n, _, _, _, _, e = UnitBuff(unit, i)
            if not n then return false, 0 end
            if names[n] then return true, (e and e > 0) and (e - GetTime()) or math.huge, n end
        end
        return false, 0
    end
    for i = 1, 40 do
        local how, n, e = A.AuraAt(unit, i, "HELPFUL")
        if how == "refused" then return nil end
        if how == "over" then return false, 0 end
        if n == nil then return nil end
        if names[n] then
            return true, (e and e > 0) and (e - GetTime()) or math.huge, n
        end
    end
    return false, 0
end
E.AuraOn = auraOn   -- (up, seconds left, the name that matched; nil when the game hides it)

-- guid -> { [spell] = when you cast it on them } (from the target button).
E.buffMemory = {}

-- "A more powerful spell is already active" (0.35.246): someone has a
-- stronger buff than yours, of a kind Flow can't tell from their buffs (a
-- higher rank, another class's, or their buffs are hidden). Flow kept
-- offering yours. Now the game's refusal is remembered for that person and
-- spell, and the next buff (or person) comes up. Asked again after a while:
-- the stronger one runs out.
E.BOUNCE_SECONDS = 300
E.bounced = {}   -- [their guid, or name] = { [spell] = when the game refused it }
-- Pure: is this the game's "a more powerful spell is already active"?
function E.IsBounce(msg, want)
    if type(msg) ~= "string" then return false end
    return (want ~= nil and msg == want) or msg:lower():find("more powerful spell", 1, true) ~= nil
end
-- Pure: the step refused was a buff or heal over time on someone else: note it.
function E.NoteBounce(s, now, store)
    if not (s and s.spell and s.unit and s.unit ~= "player") then return false end
    local who = s.guid or s.target
    if not who then return false end
    store[who] = store[who] or {}
    store[who][s.spell] = now
    return true
end
function E.Bounced(u, spell, now, store)
    store = store or E.bounced
    local who = u and (u.guid or u.name)
    local at = who and store[who] and store[who][spell]
    return at ~= nil and (now - at) < E.BOUNCE_SECONDS
end

E.groupRead = { read = 0, hidden = 0 }
-- Pure: the line for the diagnostics.
function E.GroupReadText(r, bounces)
    return string.format("buffs on others: read from the game %d time(s), hidden %d time(s) (then by what you cast on them); \"a more powerful spell\" remembered for %d person(s)",
        r.read or 0, r.hidden or 0, bounces or 0)
end
function E.GroupReadLine()
    local n = 0
    for _ in pairs(E.bounced) do n = n + 1 end
    return E.GroupReadText(E.groupRead, n)
end
-- (26.53.283) A buff on somebody else is about to run out: one rule for the key that casts it again, for the sign on their nameplate (PlateBuffs.lua) and for every
-- class. A tenth of its length, since you have to see it, walk over and cast; never less than half a minute nor more than two.
E.DUE_SHARE, E.DUE_LEAST, E.DUE_MOST = 0.1, 30, 120
function E.Lasts(rule) return (rule.minutes or 5) * 60 end
-- Pure: -> seconds left from which on it's due. (rule.rebuff: a heal over time says its own.)
function E.DueAt(rule) return rule.rebuff or math.max(E.DUE_LEAST, math.min(E.DUE_MOST, E.Lasts(rule) * E.DUE_SHARE)) end
-- Has this person got it, and isn't it about to run out (E.DueAt)?
--   read(unit, names) -> up, left (or nil: unknown); defaults to the game.
function E.GroupCovered(u, rule, now, read)
    -- The game refused it a moment ago ("A more powerful spell is already
    -- active"): they're covered, by something stronger than yours.
    if E.Bounced(u, rule.spell, now) then return true end
    -- (26.53.4) Cast on them a moment ago: they have it, though the game's list may not say so yet, or the next
    -- press would go on the same person again.
    local m = u.guid and E.buffMemory[u.guid] and E.buffMemory[u.guid][rule.spell]
    if m and now - m >= 0 and now - m < ns.buffCycle.JUST then return true end
    local names = {}
    for _, n in ipairs(rule.aura or { rule.spell }) do names[n] = true end
    local up, left = (read or auraOn)(u.unit, names)
    local due = E.DueAt(rule)
    -- (0.35.956) What the answer went by, counted for the diagnostics ("your buffs"): their buffs as the
    -- game showed them, or, where it won't say, what you cast on them yourself.
    local R = not read and E.groupRead or nil
    if up ~= nil then
        if R then R.read = R.read + 1 end
        return up and left > due
    end
    if R then R.hidden = R.hidden + 1 end
    return m ~= nil and (now - m) < (E.Lasts(rule) - due)
end

-- May you cast your buffs on others now? -> true, false, or why not in words. (26.53.4: by the one rule for your own
-- buffs, whatever your class: BuffCycle.lua BC.Held. A fight and an enemy targeted are E.GroupHeld's.)
function E.GroupCan(list)
    if not list then return true end
    local held = ns.buffCycle.OthersHeld(nil)   -- (26.53.296: and while you ride, which holds none of yours)
    if held then return held end
    if list.canCast then return list.canCast() and true or false end
    return true
end
-- Pure: why Flow isn't buffing your group right now (nil: it is looking). canCast: E.GroupCan's answer.
-- ctx.near == false: the enemy you target is too far to pull.
function E.GroupHeld(list, on, ctx, resting, canCast)
    if not list then return "Flow has no buffs for others for your class yet" end
    if on == false then return "turned off (Flow Settings: Target button buffs your group)" end
    if ctx.inCombat then return "you're in a fight" end
    if ctx.hostile and ctx.near ~= false then return "an enemy is targeted" end
    if resting then return "you're in a city or an inn (Flow doesn't buff there)" end
    if canCast == false then return "you're in a form that can't cast them" end
    if type(canCast) == "string" then return canCast end
    return nil
end
-- Who wants which of your buffs: { [i] = { [rule] = true } } for units[i] (a "group" gives each person only its first fit).
function E:GroupWants(list, units)
    local wants = {}
    for i, u in ipairs(units or {}) do
        local done, w = {}, {}
        for _, rule in ipairs(list or {}) do
            if not (rule.group and done[rule.group]) and self:Knows(rule.spell) and rule.who(u) then
                if rule.group then done[rule.group] = true end
                w[rule] = true
            end
        end
        wants[i] = w
    end
    return wants
end

-- For the diagnostics ("rot why"): what Flow sees of your group's buffs, a
-- line for each person and buff. Only in a group.
function E:GroupWhy(ctx, def)
    if not (IsInGroup and IsInGroup()) then return {} end
    local list = def and def.groupBuffs
    local out = { "group buffs (on the key of the button with Buffs, out of a fight):" }
    local held = E.GroupHeld(list, ns.db.rotation.groupBuffs, ctx, E.Resting(), E.GroupCan(list))
    if held then out[#out + 1] = "  held: " .. held end
    if not list then return out end
    local units = E.GroupUnits()
    local total = (GetNumGroupMembers and GetNumGroupMembers() or 1) - 1
    out[#out + 1] = string.format("  %d other(s) in the group, %d near enough, alive and online", total, #units)
    local now = GetTime()
    for _, u in ipairs(units) do
        for _, rule in ipairs(list) do
            local state = self:GroupState(u, rule, now)
            if state == "missing" then state = "MISSING: the key gives it" end
            out[#out + 1] = string.format("  %s (%s, %s) %s: %s", tostring(u.name), tostring(u.class), tostring(u.kind), rule.spell, state)
        end
    end
    return out
end

-- One person and one of your buffs for others: "missing", or why not (in words).
function E:GroupState(u, rule, now)
    if not self:Knows(rule.spell) then return "you don't know it" end
    if not rule.who(u) then return "not for them" end
    if E.Bounced(u, rule.spell, now) then return "has a more powerful one (the game refused yours)" end
    if E.GroupCovered(u, rule, now) then return "has it" end
    if ns.buffCycle.Skipped(u, rule.spell, now) then return "missing, out of reach a moment ago" end
    if not self:Ready(rule.spell, u.unit) then return "missing, can't cast now (range, mana or sight)" end
    return "missing"
end

-- (0.35.694) For the button that buffs your group, under its tooltip: each person and your buffs for
-- them, short. "There was a stronger buff on some of the members, so it wasn't exactly clear why":
-- "has a stronger one" is the game's own answer (it refused your cast: "a more powerful spell is
-- already active"), and "has it" counts the stronger kinds a rule names (Gift of the Wild for Mark).
-- Pure: lines from { { name, states = { { spell, state } } } }.
function E.GroupShortLines(people)
    local out = {}
    for _, p in ipairs(people or {}) do
        local parts = {}
        for _, s in ipairs(p.states or {}) do
            if s.state ~= "not for them" and s.state ~= "you don't know it" then
                local word = (s.state == "missing" and "|cffff9933missing|r")
                    or (s.state == "has it" and "|cff66ff66has it|r")
                    or (s.state:find("more powerful", 1, true) and "|cff66ff66has a stronger one|r")
                    or "|cffaaaaaaout of reach|r"
                parts[#parts + 1] = s.spell .. " " .. word
            end
        end
        if #parts > 0 then out[#out + 1] = tostring(p.name) .. ": " .. table.concat(parts, ", ") end
    end
    return out
end
function E:GroupShort(def)
    if not (IsInGroup and IsInGroup()) then return {} end
    local list = def and def.groupBuffs
    if not list then return {} end
    local now, people = GetTime(), {}
    for _, u in ipairs(E.GroupUnits()) do
        local states = {}
        for _, rule in ipairs(list) do states[#states + 1] = { spell = rule.spell, state = self:GroupState(u, rule, now) } end
        people[#people + 1] = { name = u.name, states = states }
    end
    return E.GroupShortLines(people)
end

-- (26.53.4) Pure: the next press of your group's buffs. units: E.GroupUnits'; wants: E:GroupWants'; covered(u, rule);
-- ready(rule, u): may it go on them now? One buff for everybody, then the next buff; in a raid your own party (not
-- u.rest) gets all of them before anybody else. -> rule, u (nil: nobody), and everyone who still lacks one, by name
function E.GroupNext(list, units, wants, covered, ready)
    local first, on, lacks, named = nil, nil, {}, {}
    for pass = 1, 2 do
        for _, rule in ipairs(list) do
            for i, u in ipairs(units) do
                if (u.rest and 2 or 1) == pass and wants[i][rule] and not covered(u, rule) and ready(rule, u) then
                    if not first then first, on = rule, u end
                    if not named[i] then named[i] = true; lacks[#lacks + 1] = u.name end
                end
            end
        end
    end
    return first, on, lacks
end
-- Your group's buffs stop at this share of your mana (hidden: with a heal of yours out of reach): yours come first,
-- and a drink is on the key by then if you carry one. E.groupStop says so while it does.
E.GROUP_MANA = 0.3
-- Pure: names: who still lacks one. -> words
function E.GroupStopText(names)
    local n = #names
    local who = n == 0 and "nobody" or n == 1 and tostring(names[1]) or n == 2 and (names[1] .. " and " .. names[2])
        or string.format("%s, %s and %d more", names[1], names[2], n - 2)
    return "low on mana: your group's buffs wait (" .. who .. " still " .. (n == 1 and "lacks" or "lack") .. " one)"
end

local groupCache   -- { at, s }: reading 40 people's buffs 10 times a second is too much
function E:GroupBuff(ctx, def, now)
    local list = def and def.groupBuffs
    -- (The self-tests pass a time of their own: nothing of theirs is logged.)
    local testing = now ~= nil
    local held = E.GroupHeld(list, ns.db.rotation.groupBuffs, ctx, E.Resting(), E.GroupCan(list))
    -- (0.35.690) "I'm in a group, and it's not showing me to do the buffs on the team": why not, once
    -- each time the reason changes, in a real group. A fight or an enemy targeted come and go all the
    -- time and say nothing new.
    if held and not testing and IsInGroup and IsInGroup() and held ~= "you're in a fight" and held ~= "an enemy is targeted"
        and held ~= E.lastGroupHeld then
        E.lastGroupHeld = held
        ns:Log("group", "group buffs held: " .. held)
    elseif not held then
        E.lastGroupHeld = nil
    end
    if held then E.groupStop = nil return nil end
    now = now or GetTime()
    if groupCache and now - groupCache.at < 1 then return groupCache.s end
    local units = E.GroupUnits()
    local wants = self:GroupWants(list, units)
    local s
    local rule, u, lacks = E.GroupNext(list, units, wants, function(x, r) return E.GroupCovered(x, r, now) end,
        function(r, x) return not ns.buffCycle.Skipped(x, r.spell, now) and self:Ready(r.spell, x.unit) end)
    local was = E.groupStop
    E.groupStop = nil
    if rule then
        local share = E.ManaShare()
        if E.CanSpare(share, share == nil and E.CantAfford(def), E.GROUP_MANA) then
            s = { spell = rule.spell, kind = "buff", unit = u.unit, target = u.name, guid = u.guid,
                  fightType = ctx.fightType,
                  reason = string.format("%s for %s (%s): missing or running out", rule.spell, u.name, u.kind) }
        else
            E.groupStop = E.GroupStopText(lacks)
            -- (Said in chat once, when it stops with people left: a silent key looks like everybody has them.)
            if not was and not testing and now - (E.groupStopSaid or -math.huge) > 120 then
                E.groupStopSaid = now
                ns:Print(E.groupStop)
            end
        end
    end
    groupCache = { at = now, s = s }
    -- For "is it buffing correctly in a group?": each new suggestion, once,
    -- with how many are in the group (the log is in the diagnostics). Only in
    -- a real group: the self-tests run this with made-up members.
    local grouped = (not testing and IsInGroup and IsInGroup()) and true or false
    local what
    if grouped then what = s and (s.spell .. ">" .. tostring(s.target)) or (#units > 1 and "none" or nil) end
    if what and what ~= E.lastGroupLog then
        E.lastGroupLog = what
        ns:Log("group", s and string.format("group buff: %s on %s (%s), %d in the group", s.spell, tostring(s.target), tostring(s.unit), #units)
            or string.format("group buffs: everyone covered (%d in the group)", #units))
    end
    return s
end
function E.ClearGroupCache() groupCache = nil end

-------------------------------------------------------------------------------
-- A friendly player you have targeted (0.35.193)
-------------------------------------------------------------------------------
-- "When targeting friendly non-group players it would be nice to have
-- suggested spells for friendlies: I can give Mark and Thorns, so those show,
-- and if I cast through those the target button becomes heal; or if in combat
-- and their health is low, heal."
--
-- Out of a fight of your own, with a living friendly player targeted (in
-- your group or not), and not in an inn or city: your buffs for others
-- (def.groupBuffs, every one of them: you picked this person), then a heal.
-- Hurt and in a fight comes first. Their health is one of the things WoW:
-- Forever may hide; then Flow goes by whether they're in a fight (heal
-- them), and out of one puts a heal over time on them once.
-- Mana sense: buffs for others only with half your mana or more, heals with
-- a quarter (where the game shows your mana; where it doesn't, as long as
-- none of your own heals is out of reach).
E.FRIEND_HURT = 0.9
E.FRIEND_MANA = 0.5
E.FRIEND_HEAL_MANA = 0.25

-- Pure: can you spare the mana? share: your mana's share (nil: hidden);
-- cantAfford: one of your heals is out of reach; floor: the share to keep.
function E.CanSpare(share, cantAfford, floor)
    if share ~= nil then return share >= (floor or 0) end
    return cantAfford ~= true
end

-- Pure: what the key does for a friendly player.
--   f: { hurt = true | false | nil (the game won't say), inCombat = theirs }
--   buffs: { { spell, covered } }: your buffs for others you could cast now, in order
--   heal: { hot = a heal over time not on them yet, direct = your quick heal } (either may be nil)
--   spareBuff, spareHeal: you have the mana for each kind
-- -> { spell, kind = "buff" | "heal", why } or nil
function E.FriendStep(f, buffs, heal, spareBuff, spareHeal)
    if not f then return nil end
    local function healStep(why, hotOnly)
        if not (heal and spareHeal) then return nil end
        if heal.hot then return { spell = heal.hot, kind = "heal", why = why } end
        if heal.direct and not hotOnly then return { spell = heal.direct, kind = "heal", why = why } end
        return nil
    end
    if f.hurt == true and f.inCombat then
        local h = healStep("hurt in a fight")
        if h then return h end
    end
    if spareBuff then
        for _, b in ipairs(buffs or {}) do
            if not b.covered then return { spell = b.spell, kind = "buff", why = "missing" } end
        end
    end
    if f.hurt == true then return healStep("hurt") end
    if f.hurt == nil then
        if f.inCombat then return healStep("in a fight") end
        return healStep("top up", true)   -- (their health is hidden: one heal over time, no more)
    end
    return nil
end

-- Why, in words, for the icon's tooltip.
function E.FriendReason(pick, name)
    name = name or "your target"
    if pick.kind == "buff" then return string.format("%s for %s (your target): missing or running out", pick.spell, name) end
    if pick.why == "hurt in a fight" then return string.format("%s on %s: hurt, and in a fight", pick.spell, name) end
    if pick.why == "hurt" then return string.format("%s on %s: they're hurt", pick.spell, name) end
    if pick.why == "in a fight" then return string.format("%s on %s: in a fight (the game hides their health)", pick.spell, name) end
    return string.format("%s on %s: a heal over time (the game hides their health)", pick.spell, name)
end

local friendCache   -- { guid, at, s }: asked ten times a second
function E:FriendTarget(ctx, def, now)
    if ns.db.rotation.friendTarget == false or not def then return nil end
    if ctx.inCombat or ctx.hostile then return nil end
    -- (0.35.729) In a city or an inn too, but only your buffs: you picked this person ("I'll target a
    -- friendly character that's not in my group and I want to cast ... a buff"). No heals there: a heal
    -- over time on everyone you click in town is too much.
    local resting = E.Resting() and true or false
    local list = def.groupBuffs
    -- (26.53.4: your buffs by the rule for your own, from the form you fight in too; a heal as before.)
    local buffsNow = E.GroupCan(list) == true
    local healsNow = not (list and list.canHeal and not list.canHeal())
    if not (buffsNow or healsNow) then return nil end
    local Yes = E.Yes
    if not (Yes(UnitExists("target"), false) and Yes(UnitIsPlayer("target"), false)) then return nil end
    if Yes(UnitIsUnit("target", "player"), false) or not Yes(UnitIsFriend("player", "target"), false)
        or Yes(UnitIsDeadOrGhost("target"), false) or not Yes(UnitIsConnected("target"), true) then return nil end
    now = now or GetTime()
    local guid = A.Safe(UnitGUID("target"))
    if friendCache and friendCache.guid == guid and now - friendCache.at < 0.5 then return friendCache.s end
    local name = A.Safe(UnitName("target")) or "your target"
    local hp, max = A.Safe(UnitHealth("target")), A.Safe(UnitHealthMax("target"))
    local hurt
    if type(hp) == "number" and type(max) == "number" and max > 0 then hurt = (hp / max) < E.FRIEND_HURT end
    local f = { hurt = hurt, inCombat = Yes(UnitAffectingCombat("target"), false) }
    local u = { unit = "target", guid = guid, name = name }
    local buffs = {}
    for _, rule in ipairs(list or {}) do
        if self:Knows(rule.spell) then
            local covered = E.GroupCovered(u, rule, now)
            if covered or self:Ready(rule.spell, "target") then buffs[#buffs + 1] = { spell = rule.spell, covered = covered } end
        end
    end
    local heal = {}
    for _, hot in ipairs(def.hots or {}) do
        local lasts = (def.hotDuration and def.hotDuration[hot]) or 12
        if not heal.hot and self:Knows(hot) and self:Ready(hot, "target")
            and not E.GroupCovered(u, { spell = hot, minutes = lasts / 60, rebuff = 2 }, now) then
            heal.hot = hot
        end
    end
    local direct = ns.cast and ((ns.cast.AnyHeal and ns.cast:AnyHeal()) or (ns.cast.HealSpell and ns.cast:HealSpell()))
    if direct and self:Ready(direct, "target") then heal.direct = direct end
    local share, cant = E.ManaShare(), E.CantAfford(def)
    local pick = E.FriendStep(f, buffs, heal, buffsNow and E.CanSpare(share, cant, E.FRIEND_MANA),
        healsNow and (not resting) and E.CanSpare(share, cant, E.FRIEND_HEAL_MANA))
    local s
    if pick then
        s = { spell = pick.spell, kind = pick.kind, unit = "target", target = name, guid = guid,
              fightType = ctx.fightType, reason = E.FriendReason(pick, name) }
    end
    friendCache = { guid = guid, at = now, s = s }
    return s
end
function E.ClearFriendCache() friendCache = nil end

-- (0.35.729) Your buffs, when a friendly player is targeted. "I'll target a friendly character that's
-- not in my group and I want to cast ... a buff, and it shows up in my easy buttons and I hit it and it
-- just keeps casting on me over and over ... it should still allow it to cast on me as a refresh, but
-- if I have a friendly targeted, it should cast a buff on them." The button that shows your buffs
-- (BuffButton.lua) cast them on you whoever you targeted, and kept offering the refresh. Now a buff you
-- can give others (def.groupBuffs) that your target lacks goes on them; once they have it, the button
-- is yours again (your own buff, or its refresh).
-- Pure: step: your own buff now (nil: none); missing: your buffs for others the target lacks and you
-- can cast on them, in order; name: theirs. -> the step to show
function E.BuffForFriend(step, missing, name)
    if type(missing) ~= "table" or #missing == 0 then return step end
    local spell = missing[1]
    for _, m in ipairs(missing) do if step and m == step.spell then spell = m end end   -- (the same buff, if it's one)
    return { spell = spell, kind = "buff", unit = "target", target = name,
             reason = string.format("%s for %s (your target): missing or running out. Once they have it, it's yours to refresh", spell, tostring(name or "your target")) }
end
-- Your target, if it's a friendly player you could buff now (not you). -> { unit, guid, name } or nil
function E.FriendlyPlayer()
    local Yes = E.Yes
    if InCombatLockdown() then return nil end
    if not (Yes(UnitExists("target"), false) and Yes(UnitIsPlayer("target"), false)) then return nil end
    if Yes(UnitIsUnit("target", "player"), false) or not Yes(UnitIsFriend("player", "target"), false)
        or Yes(UnitIsDeadOrGhost("target"), false) or not Yes(UnitIsConnected("target"), true) then return nil end
    return { unit = "target", guid = A.Safe(UnitGUID("target")), name = A.Safe(UnitName("target")) or "your target" }
end
function E:BuffForTarget(step, def, now)
    if ns.db.rotation.friendTarget == false or not def then return step end
    local list = def.groupBuffs
    if not list or E.GroupCan(list) ~= true then return step end
    local u = E.FriendlyPlayer()
    if not u then return step end
    now = now or GetTime()
    local missing = {}
    for _, rule in ipairs(list) do
        if self:Knows(rule.spell) and not E.GroupCovered(u, rule, now) and not ns.buffCycle.Skipped(u, rule.spell, now) and self:Ready(rule.spell, "target") then
            missing[#missing + 1] = rule.spell
        end
    end
    return E.BuffForFriend(step, missing, u.name)
end

-------------------------------------------------------------------------------
-- Removing curses, poisons, diseases and magic
-------------------------------------------------------------------------------
-- A rotation lists what it can remove (def.dispels, in order of preference):
--   { spell, types = { Curse = true, Poison = true, ... } }
--   dispels.canCast = fn() -> bool (a druid in caster form)
-- You first, then your group's tank, healers and everyone else, alive and in
-- range. Out of combat always (the key casts it). In a fight only for a
-- healer, and only for someone else: the icon shows it (the key can't change
-- mid-fight), so it never pushes your attacks off the icon for a poison on you.

-- Debuff types on a unit, from the game: { Curse = "Curse of Weakness", ... },
-- or nil if the game won't say (hidden in a fight on some clients).
-- (0.35.737) What reading your poisons and curses gave, for the diagnostics: "I had poison on me, and
-- then I got out of combat and all of my buttons disappeared." Was it seen at all? E.debuffRead.
E.debuffRead = { ok = 0, failed = 0, hidden = 0 }
local function debuffTypes(unit)
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return nil end
    local out = {}
    local mine = unit == "player"
    for i = 1, 40 do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL")
        if not ok then
            if mine then E.debuffRead.failed = E.debuffRead.failed + 1 end
            return nil
        end
        if not a then break end
        local kind = A.Safe(a.dispelName)
        -- (A kind the game hides: Safe gives nil for something that's there. Tested in a pcall: a hidden
        -- value can't be compared.)
        if mine and kind == nil then
            local okH, there = pcall(function() return a.dispelName ~= nil end)
            if not okH or there then E.debuffRead.hidden = E.debuffRead.hidden + 1 end
        end
        if kind and kind ~= "" and not out[kind] then out[kind] = A.Safe(a.name) or kind end
    end
    if mine then
        E.debuffRead.ok = E.debuffRead.ok + 1
        local kinds = {}
        for kind in pairs(out) do kinds[#kinds + 1] = kind end
        if #kinds > 0 then
            table.sort(kinds)
            E.debuffRead.lastSeen, E.debuffRead.lastAt = table.concat(kinds, ", "), date("%H:%M:%S")
        end
    end
    return out
end
E._debuffTypes = debuffTypes

-- The first spell you know that removes one of these types: spell, type, debuff name.
function E.DispelFor(dispels, types, knows)
    for _, rule in ipairs(dispels or {}) do
        if knows(rule.spell) then
            for kind in pairs(rule.types) do
                if types[kind] then return rule.spell, kind, types[kind] end
            end
        end
    end
end

local ORDER = { tank = 1, healer = 2 }
local dispelCache
function E:Dispel(ctx, def, now, read)
    local list = def and def.dispels
    if not list or (list.canCast and not list.canCast()) then return nil end
    if ctx.inCombat and ctx.role ~= "heal" then return nil end
    now = now or GetTime()
    if not read and dispelCache and now - dispelCache.at < 0.5 then return dispelCache.s end
    local units = {}
    if not ctx.inCombat then units[1] = { unit = "player", name = "you", kind = "self" } end
    local group = E.GroupUnits()
    table.sort(group, function(a, b) return (ORDER[a.kind] or 3) < (ORDER[b.kind] or 3) end)
    for _, u in ipairs(group) do units[#units + 1] = u end
    local s
    for _, u in ipairs(units) do
        local types = (read or debuffTypes)(u.unit)
        local spell, kind, what = nil, nil, nil
        if types then spell, kind, what = E.DispelFor(list, types, function(sp) return self:Knows(sp) end) end
        if spell and self:Ready(spell, u.unit) then
            s = { spell = spell, kind = "buff", unit = u.unit, target = u.unit ~= "player" and u.name or nil,
                  fightType = ctx.fightType,
                  reason = string.format("%s on %s: %s (%s)", spell, u.name, kind:lower(), tostring(what)) }
            break
        end
    end
    if not read then dispelCache = { at = now, s = s } end
    return s
end
function E.ClearDispelCache() dispelCache = nil end

-- Remember who got what (some clients hide other people's buffs), and look
-- again at once after any cast of yours.
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellId)
    if unit ~= "player" then return end
    groupCache, dispelCache = nil, nil
    E.ClearFriendCache()
    local s = E.current
    if not (s and s.guid and s.unit) then return end
    local name = A.SpellInfo(A.Safe(spellId) or 0)
    if name == s.spell then
        E.buffMemory[s.guid] = E.buffMemory[s.guid] or {}
        E.buffMemory[s.guid][s.spell] = GetTime()
    end
end)
ns:On("GROUP_ROSTER_UPDATE", function() groupCache = nil end)
ns:On("UI_ERROR_MESSAGE", function(_, msg)
    if not E.IsBounce(A.Safe(msg), _G.SPELL_FAILED_AURA_BOUNCED) then return end
    local s = E.current
    if E.NoteBounce(s, GetTime(), E.bounced) then
        groupCache = nil
        E.ClearFriendCache()
        ns:Log("group", string.format("%s on %s: the game says a more powerful spell is active; not offered again for %d min",
            tostring(s.spell), tostring(s.target), E.BOUNCE_SECONDS / 60))
    end
end)

-- Diagnostics for /flow rot why: why each rule is or isn't suggested.
function E:Explain()
    local out = {}
    local def = self:Definition()
    if not def then
        local _, class = UnitClass("player")
        local held = ns:Get("rotation", class or "")
        if held and held.untested then
            return { "Flow has a first rotation for your class, " .. E.UNTESTED .. ". It's off: turn on \""
                .. E.FIRST_GUESS_LABEL .. "\" in Flow HUD (/flow hud), Buttons, Key rules, to try it." }
        end
        return { "No rotation registered for your class." }
    end
    local n = 0
    for _ in pairs(known) do n = n + 1 end
    out[#out + 1] = string.format("Known spells: %d. Last error: %s", n, tostring(self.lastError or "none"))
    -- The target button: how its cooldown was drawn (readable, duration, hidden
    -- or none) and its tint (grey: can't cast now, red: out of range).
    out[#out + 1] = string.format("Button: cooldown %s, tint %s, out of range %s", tostring(self.cooldownShown or "?"), tostring(self.buttonTint or "none"), self.buttonFar and "yes (the red flash)" or "no")
    local ok, ctx = pcall(self.Context, self)
    if not ok then
        out[#out + 1] = "Context failed: " .. tostring(ctx)
        return out
    end
    out[#out + 1] = string.format("Fight type %s, hostile target %s, in combat %s, health %s/%s",
        ctx.fightType, tostring(ctx.hostile), tostring(ctx.inCombat), tostring(ctx.hp), tostring(ctx.maxHp))
    out[#out + 1] = string.format("Enemies: %d in your fight, %s on you; in a group %s, someone else tanks %s; not behind your target: %s", ctx.attackers,
        tostring(ctx.onYou or "?"), tostring(ctx.inGroup), tostring(ns.groupFight.Tanked(ctx)), tostring(ns.groupFight.notBehind))
    local H = E.HURT
    out[#out + 1] = string.format("Hurt estimate: %.0f s of hits (heals out of a fight at %d+, big heal at %d+; in a fight HoT at %d+, heal at %d+); an enemy on you now: %s",
        E.hurt, H.outStart, H.outBig, H.inHot, H.inHeal, tostring(E.BeingHit()))
    do
        local okD, drink = pcall(self.DrinkWhy, self, ctx)
        out[#out + 1] = okD and drink or ("Drink: " .. tostring(drink))
        local BI = ns.buffItems
        local okF, food = pcall(function() return BI and BI.FoodWhy and BI.FoodWhy() end)
        if food or not okF then out[#out + 1] = okF and food or ("Well Fed food: " .. tostring(food)) end
    end
    local okT, own = pcall(function() return ns.tankHeal.Why(def) end)
    if own then out[#out + 1] = okT and own or ("Heals on yourself: " .. tostring(own)) end
    local hl = E._health or {}
    out[#out + 1] = string.format("Full-health check: your health changed %d time(s) out of a fight this session, and cleared the estimate %d time(s). Auto attack at the pull: %s; swinging now: %s",
        hl.out or 0, hl.cleared or 0, E.AutoAttackOn() and "on" or "off", tostring(A.Swinging()))
    local s = self.current
    out[#out + 1] = "Suggesting now: " .. (s and ((s.spell or s.label or "?") .. " (" .. tostring(s.reason) .. ")") or "nothing")
    for _, rule in ipairs(priorityFor(def, ctx)) do
        local state
        if not known[rule.spell] then
            state = "not known (skipped)"
        else
            local okW, w = pcall(function() return not rule.when or rule.when(ctx) end)
            local usable = A.Usable(rule.spell)
            if not okW then state = "condition error: " .. tostring(w)
            elseif not w then state = "condition not met"
            elseif not usable then state = "not usable now (mana/requirements)"
            elseif A.Cooldown(rule.spell) > A.Latency() then state = "on cooldown"
            elseif rule.target and not A.InRange(rule.spell, "target") then state = "out of range"
            else state = "READY" end
            local buttons = self.ButtonsFor and #self:ButtonsFor(rule.spell) or 0
            if buttons == 0 then state = state .. ", NOT on your action bars (can't glow)" end
        end
        out[#out + 1] = "  " .. rule.spell .. ": " .. state
    end
    local okG, group = pcall(self.GroupWhy, self, ctx, def)
    if okG then for _, l in ipairs(group) do out[#out + 1] = l end end
    return out
end


-- What's on deck: the next spells after the current one, in your priority
-- order, among those whose condition holds right now (their cooldowns may
-- still be running: that's the "future"). As things change (a seal running
-- out, a target getting low) they move up and down. { {spell, cd} ... }
function E:OnDeck(n, current)
    local def, ctx = self:Definition(), self.lastCtx
    if not (def and ctx) then return {} end
    local out, seen = {}, { [current or ""] = true }
    for _, rule in ipairs(priorityFor(def, ctx)) do
        local s = rule.spell
        if not seen[s] and self:Knows(s) and s ~= "Attack" and s ~= "Auto Attack" then
            local okW, w = true, true
            if rule.when then okW, w = pcall(rule.when, ctx) end
            if okW and w then
                seen[s] = true
                out[#out + 1] = { spell = s, cd = A.Cooldown(s), kind = rule.kind or "damage", reason = rule.reason }
                if #out >= n then break end
            end
        end
    end
    return out
end
-- What to press now. Also remembered as E.current so the profiler can tell
-- whether you followed the suggestion.
-- What the advice was `lookback` seconds before `now`: an instant cast lands
-- and the advice moves on in the same moment, so a cast is judged against
-- what was showing when you pressed (Choices.lua). Pure: values in.
function E.AdviceBack(current, before, changedAt, now, lookback)
    if changedAt and now - changedAt < lookback then return before end
    return current
end
local function adviceName(s) return s and (s.spell or s.label or s.item) or nil end
function E.AdviceAt(now, lookback)
    return E.AdviceBack(adviceName(E.current), E.adviceBefore, E.adviceChangedAt, now, lookback)
end

function E:Evaluate()
    local s = self:Choose()
    chooseMark("your rotation, a friend, group buffs")   -- (whatever Choose did after its last part)
    local was, new = adviceName(self.current), adviceName(s)
    if was ~= new then self.adviceBefore, self.adviceChangedAt = was, GetTime() end
    self.current = s
    ns.potionNow.NoteShown(s, self.lastCtx, GetTime())
    return s
end

-------------------------------------------------------------------------------
-- Setup and slash commands
-------------------------------------------------------------------------------

ns:OnLoad(function(saved)
    local r = saved.rotation
    if r.enabled == nil then r.enabled = true end
    if r.locked == nil then r.locked = true end
    r.overheal = r.overheal or 0.05   -- tolerate up to 5% overheal
    r.panicPct = r.panicPct or 0.15   -- always heal below 15% in combat
end)

ns:On("SPELLS_CHANGED", function() E:RefreshSpells() end)
ns:On("PLAYER_LOGIN", function() E:RefreshSpells() end)
-- (As early as the game gives them, for whatever is set up in the first frame.)
ns:Register("firstUp", "the spells you know", { order = 5, free = true, run = function()
    if E:KnownCount() == 0 then E:RefreshSpells() end
    return E:KnownCount() > 0
end })

ns.commands.rot = function(arg)
    local r = ns.db.rotation
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then
        r.enabled = (arg == "on")
        ns:Print("rotation helper " .. (r.enabled and "on" or "off"))
    elseif arg == "unlock" or arg == "lock" then
        r.locked = (arg == "lock")
        ns:Print(r.locked and "icon hidden when there is nothing to press" or "icon always shown: right-click it, Flow Edit Mode, and drag it where you want")
    elseif arg == "debug" then
        r.debug = not r.debug
        ns:Print("debug " .. (r.debug and "on" or "off"))
    elseif arg == "reset" then
        wipe(r.heals); wipe(r.mobs)
        ns:Print("forgot learned heals and mob damage")
    elseif arg == "why" then
        ns:Print("rotation check:")
        for _, line in ipairs(E:Explain()) do print(line) end
    elseif arg == "guide" then
        local def = E:Definition()
        if not (def and def.guide) then ns:Print("no rotation guide for your class yet") return end
        ns:Print("your rotation (with the spells you have now):")
        for _, line in ipairs(def.guide(E)) do print("  " .. line) end
    elseif arg == "known" then
        -- Check that the helper only sees spells you really have.
        local names = {}
        for name in pairs(known) do names[#names + 1] = name end
        table.sort(names)
        ns:Print("spells Flow thinks you know: " .. table.concat(names, ", "))
    elseif arg == "stats" then
        local ctx = E:Context()
        ns:Print(string.format("latency %dms, incoming %.1f dps, you die in %s, target dies in %s, combat log %s",
            ctx.latency * 1000, ctx.dtps,
            ctx.selfTTD == math.huge and "never" or string.format("%.1fs", ctx.selfTTD),
            ctx.targetTTD == math.huge and "?" or string.format("%.1fs", ctx.targetTTD),
            T:Stats().combatLog and "yes" or "no"))
        print("  fight type now: " .. ctx.fightType)
        local def = E:Definition()
        for _, spell in ipairs(def and def.heals or {}) do
            if E:Knows(spell) then
                local amt, src = T:HealAmount(spell)
                print(string.format("  %s: %s (%s)", spell, amt and tostring(math.floor(amt)) or "?", src or "unknown"))
            end
        end
        for name, m in pairs(r.mobs) do
            print(string.format("  %s hits for %.1f dps (%d fights)", name, m.dps, m.n))
        end
    else
        ns:Print("/flow rot guide, why, on, off, lock, unlock, stats, known, debug or reset")
    end
end

-- The hurt estimate (see EarlyHeal), stepped twice a second, and a line per
-- fight in the log: how long you were hit, the estimate before and after.
local fightLog
local probes = { wounds = 0, readable = 0 }

-- Full health, without reading it. Your health is hidden on Forever, but the
-- game still says WHEN it changes (UNIT_HEALTH, no numbers needed). Out of a
-- fight it regenerates in ticks, so it keeps changing until it's full, then
-- steps. A few quiet seconds out of a fight therefore mean: full. The
-- estimate goes to 0 and the "heal up" prompt clears ("after my health fills
-- the 'cast a heal' doesn't clear": the estimate only counted down by the
-- clock, 1 every 3 s, so a full bar could still read as hurt for a minute).
-- Only trusted once this session has seen your health change out of a fight
-- (a client that never sends the event changes nothing).
E.FULL_QUIET = 6   -- seconds without a change (regen ticks come every 2 s)
local health = { last = nil, since = nil, out = 0, cleared = 0 }
E._health = health   -- (tests, /flow rot why)

-- Pure: is your health full? lastChange: when it last changed; since: when
-- the quiet could start counting (the fight ended, you came back to life);
-- seen: changes seen out of a fight this session.
function E.HealthSettled(now, lastChange, since, seen, quiet)
    if (seen or 0) < 1 then return false end
    return now - math.max(lastChange or 0, since or 0) >= (quiet or E.FULL_QUIET)
end

local healthFrame = CreateFrame("Frame")
if healthFrame.RegisterUnitEvent then pcall(healthFrame.RegisterUnitEvent, healthFrame, "UNIT_HEALTH", "player")
else pcall(healthFrame.RegisterEvent, healthFrame, "UNIT_HEALTH") end
healthFrame:SetScript("OnEvent", function(_, _, unit)
    if unit ~= "player" then return end
    health.last = GetTime()
    if not UnitAffectingCombat("player") then health.out = health.out + 1 end
end)

ns.perf.NewTicker(0.5, function()
    if UnitIsDeadOrGhost("player") then E.hurt = 0 return end
    local inCombat = UnitAffectingCombat("player") and true or false
    local hit = inCombat and E.BeingHit() or 0
    if fightLog then
        fightLog.hit = fightLog.hit + 0.5 * hit
        if hit == 0.5 then fightLog.unknown = fightLog.unknown + 0.5 end
    end
    local low = A.LowHealthWarning() == true
    if low and fightLog then fightLog.low = true end
    E.hurt = E.StepHurt(E.hurt, 0.5, inCombat, hit, not inCombat and E.EatingFood(), low)
    E.spent = E.StepSpent(E.spent, 0.5, inCombat, E.Drinking())
    -- Out of a fight and your health has stopped changing: it's full.
    if not inCombat and not low and E.hurt > 0 and E.HealthSettled(GetTime(), health.last, health.since, health.out) then
        ns:Log("heal", string.format("your health stopped changing (%d s): full, hurt %.0f -> 0", E.FULL_QUIET, E.hurt))
        E.hurt = 0
        health.cleared = health.cleared + 1
    end
end)

ns:On("PLAYER_REGEN_DISABLED", function()
    fightLog = { start = GetTime(), hurt = E.hurt, hit = 0, unknown = 0 }
end)
ns:On("PLAYER_REGEN_ENABLED", function()
    health.since = GetTime()   -- (regen starts now: the quiet counts from here)
    local f = fightLog
    fightLog = nil
    if not f then return end
    local H = E.HURT
    ns:Log("heal", string.format("fight %d s: an enemy on you ~%d s%s; hurt %.0f -> %.0f (Flow heals at %d out of a fight, HoT at %d / heal at %d in one)%s",
        GetTime() - f.start, f.hit, f.unknown > 0 and string.format(" (%d s the game wouldn't say)", f.unknown) or "",
        f.hurt, E.hurt, H.outStart, H.inHot, H.inHeal, f.low and "; the game's low-health warning came on" or ""))
    -- Once a session: can Flow read any real numbers here? (If so, the
    -- estimate could use them.)
    if not probes.done then
        probes.done = true
        ns:Log("heal", string.format("probe: your health %s, max health %s, hits seen %d (numbers readable in %d)",
            A.Safe(UnitHealth("player")) ~= nil and "readable" or "hidden",
            A.Safe(UnitHealthMax("player")) ~= nil and "readable" or "hidden", probes.wounds, probes.readable))
    end
end)
-- Damage numbers the game shows over your character (combat text): logged
-- only, to learn whether they're readable on this client.
ns:On("UNIT_COMBAT", function(unit, action, _, amount)
    if unit ~= "player" or A.Safe(action) ~= "WOUND" then return end
    probes.wounds = probes.wounds + 1
    if A.Safe(amount) ~= nil then probes.readable = probes.readable + 1 end
end)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local name = A.SpellInfo(A.Safe(spellID) or 0)
    local value = name and E.HEAL_VALUE[name]
    if not value or name == "First Aid" then return end   -- (a bandage: below)
    local def = E:Definition()
    for _, sp in ipairs(def and def.hots or {}) do if sp == name then hotCastAt[sp] = GetTime() end end
    if def and def.lingers and def.lingers[name] then hotCastAt[name] = GetTime() end
    local before = E.hurt
    E.hurt = math.max(0, E.hurt - value)
    ns:Log("heal", string.format("cast %s: hurt %.0f -> %.0f", name, before, E.hurt))
end)
-- Each cast of yours: the advice for several on you hears of it, and one that costs mana is one more spent (E.SPENT).
function E.CostsMana(spell)
    local get = (C_Spell and C_Spell.GetSpellPowerCost) or GetSpellPowerCost
    if not get then return true end   -- (can't ask: count it)
    local ok, costs = pcall(get, spell)
    if not ok or type(costs) ~= "table" then return true end
    for _, c in ipairs(costs) do
        local cost = A.Safe(c.cost)
        if (c.type == 0 or c.name == "MANA") and (cost == nil or cost > 0) then return true end
    end
    return false
end
function E.OnOwnCast(unit, _, spellID)
    if unit ~= "player" then return end
    local name = A.SpellInfo(A.Safe(spellID) or 0)   -- (the name: the same for every rank)
    if not name then return end
    if E.IsHeal({ spell = name, kind = "emergency" }, E:Definition()) then ns.potionNow.Healed() end
    E.OverwhelmedCast(name)
    E.turns[name] = nil
    if known[name] and E.CostsMana(name) then E.spent = math.min(E.SPENT.max, E.spent + 1) end
end
ns:On("UNIT_SPELLCAST_SUCCEEDED", E.OnOwnCast)
ns:On("PLAYER_LEVEL_UP", function() E.spent = 0 end)   -- (a new level fills your mana)

-- A bandage is a channel named "First Aid". The First Aid profession window
-- opens with a spell of the same name that isn't a channel and heals nothing.
function E.IsBandage(channelName) return channelName == "First Aid" end
ns:On("UNIT_SPELLCAST_CHANNEL_START", function(unit, _, spellID)
    if unit ~= "player" or not E.IsBandage(A.SpellInfo(A.Safe(spellID) or 0)) then return end
    local before = E.hurt
    E.hurt = math.max(0, E.hurt - E.HEAL_VALUE["First Aid"])
    ns:Log("heal", string.format("bandage: hurt %.0f -> %.0f", before, E.hurt))
end)
ns:On("PLAYER_LEVEL_UP", function() E.hurt = 0 end)                -- a new level fills your health
ns:On("PLAYER_UNGHOST", function() E.hurt = E.HURT.outBig + 5; health.since = GetTime() end)  -- back from the dead: about half

-------------------------------------------------------------------------------
-- Death reports: what happened in the fight you died in, so the target button
-- can learn from it. When you die, Flow says in chat what went wrong (1-3
-- findings), saves the report (FlowDB.deathReports, the last 30, read by
-- tools\claude-bridge.ps1 as a DEATH line for a Claude post-mortem) and logs
-- it in full ("[death]" lines: what Flow suggested, what you cast).
-------------------------------------------------------------------------------

local track     -- the fight you're in (or were last in)
local function newTrack()
    return { start = GetTime(), casts = {}, seen = {}, heals = 0, healSeen = 0, shift = 0, hurtMax = E.hurt, could = {}, used = {}, most = 0 }
end
ns:On("PLAYER_REGEN_DISABLED", function() track = newTrack() end)
ns.perf.NewTicker(0.5, function()
    local t = track
    if not t or UnitIsDeadOrGhost("player") or not UnitAffectingCombat("player") then return end
    local now = GetTime() - t.start
    local s = E.current
    local shows = s and (s.spell or s.label)   -- (26.53.104: an item too; the potion was missing from what Flow suggested)
    if shows then t.seen[shows] = (t.seen[shows] or 0) + 1 end
    if E.IsHeal(s, E:Definition()) then
        t.healSeen = t.healSeen + 1
        t.healAt = t.healAt or now
        if ns.formSpells.Drops({ spell = s.spell, kind = "heal" }) then t.healForm = A.Form() or t.healForm end
    end
    local low = A.LowHealthWarning() == true
    if low then t.lowAt = t.lowAt or now end
    local ctx = E.lastCtx or {}
    t.most = math.max(t.most, ctx.inCombat and (ctx.inGroup and (ctx.onYou or 0) or ctx.attackers) or 0)
    t.hurtMax = math.max(t.hurtMax, E.hurt)
    if UnitExists("target") and UnitCanAttack("player", "target") then
        t.enemy = { name = A.Safe(UnitName("target")), level = A.Safe(UnitLevel("target")),
                    class = A.Safe(UnitClassification("target")) }
    end
    -- (What you carry or could cast to save yourself, while you're in trouble: the verdict names what was left.)
    if low or E.Critical(ctx) then ns.potionNow.Look(t.could, 0.5, E.BeingHit() > 0) end
end)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" or not track then return end
    local name = A.SpellInfo(A.Safe(spellID) or 0)
    if not name then return end
    if #track.casts < 40 then track.casts[#track.casts + 1] = string.format("%s@%ds", name, GetTime() - track.start) end
    if E.HEAL_VALUE[name] then track.heals = track.heals + 1 end
    E.NoteUsed(E.IsBandage(name) and "bandage" or name)
end)
-- Cast.lua: Shift + key (your heal) was pressed.
function E.NoteShiftPress() if track then track.shift = track.shift + 1 end end
-- You used this: a spell by its name, else "healthstone", "potion" (PotionNow.lua) or "bandage".
function E.NoteUsed(kind) if track then track.used[kind] = true end end

-- One line on what happened. r: { fight, level, lowAt, healAt, healSeen,
-- heals, shift, oom, enemy = { name, level, class }, hurtMax, healKnown,
-- healHeld (you tanked with a healer there, so your own heals weren't advised: TankHeal.lua), could and used (what you
-- had to save yourself, and what of it you used: PotionNow.lua), healForm (the form a heal would have cost you), most
-- (enemies on you at once) }.
function E.DeathSummary(r)
    local parts = { string.format("died after %d s", r.fight or 0) }
    local e = r.enemy
    if e and e.name then
        local tags = {}
        if e.level then tags[#tags + 1] = "level " .. tostring(e.level == -1 and "??" or e.level) end
        if e.class and e.class ~= "normal" and e.class ~= "minus" then tags[#tags + 1] = e.class end
        tags[#tags + 1] = "you " .. tostring(r.level)
        parts[1] = parts[1] .. string.format(" fighting %s (%s)", e.name, table.concat(tags, ", "))
    end
    if r.lowAt then parts[#parts + 1] = string.format("low-health warning %d s before", (r.fight or 0) - r.lowAt) end
    parts[#parts + 1] = string.format("heals: suggested %d times, cast %d", r.healSeen or 0, r.heals or 0)
    parts[#parts + 1] = string.format("Shift + key %d", r.shift or 0)
    if r.oom then parts[#parts + 1] = "out of mana" end
    return table.concat(parts, "; ")
end

E.HEAL_LONG, E.HEAL_EACH = 10, 6   -- a heal was on the icon this many seconds in all, and this many for each you cast: the verdict says so
-- What could have saved you: 1-3 findings, most useful first.
function E.DeathFindings(r)
    local out = {}
    local fight = r.fight or 0
    if r.oom then
        out[#out + 1] = "You were out of mana, so heals and spells couldn't be cast. Drink to full between fights."
    end
    -- (26.53.104) What you still had: it needs no cast and keeps your form. "You had 4 Superior Healing Potions and drank none".
    local left = r.could and ns.potionNow.Unused(r.could, r.used, ns.potionNow.Order(r.could))
    out[#out + 1] = left
    if r.healHeld then
        out[#out + 1] = "You were tanking and a healer of your group was near, so Flow kept to your tanking spells and left the healing to them."
    elseif r.lowAt and r.healKnown and (r.heals or 0) == 0 then
        out[#out + 1] = string.format("The low-health warning came on %d s before you died, but no heal was cast: Shift + your easy key casts %s on you, even in a fight.",
            fight - r.lowAt, r.healKnown)
    end
    if r.healHeld then   -- (said above: no heal was due from you)
    elseif r.healKnown and not r.healAt and fight >= 12 then
        out[#out + 1] = string.format("Flow didn't suggest a heal this fight (its estimate of how hurt you were only reached %d): it should have warned you sooner.", r.hurtMax or 0)
    elseif r.healAt and r.lowAt and r.healAt >= r.lowAt then
        out[#out + 1] = "Flow's first heal suggestion came only with the low-health warning: too late."
    end
    -- A heal shown for long and hardly cast: that has its reason.
    local shown, cast = (r.healSeen or 0) * 0.5, r.heals or 0
    if not r.healHeld and shown >= E.HEAL_LONG and shown >= E.HEAL_EACH * cast and not (cast == 0 and r.lowAt) then
        out[#out + 1] = string.format("Flow showed a heal for %d s and you cast %s. %s", shown, cast == 0 and "none" or tostring(cast),
            r.healForm and string.format("No wonder: each one costs you %s and a cast.", r.healForm) or "With enemies hitting you a cast is easily cut off: heal sooner, or after a stun.")
    end
    if (r.most or 0) >= E.OVERWHELMED then
        out[#out + 1] = string.format("%d enemies were on you at once: pull fewer here, or step away when another joins in.", r.most)
    end
    local e = r.enemy
    if e and e.name then
        if e.class == "elite" or e.class == "rareelite" or e.class == "worldboss" then
            out[#out + 1] = e.name .. " is elite: bring a friend, or leave it for later."
        elseif type(e.level) == "number" and r.level and (e.level == -1 or e.level - r.level >= 3) then
            out[#out + 1] = string.format("%s was level %s, %s above you: hard to win alone.", e.name,
                e.level == -1 and "??" or tostring(e.level), e.level == -1 and "far" or tostring(e.level - r.level))
        end
    end
    if #out == 0 then out[1] = "Nothing stands out in what Flow can see; the fight is saved for a closer look." end
    while #out > 3 do table.remove(out) end
    return out
end

ns:OnLoad(function(saved)
    saved.deathReports = saved.deathReports or {}
    saved.deathNext = saved.deathNext or 1
end)

ns:On("PLAYER_DEAD", function()
    local t = track or newTrack()
    track = nil
    local def = E:Definition()
    local healKnown, oom
    for _, sp in ipairs(def and def.heals or {}) do
        if E:Knows(sp) then
            healKnown = healKnown or sp
            local _, noMana = A.Usable(sp)
            if noMana == true then oom = true end
        end
    end
    local level = UnitLevel("player")
    local r = { fight = GetTime() - t.start, level = level, lowAt = t.lowAt, healAt = t.healAt, healSeen = t.healSeen,
                heals = t.heals, shift = t.shift, oom = oom, enemy = t.enemy, hurtMax = t.hurtMax, healKnown = healKnown,
                could = t.could, used = t.used, healForm = t.healForm, most = t.most,
                healHeld = ns.tankHeal and ns.tankHeal.said and not t.healAt or nil }   -- (one suggested later, the healer dead: as ever)
    local summary, findings = E.DeathSummary(r), E.DeathFindings(r)
    -- Saved for the post-mortem (tools\claude-bridge.ps1 passes it on as a DEATH line).
    local id = ns.db.deathNext or 1
    ns.db.deathNext = id + 1
    local _, class = UnitClass("player")
    local who = (A.Safe(UnitName("player")) or "?"):gsub("|", "")
    local zone = ((GetZoneText and GetZoneText()) or "?"):gsub("|", "")
    local reports = ns.db.deathReports
    reports[#reports + 1] = string.format("%d|%s|%s|%d|%s|%s || %s", id, who, tostring(class), level, zone,
        summary, table.concat(findings, " / "))
    while #reports > 30 do table.remove(reports, 1) end
    ns:Log("death", string.format("#%d %s", id, summary))
    for _, f in ipairs(findings) do ns:Log("death", "  - " .. f) end
    local seen = {}
    for sp, n in pairs(t.seen) do seen[#seen + 1] = sp .. " x" .. n end
    ns:Log("death", "  Flow suggested: " .. (#seen > 0 and table.concat(seen, ", ") or "nothing"))
    ns:Log("death", "  you cast: " .. (#t.casts > 0 and table.concat(t.casts, ", ") or "nothing"))
    -- (0.35.866) What each button held at the pull, and why (PullRecord.lua): for the post-mortem.
    if ns.pullRecord then ns:Log("death", ns.pullRecord.DeathLine()) end
    -- (26.52.127) Died to an elite at one of your steps: the step remembers it (EliteAreas.lua).
    if ns.eliteDeaths then pcall(ns.eliteDeaths.Died, t.enemy, level) end
    -- In chat: what went wrong (developer mode only, 0.35.1008: Flow Deaths keeps every death for everyone).
    if not ns.Dev() then return end
    ns:Print("|cffff6060You died.|r " .. summary)
    for _, f in ipairs(findings) do print("  - " .. f) end
    if ns.claudeInbox and #ns.claudeInbox > 0 then
        print("  |cff888888(Claude looks at each death to improve the target button: this one goes at your next /reload.)|r")
    end
end)

-- A Flow window you can switch off (/flow rot off): the menus offer it back (Menu.lua).
ns:Register("window", "easybutton", { name = "Flow target button", short = "Target button", order = 30,
    hidden = function() return ns.db.rotation.enabled == false end,
    show = function() ns.commands.rot("on") end,
    hide = function() ns.commands.rot("off") end })

-- Flow HUD, Buttons, Key rules.
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "combat.rotation",
        window = "buttons", part = "keys", label = "Start auto attack at the pull",
        note = "(the first press at a new enemy)",
        tip = "Casting at an enemy doesn't start your auto attack on WoW: Forever, and your key can't change once "
            .. "the fight is on. Ticked: with a new enemy targeted and no fight yet, the first press of your key "
            .. "turns auto attack on (instant), and your opener comes with the next press. Off: the key goes "
            .. "straight to your opener, and you only swing if you start it yourself. (While it's on and the enemy "
            .. "is out of reach, the game may say \"You are too far away\".)",
        get = function() return E.AutoAttackOn() end,
        set = function(on) ns.db.rotation.autoAttack = on and true or false end,
    })
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "combat.rotation",
        window = "buttons", part = "keys", label = "With several enemies on you, advise getting out of trouble first",
        note = "(a stun, a heal over time, Bear Form)",
        tip = "With three or more enemies on you, the target button's icon shows your class's way out before it shows more heals: for a druid War Stomp, Rejuvenation and Bear Form, then Demoralizing Roar and Swipe. "
            .. "The key itself can't change in a fight: press what the icon shows on your bars. Off: the usual advice.",
        get = function() return E.OverwhelmedOn() end,
        set = function(on) ns.db.rotation.overwhelmed = on and true or false end,
    })
end

-------------------------------------------------------------------------------
-- Why isn't Flow buffing my group? Said in the log (0.35.443)
-------------------------------------------------------------------------------
-- "Flow's not suggesting that I buff my party until I select one of them."
-- Flow looks at your group every second while nothing else is to press, so
-- something holds it back in those moments, and the diagnostics only showed
-- your group at the instant of a reload. Now, while you're in a group and out
-- of a fight, what Flow sees of it goes into the log whenever it changes: the
-- reason it's held (an enemy targeted, a form that can't cast, a city), and
-- each person with each buff (has it, missing, can't cast now).
E.GROUP_NOTE_EVERY = 15
-- Pure: the lines as one, shortened.
function E.GroupNoteText(lines, max)
    local parts = {}
    for i = 2, math.min(#(lines or {}), (max or 8) + 1) do
        parts[#parts + 1] = (tostring(lines[i]):gsub("^%s+", ""))
    end
    return table.concat(parts, " | ")
end
function E:GroupNote()
    if not (IsInGroup and IsInGroup()) or InCombatLockdown() then return nil end
    local def = self:Definition()
    if not (def and def.groupBuffs) then return nil end
    local ok, lines = pcall(self.GroupWhy, self, self:Context(), def)
    if not ok or type(lines) ~= "table" or #lines < 2 then return nil end
    local text = E.GroupNoteText(lines)
    if text ~= "" and text ~= E.lastGroupNote then
        E.lastGroupNote = text
        ns:Log("group", "group buffs: " .. text)
    end
    return text
end
if C_Timer and C_Timer.NewTicker then
    ns.perf.NewTicker(E.GROUP_NOTE_EVERY, function() pcall(E.GroupNote, E) end)
end
ns:On("GROUP_ROSTER_UPDATE", function()
    E.lastGroupNote = nil
    if C_Timer and C_Timer.After then C_Timer.After(2, function() pcall(E.GroupNote, E) end) end
end)
