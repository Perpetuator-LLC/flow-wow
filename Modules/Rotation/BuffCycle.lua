-------------------------------------------------------------------------------
-- The buff cycle (26.53.4): press the key of the button with Buffs, and each press puts on the next thing that's missing.
--
-- "Just like single button click through and it'll automatically target everybody in the group and buff them ... goes
-- through the cycle, and then does it again with any other buffs that I have ... that's the dynamic, really highly
-- intelligent button that just kind of knows what you want." What it goes through, and in which order, is the plan's
-- (ButtonPlan.lua BP.KEY_ORDER): yours, a friend you target, your group's, one buff item, your form again.
--
-- "Thorns" was off for 32 minutes and never on the key: 24 in Travel Form, 3 because casting it leaves Cat Form, and
-- all the while the key was Flow Look's. So here are the rules in one place, for every class:
--   BC.Held      why a buff must wait this moment (one rule for yours, your group's and a friend's), or nil
--   BC.Riding    the one more reason a buff for somebody else, food and an elixir wait, and yours don't: you're on the move on
--                a mount or in a form to travel in
--   BC.TakesOff  what casting one costs you there, for the button's tip
--   BC.EnemyNear is the enemy you target near enough to pull?
--   BC.Back      the form casting took you out of, offered again when nothing is missing
--   BC.Sent...   what a press cast, on whom, and the game's answer: the next one stands there at once, and someone who
--                can't be reached is passed over for a moment instead of holding up the rest
--   BC.Lines     the diagnostics: the last changes of what the key offered, and why
-------------------------------------------------------------------------------

local _, ns = ...
local E, A = ns.rotation, ns.api
local BC = {}
ns.buffCycle = BC

BC.JUST = 2        -- seconds a buff you've just cast counts as on, whatever the game's list still says
BC.BACK = 30       -- seconds the way back into your form is offered
BC.DROP = 2        -- a form gone this soon after a buff was cast is gone because of it
BC.SKIP = 10       -- seconds someone out of reach or sight is passed over
BC.KEEP = 20       -- changes kept for the diagnostics
BC.ANSWERS = 10    -- presses and the game's answers, kept too

-------------------------------------------------------------------------------
-- When a buff waits
-------------------------------------------------------------------------------
BC.CANT = "it can't be cast now (mana, a cooldown, your form)"
BC.NEAR_WORDS = "an enemy is targeted and near: the pull comes first"
-- (26.53.41) Does an enemy you target hold your buffs? Only when Buffs is button 1's job: its key is your opener's. On any
-- other button the buff takes no press from the pull, and out in the world the next mob is nearly always targeted: "as
-- long as I'm out of combat". The same for every class: it goes by your buttons.
function BC.PullFirst()
    local J = ns.buttons
    return not (J and J.Where) or J.Where("buffs") <= 1
end
-- Pure. s: { inCombat, taxi, busy (you eat, drink or bandage), stealthed, hostile, near = true | false | nil (the game won't say: counts as near) }.
-- A form you fight from (or a stance) doesn't hold it: casting takes you out, as a heal does, and the way back is next.
-- (26.53.296) Nor does riding, or a form to travel in, hold your own: "I was just riding around and it wasn't telling me to buff
-- even though I don't have my buffs on." It waited until you stood still, so that no press took you off by surprise (26.53.4): now
-- the key shows which buff it is, its tip says what it costs (BC.TakesOff), and the way back into the form is offered after.
-- -> why not now, in words, or nil
function BC.Held(s)
    if s.inCombat then return "you're in a fight" end
    if s.taxi then return "you're on a flight" end
    if s.stealthed then return "you're hidden: casting it would show you" end
    if s.busy then return "you're eating, drinking or channelling: casting it would stop that" end
    if s.hostile and s.near ~= false then return BC.NEAR_WORDS end
    return nil
end
-- Pure: and for a buff on somebody else, a cure that would take you out of your form, food, a drink and an elixir: not on the
-- move on a mount or in a form to travel in. None of those is worth getting off for.
function BC.Riding(s)
    if s.moving and s.mounted then return "you're riding: it waits until you stand still a moment" end
    if s.moving and s.travel then return "you're on the move in " .. tostring(s.travel) .. ": it waits until you stand still a moment" end
    return nil
end
-- Pure: what casting it takes you off or out of, as a sentence for the tip, or nil. drops: it takes you out of the form you're in.
function BC.TakesOffWords(s, drops)
    if s.mounted then return "Casting it takes you off your mount." end
    local form = s.travel or (drops and s.form)
    return form and ("Casting it takes you out of " .. tostring(form) .. ".") or nil
end

-- Pure: near enough to pull? interact: the game's "within 28 yards"; inRange: your pull reaches it. nil: not said.
function BC.NearOf(interact, inRange)
    if interact == true or inRange == true then return true end
    if interact == false or inRange == false then return false end
    return nil
end
BC.nearSaid = { near = 0, far = 0, unknown = 0 }   -- (the diagnostics: does this client say it at all?)
local nearAt, nearIs = -1, nil
-- The enemy you target now -> true, false, nil (not said). Out of a fight only. Asked again every quarter second.
function BC.EnemyNear()
    local now = GetTime()
    if now - nearAt < 0.25 then return nearIs end
    nearAt, nearIs = now, nil
    if InCombatLockdown() then return nil end
    local interact = ns.howNear.Within("target", ns.howNear.TWENTY_EIGHT)
    local L = ns.look
    local okR, inRange = pcall(function() return L and L.RangeOf and L.TagNow and L.RangeOf((L.TagNow("target")), "target") end)
    if not okR then inRange = nil end
    nearIs = BC.NearOf(interact, inRange)
    local word = nearIs == nil and "unknown" or nearIs and "near" or "far"
    BC.nearSaid[word] = BC.nearSaid[word] + 1
    return nearIs
end
function BC.ForgetNear() nearAt = -1 end
ns:On("PLAYER_TARGET_CHANGED", BC.ForgetNear)

-- Your own state now, read once for a moment (asked for every buff rule, ten times a second).
local state, stateAt = {}, -1
-- (26.53.43: a self-test has a state of its own, BC.stand: a druid reloaded running in Travel Form, and the test of the
-- group's buffs failed because they rightly wait then.)
local function read()
    if BC.stand then return BC.stand end
    local now = GetTime()
    if now - stateAt < 0.1 and now >= stateAt then return state end
    stateAt = now
    local BI, BB, FN = ns.buffItems, ns.buffButton, ns.formsNoList
    local function ask(fn, ...)
        if not fn then return nil end
        local ok, v = pcall(fn, ...)
        return ok and A.Safe(v) or nil
    end
    local form, bare
    if FN and FN.Now then
        local ok, f, b = pcall(FN.Now)
        if ok then form, bare = f, b end
    end
    state.form, state.travel = form, bare and form or nil
    state.moving = ask(BI and BI.Moving) or false
    state.mounted = ask(E.Mounted) or false
    state.stealthed = ask(BB and BB.Stealthed) or false
    state.taxi = ns.going.Flight() or false
    state.busy = ask(E.EatingNow) or (UnitChannelInfo and ask(UnitChannelInfo, "player") ~= nil) or false
    return state
end
BC.State = read
function BC.ForgetState() stateAt = -1 end
-- Self-tests start standing still in no form, on foot, not hidden, eating or on a flight, however you really are; one that
-- wants something else puts it in BC.stand: { form, travel, moving, mounted, stealthed, taxi, busy }, or nil to ask the game.
BC.stand = nil
BC.STILL = {}
ns:Register("testAside", "body", {
    of = function() return BC end,
    none = { "back" },
    empty = { "log" },   -- (26.53.102: what a test's key offered isn't what yours did)
    keep = { "stand" },
    start = function() BC.stand = BC.STILL end,
})

-- Why your buffs wait now, or nil. c: the rotation's context ({ inCombat, hostile, near }; nil: only you are asked about).
function BC.HeldNow(c)
    local s = read()
    return BC.Held({ inCombat = c and c.inCombat, hostile = c and c.hostile and BC.PullFirst(), near = c and c.near, taxi = s.taxi, busy = s.busy,
                     stealthed = s.stealthed })
end
-- The same for a buff on somebody else (and what else BC.Riding holds).
function BC.OthersHeld(c) return BC.HeldNow(c) or BC.Riding(read()) end
function BC.RidingNow() return BC.Riding(read()) end
-- A press's step (the button's tip): a buff of yours or a friend's. -> a sentence, or nil
function BC.TakesOff(step)
    if not (type(step) == "table" and step.spell and step.kind == "buff") or InCombatLockdown() then return nil end
    local ok, drops = pcall(ns.buttonPlan.DropsNow)
    return BC.TakesOffWords(read(), ok and drops and drops(step.spell, step.kind) or false)
end

-------------------------------------------------------------------------------
-- The way back into your form
-------------------------------------------------------------------------------
-- Pure: a change of form. last: { spell, at } = your last buff, cure or res cast; from, to: the forms (nil: none);
-- shift(form): a shapeshift? back: what's kept now. -> what's kept after: { form, at } or nil
function BC.AfterForm(back, last, from, to, shift, now)
    if to ~= nil and shift(to) then return nil end   -- (you took one yourself)
    if from ~= nil and shift(from) and last and now - last.at <= BC.DROP then return { form = from, at = now } end
    return back
end
-- Pure: the step for it, or nil once it's been too long.
function BC.BackStep(back, now, form)
    if not back or form ~= nil or now - back.at >= BC.BACK then return nil end
    return { spell = back.form, kind = "form", unit = "player", reason = "Back into " .. back.form .. ": your buffs are on" }
end
BC.back, BC.last = nil, nil
function BC.Back()
    if not BC.back or InCombatLockdown() then return nil end
    local s = read()
    if s.stealthed or s.mounted or s.taxi or s.busy then return nil end
    local step = BC.BackStep(BC.back, GetTime(), s.form)
    return step and E:Ready(step.spell) and step or nil
end
-- The same for button 1, when Buffs is one of its jobs (Display.lua: when nothing else is on its key).
function BC.BackOn1()
    local J = ns.buttons
    if not (BC.back and J and J.Has and J.Has(1, "buffs")) then return nil end
    return BC.Back()
end

-------------------------------------------------------------------------------
-- What a press cast, and the game's answer
-------------------------------------------------------------------------------
-- Does this spell put a buff on somebody, lift something or raise somebody? (Not a form: that's no reason to go back.)
function BC.Ours(def, spell)
    local FN = ns.formsNoList
    if type(def) ~= "table" or type(spell) ~= "string" or (FN and FN.IsShapeshift(spell)) then return false end
    local BP = ns.buttonPlan
    if BP and BP.ClassBuffsNow(def)[spell] then return true end
    for _, field in ipairs({ "groupBuffs", "dispels" }) do
        for _, rule in ipairs(def[field] or {}) do if rule.spell == spell then return true end end
    end
    return false
end
-- Pure: which kind of no is it? msg: the game's words; g: its own texts (tests give theirs).
--   "stronger" (they have a better one), "low" (too low a level for yours), "far" (out of reach or sight), or nil
function BC.NoOf(msg, g)
    if type(msg) ~= "string" then return nil end
    g = g or _G
    if E.IsBounce(msg, g.SPELL_FAILED_AURA_BOUNCED) then return "stronger" end
    if msg == g.SPELL_FAILED_LOWLEVEL or msg == g.SPELL_FAILED_HIGHLEVEL then return "low" end
    for _, k in ipairs({ "SPELL_FAILED_OUT_OF_RANGE", "ERR_OUT_OF_RANGE", "ERR_SPELL_OUT_OF_RANGE", "SPELL_FAILED_LINE_OF_SIGHT", "SPELL_FAILED_TARGETS_DEAD", "SPELL_FAILED_BAD_TARGETS" }) do
        if g[k] ~= nil and msg == g[k] then return "far" end
    end
    local low = msg:lower()
    if low:find("out of range", 1, true) or low:find("line of sight", 1, true) then return "far" end
    return nil
end

BC.mine = {}      -- [spell] = when you last cast it on yourself
BC.skipped = {}   -- [their guid or name] = { [spell] = when they couldn't be reached }
BC.answers = {}   -- the last presses with a buff and what the game said: { at, b, spell, who, unit, form, said }
local pressed     -- the press going on: { b, spell, unit, guid, name, at, answer }

-- Cast on yourself a moment ago: on, though the game's list may not have it yet.
function BC.JustMine(spell, now)
    local at = BC.mine[spell]
    return at ~= nil and (now or GetTime()) - at < BC.JUST
end
-- Couldn't be reached a moment ago: the next one first.
function BC.Skipped(u, spell, now, store)
    local s = (store or BC.skipped)[u and (u.guid or u.name) or false]
    local at = s and s[spell]
    return at ~= nil and now - at < BC.SKIP
end

-- A press of button b's (any press) as its click begins: what it's set to cast, on whom (Audit.lua's PreClick; 1: E.current).
function BC.Pressed(b, spell, unit)
    if type(spell) ~= "string" or InCombatLockdown() then return end
    local def = E.Definition and E:Definition()
    if not BC.Ours(def, spell) then return end
    local now = GetTime()
    if pressed and pressed.spell == spell and pressed.unit == unit and now - pressed.at < 0.4 then return end   -- (key down, key up)
    unit = unit ~= "" and unit or nil
    local other = unit ~= nil and unit ~= "player"
    local okG, guid = pcall(UnitGUID, unit or "player")
    local okN, name = pcall(UnitName, unit or "player")
    pressed = { b = b, spell = spell, unit = unit, at = now, guid = other and okG and A.Safe(guid) or nil, name = other and okN and A.Safe(name) or nil }
    pressed.answer = { at = date("%H:%M:%S"), b = b, spell = spell, who = other and (pressed.name or unit) or "you", unit = unit, form = A.Form and A.Form() or read().mounted and "your mount" or nil }
    BC.answers[#BC.answers + 1] = pressed.answer
    while #BC.answers > BC.ANSWERS do table.remove(BC.answers, 1) end
end
-- The buttons look again at the next frame: the next one of the cycle stands there for the next press.
local function again()
    BC.ForgetState()
    E.ClearGroupCache()
    E.ClearFriendCache()
    local X = ns.extraButtons
    if X and X.Poke then X.Poke() end
end
ns:On("UNIT_SPELLCAST_SENT", function(unit, _, _, spellID)
    if unit ~= "player" then return end
    local name = A.SpellInfo(A.Safe(spellID) or 0)
    if name and BC.Ours(E.Definition and E:Definition(), name) then BC.last = { spell = name, at = GetTime() } end
end)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local name = A.SpellInfo(A.Safe(spellID) or 0)
    if not name or not BC.Ours(E.Definition and E:Definition(), name) then return end
    local now = GetTime()
    if BC.back then BC.back.at = now end
    local p = pressed and pressed.spell == name and now - pressed.at < 5 and pressed or nil   -- (some take a cast time)
    pressed = nil
    if p and p.answer then p.answer.said = "cast" end
    if p and p.guid then
        E.buffMemory[p.guid] = E.buffMemory[p.guid] or {}
        E.buffMemory[p.guid][name] = now
        A.CastOnOther(name)
    elseif not (E.current and E.current.spell == name and E.current.unit and E.current.unit ~= "player") or (p and not p.unit) then
        BC.mine[name] = now
    end
    again()
end)
ns:On("UI_ERROR_MESSAGE", function(_, msg)
    local p = pressed
    if not p or GetTime() - p.at > 1 then return end
    msg = A.Safe(msg)
    if type(msg) ~= "string" then return end
    if p.answer and not p.answer.said then p.answer.said = "refused: " .. msg end
    local no, who = BC.NoOf(msg), p.guid or p.name
    if not (no and who) then return end
    if no == "far" then
        BC.skipped[who] = BC.skipped[who] or {}
        BC.skipped[who][p.spell] = GetTime()
    else
        E.NoteBounce({ spell = p.spell, unit = p.unit, guid = p.guid, target = p.name }, GetTime(), E.bounced)
    end
    pressed = nil
    again()
end)

local formWas
ns:On("PLAYER_LOGIN", function() formWas = A.Form and A.Form() or nil end)
ns:On("UPDATE_SHAPESHIFT_FORM", function()
    local to = A.Form and A.Form() or nil
    local from = formWas
    formWas = to
    if to == from then return end
    BC.ForgetState()
    if InCombatLockdown() then BC.back = nil return end
    BC.back = BC.AfterForm(BC.back, BC.last, from, to, ns.formsNoList.IsShapeshift, GetTime())
end)
ns:On("PLAYER_REGEN_DISABLED", function() BC.back = nil end)
ns:On("PLAYER_DEAD", function() BC.back, BC.mine = nil, {} end)

-------------------------------------------------------------------------------
-- The key's edge: on the beat while it offers something of the cycle, as for a heal that's wanted
-------------------------------------------------------------------------------
BC.CYCLE = { cure = true, buff = true, friend = true, groupbuff = true, buffitem = true, back = true }
-- edge: the button's; on: offer it; restore(): its own colour again.
function BC.Glow(edge, on, restore)
    local P = ns.pulse
    if not (edge and P) then return end
    if on then
        if edge.flowCycle then return end
        edge.flowCycle = true
        edge:SetColorTexture(P.COLOR[1], P.COLOR[2], P.COLOR[3], 1)
        P.Add(edge)
    elseif edge.flowCycle then
        edge.flowCycle = nil
        P.Remove(edge)
        restore()
    end
end

-- Button 1, when Buffs is its job: is its key's step one of the cycle's? (Pure but for who has the job.) A heal, food, an
-- attack or a step out in the world isn't.
function BC.On1(s, has)
    if not (type(s) == "table" and has) or s.standby or s.yourKey or s.dim or s.rest then return false end
    return s.kind == "buff" or (s.kind == "form" and s.reason ~= nil) or false
end
function BC.Glow1(border, s)
    local J, P = ns.buttons, ns.pulse
    if not (border and border.edges and P) then return end
    local on = not InCombatLockdown() and BC.On1(s, J and J.Has and J.Has(1, "buffs"))
    if on then border:SetColor(P.COLOR[1], P.COLOR[2], P.COLOR[3]) end
    if on == (border.flowCycle or false) then return end
    border.flowCycle = on or nil
    for _, e in ipairs(border.edges) do if on then P.Add(e) else P.Remove(e, 1) end end
end

-------------------------------------------------------------------------------
-- What the key offered (the diagnostics)
-------------------------------------------------------------------------------
BC.log = {}
-- Pure: one offer in words. step: the key's (nil: nothing); why: for nothing.
function BC.OfferText(step, why)
    if not step then return "nothing: " .. tostring(why or "nothing is missing") end
    local what = tostring(step.spell or step.label or step.item or step.type or "a step")
    return what .. (step.target and (" on " .. tostring(step.target)) or "") .. (step.reason and (" (" .. tostring(step.reason) .. ")") or "")
end
-- Pure but for the list: noted when it isn't what stood there last. -> noted?
function BC.Note(log, text, clock, form)
    local last = log[#log]
    if last and last.text == text then return false end
    log[#log + 1] = { text = text, at = clock, form = form }
    while #log > BC.KEEP do table.remove(log, 1) end
    return true
end
-- Pure: why the key offers nothing: the first missing thing's own reason (BuffWatch.lua), else nothing is missing.
-- (26.53.102) own: false: not your own buffs. The rotation's reading is newer than the list, which is looked at every three
-- seconds: a buff that stood on its key at that look has no reason there, and Well Fed was named in its place.
function BC.NothingWhy(entries, title, own)
    for _, e in ipairs(entries or {}) do
        if e.why and (own ~= false or e.kind ~= "own") then return title(e) .. " is missing, but " .. e.why end
    end
    return nil
end
-- What stands on the Buffs button's key now, four times a second out of a fight (ExtraButton.lua's look).
function BC.Look()
    local J, BP, W = ns.buttons, ns.buttonPlan, ns.buffWatch
    if not (J and J.Where and BP) or InCombatLockdown() then return end
    local b = J.Where("buffs")
    if b == 0 then return end
    local step
    if b == 1 then step = E.shown
    else
        step = (BP.Plan(false)[b] or {}).key
        if step and step.standby then step = nil end
    end
    local why
    if not step and W then
        local BB = ns.buffButton
        local mine = b > 1 and BB.BuffDue() or nil
        why = b > 1 and BB.BuffWait() or BC.NothingWhy(W.entries, W.Title, b == 1 or mine ~= nil)
            or (mine and (tostring(mine.spell) .. " is due, but something else decides this key")) or nil
    end
    BC.Note(BC.log, BC.OfferText(step, why), date("%H:%M:%S"), A.Form and A.Form() or nil)
end
function BC.Lines()
    local J = ns.buttons
    local b = J and J.Where and J.Where("buffs") or 0
    local out = {}
    out[#out + 1] = b == 0 and "  the buff cycle: no button has the Buffs job" or string.format("  the buff cycle on button %d's key, its last %d changes (out of a fight):", b, #BC.log)
    for _, r in ipairs(BC.log) do out[#out + 1] = string.format("    %s %s%s", tostring(r.at), r.text, r.form and (" [" .. r.form .. "]") or "") end
    if #BC.answers > 0 then out[#out + 1] = "    presses with a buff, and what the game said:" end
    for _, r in ipairs(BC.answers) do
        out[#out + 1] = string.format("      %s button %s: %s on %s%s, %s: %s", tostring(r.at), tostring(r.b), tostring(r.spell), tostring(r.who),
            r.unit and (" (" .. tostring(r.unit) .. ")") or "", r.form and ("from " .. r.form) or "in no form", r.said or "no answer")
    end
    local n = BC.nearSaid
    out[#out + 1] = string.format("    is the enemy you target near? the game said near %d, far %d, nothing %d time(s) (nothing counts as near)", n.near, n.far, n.unknown)
    local held = BC.HeldNow(E.lastCtx)
    local off = BC.TakesOffWords(read())
    out[#out + 1] = "    your buffs now: " .. (held and ("waiting: " .. held) or "may be cast") .. (off and (" (" .. off:sub(1, 1):lower() .. off:sub(2, -2) .. ")") or "")
        .. (BC.RidingNow() and "; other people's, food and elixirs wait: you're on the move" or "") .. (BC.back and ("; the way back: " .. BC.back.form) or "")
    if E.groupStop then out[#out + 1] = "    your group's: " .. E.groupStop end
    for _, l in ipairs(ns.buffItems.UsedLines()) do out[#out + 1] = l end
    return out
end
