-- Press audit: does the key cast what the icon shows?
-- At every press of your Flow key, Flow notes what the big icon showed, what
-- the key was really set to cast at that instant, whether a fight was on
-- (and for how long), and which spell the game then sent. A press where the
-- icon and the key disagree is kept, with a screenshot taken at that moment,
-- so "it showed Moonfire and cast Wrath" can be looked at afterwards instead
-- of guessed at: /flow audit, and the diagnostics.
--
--   /flow audit            the tally and the last disagreements
--   /flow audit shots off  no screenshots (on by default: at most one every
--                          20 s, 8 a session; they go to the game's
--                          Screenshots folder)
--   /flow audit reset
--   /flow mark [note]      "it just happened": notes the moment with what the
--                          icon and the key are right now, and a screenshot

local _, ns = ...
local A, E = ns.api, ns.rotation
local Au = {}
ns.audit = Au

Au.WINDOW = 0.7       -- a cast sent this soon after a press belongs to it
Au.KEEP = 25          -- disagreements kept
Au.SHOT_EVERY = 20    -- seconds between screenshots
Au.SHOT_MAX = 8       -- per session

local function db() return ns.db.audit end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Do the icon and the key agree? icon / set: the spell (or item) the big
-- icon shows and the one the key is set to. nil on either side means there's
-- nothing to compare (a game command on the key, an action, nothing shown).
function Au.Agree(icon, set)
    if icon == nil or set == nil then return true end
    return icon == set
end

-- What a press came to: "ok" (the game sent what the icon showed), "key"
-- (it sent what the key was set to, which the icon didn't show), "other"
-- (something else), "nothing" (no cast followed: the game refused it, or you
-- were mid-cast).
-- (0.35.760) useOf(item) -> the spell an item casts (a Silk Bandage casts "First Aid"): an item pressed
-- that sent its own spell is "ok", not "something else" (button 2: "icon item:6450, cast First Aid").
-- refused: the game said no to the press itself ("Not enough mana"): a cast that follows is another
-- key's, not this one's ("icon Healing Touch, cast Wrath": your next press, not this).
function Au.Judge(press, cast, useOf)
    if not cast then return "nothing" end
    if press.icon == nil or cast == press.icon then return "ok" end
    if cast == press.set then return "key" end
    if useOf then
        local u = (press.icon and useOf(press.icon)) or (press.set and useOf(press.set))
        if u and u == cast then return "ok" end
    end
    if press.refused then return "nothing" end
    return "other"
end
-- The spell an item casts when used ("item:6450" -> "First Aid"), or nil.
function Au.ItemUse(item)
    local id = type(item) == "string" and tonumber(item:match("^item:(%d+)")) or (type(item) == "number" and item) or nil
    if not id then return nil end
    local f = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not f then return nil end
    local ok, name = pcall(f, id)
    name = ok and A.Safe(name) or nil
    return type(name) == "string" and name or nil
end

-- One kept line: "00:12:31 icon Moonfire, key set to Wrath, cast Wrath; in a
-- fight for 0.3 s; advice Moonfire".
function Au.Line(r)
    local fight = r.combat and (r.sinceFight and string.format("in a fight for %.1f s", r.sinceFight) or "in a fight") or "not in a fight"
    return string.format("%s%s icon %s, key set to %s%s, cast %s; %s%s%s%s", r.at or "?", r.b and (" button " .. r.b .. ":") or "",
        tostring(r.icon), tostring(r.set), r.unit and (" on " .. tostring(r.unit)) or "",
        tostring(r.cast or "nothing"), fight, r.advice and ("; advice " .. r.advice) or "",
        r.lockedTo and ("; locked to " .. r.lockedTo) or "", r.shot and "; screenshot" or "")
end

function Au.Report(data)
    local out = {}
    local n = data.counts or {}
    local total = (n.ok or 0) + (n.key or 0) + (n.other or 0) + (n.nothing or 0)
    if total == 0 then
        out[1] = "no key presses recorded yet."
        return out
    end
    out[1] = string.format("%d key presses: %d cast what the icon showed, %d cast the key's spell while the icon showed another, %d cast something else, %d cast nothing",
        total, n.ok or 0, n.key or 0, n.other or 0, n.nothing or 0)
    out[2] = string.format("the icon and the key disagreed at %d press(es)%s", data.disagreed or 0,
        (data.disagreed or 0) > 0 and ":" or " (the key casts what the icon shows).")
    -- (0.35.729) Buttons 2, 3 and 4: their own tally.
    local o = data.others or {}
    local ot = (o.ok or 0) + (o.key or 0) + (o.other or 0) + (o.nothing or 0)
    if ot > 0 then
        table.insert(out, 2, string.format("buttons 2-4: %d presses: %d cast what the icon showed, %d what the press was set to while the icon showed another, %d something else, %d nothing",
            ot, o.ok or 0, o.key or 0, o.other or 0, o.nothing or 0))
    end
    for i = #(data.list or {}), math.max(1, #(data.list or {}) - 11), -1 do out[#out + 1] = "  " .. Au.Line(data.list[i]) end
    return out
end

-------------------------------------------------------------------------------
-- Recording
-------------------------------------------------------------------------------

local last          -- the press waiting for its cast
local shots, shotAt = 0, -math.huge

local function keep(r)
    local d = db()
    d.list[#d.list + 1] = r
    while #d.list > Au.KEEP do table.remove(d.list, 1) end
end

local function shoot()
    if db().shots == false or type(Screenshot) ~= "function" then return false end
    if shots >= Au.SHOT_MAX or GetTime() - shotAt < Au.SHOT_EVERY then return false end
    shots, shotAt = shots + 1, GetTime()
    return (pcall(Screenshot))
end

local function settle(cast)
    if not last then return end
    local d = db()
    local kind = Au.Judge(last, cast, Au.ItemUse)
    d.counts[kind] = (d.counts[kind] or 0) + 1
    if last.kept then last.kept.cast = cast end
    last = nil
end

-- Forgets the press still waiting for its cast (the tests: a press they made
-- must not be counted into your tally at your next real press, nor into the
-- next run of the test).
function Au._Forget() last = nil end

-- A press of the key itself (Cast.lua calls it; not Ctrl / Shift / Alt + key).
--   icon: what the big icon shows; set: what the key is set to cast now
function Au.Press(icon, set, inCombat, sinceFight, lockedTo)
    if last then settle(nil) end   -- the press before got no cast
    local advice = E.current and (E.current.spell or E.current.label) or nil
    last = { t = GetTime(), icon = icon, set = set, combat = inCombat, sinceFight = sinceFight }
    if not Au.Agree(icon, set) then
        local d = db()
        d.disagreed = (d.disagreed or 0) + 1
        local r = { at = date("%H:%M:%S"), icon = icon, set = set, combat = inCombat, sinceFight = sinceFight,
                    advice = advice, lockedTo = lockedTo }
        r.shot = shoot() or nil
        keep(r)
        last.kept = r
        ns:Log("press", "icon and key disagree: " .. Au.Line(r))
    end
end

-------------------------------------------------------------------------------
-- Buttons 2, 3 and 4 (0.35.729)
-------------------------------------------------------------------------------
-- "Sometimes it shows me ... I'm going to cast like a buff, and it does a heal, or I'm going to cast a
-- heal, and then it does a buff ... It needs to be guaranteed to be working." The audit only watched
-- Flow's key. Now every press of the other buttons is judged the same way: what its icon showed for
-- that press, what the press was set to cast and on whom, and what the game sent. A disagreement is
-- kept (with a screenshot, as for the key) and noted in Flow's problems list.
Au.OTHERS = { FlowBuffButton = 2, FlowButton3 = 3, FlowButton4 = 4 }
Au.REPEAT = 0.3       -- a second PostClick this soon is the same press (key down and key up)
local other, sent = nil, nil

-- Pure: the press of button 2 a click name stands for ("careshift" -> "shift"), or nil (the key itself).
function Au.CareSlot(button, names)
    for slot, name in pairs(names or {}) do if name == button then return slot end end
    return nil
end

local function settleOther(cast)
    if not other then return end
    local d = db()
    d.others = d.others or {}
    local kind = Au.Judge(other, cast, Au.ItemUse)
    d.others[kind] = (d.others[kind] or 0) + 1
    if other.kept then other.kept.cast = cast end
    if kind == "other" or (kind == "key" and other.icon ~= nil) then
        local r = other.kept or { at = date("%H:%M:%S"), icon = other.icon, set = other.set, b = other.b, unit = other.unit, combat = other.combat }
        r.cast = cast
        if not other.kept then r.shot = shoot() or nil; keep(r) end
        ns:Log("press", "button " .. other.b .. ": " .. Au.Line(r))
        if ns.problems and ns.problems.Note then
            pcall(ns.problems.Note, "press", "button " .. other.b, "it showed one thing and cast another (see the press audit)")
        end
    end
    other = nil
end

-- What a press of one of these buttons showed and was set to. btn: the button; button: the click's name.
local function pressOf(btn, b, button)
    local get = SecureButton_GetModifiedAttribute
    local function attr(name) if get then return get(btn, name, button) end return btn:GetAttribute(name) end
    local set, unit = attr("spell") or attr("item"), attr("unit")
    local s
    if b == 2 then
        local K, BB = ns.careKeys, ns.buffButton
        local slot = K and Au.CareSlot(button, K.BUTTON)
        if slot and K.HeldStep then s = K.HeldStep(slot) elseif BB and BB.Current then s = BB.Current() end
    else
        local X, Q = ns.extraButtons, ns.queue
        local mod = Q and ns.heldRing.Mod() or nil   -- (0.35.864: the press held, ringed on its small icon whether or not the big icon shows it)
        local i = X and X.HeldIndex and X.HeldIndex(mod)
        s = (i and btn.flowSteps and btn.flowSteps[i]) or btn.flowStep
    end
    return { icon = s and (s.spell or s.item) or nil, set = set, unit = unit or (s and s.unit) }
end

local function onClick(btn, button)
    local b = Au.OTHERS[btn:GetName() or ""]
    if not b or button == "RightButton" then return end
    local now = GetTime()
    if other and other.b == b and now - other.t < Au.REPEAT then return end
    if other then settleOther(nil) end
    local okP, p = pcall(pressOf, btn, b, button)
    if not okP then return end
    other = { t = now, b = b, icon = p.icon, set = p.set, unit = p.unit, combat = InCombatLockdown() and true or false }
    if not Au.Agree(p.icon, p.set) then
        local r = { at = date("%H:%M:%S"), icon = p.icon, set = p.set, b = b, unit = p.unit, combat = other.combat }
        r.shot = shoot() or nil
        keep(r)
        other.kept = r
    end
    -- (The game sends the cast during the click, before PostClick: take it if it just came.)
    if sent and now - sent.t <= Au.REPEAT then settleOther(sent.spell) end
end

local hooked = {}
local function hookAll()
    for name in pairs(Au.OTHERS) do
        local btn = _G[name]
        if btn and not hooked[name] and btn.HookScript then
            hooked[name] = true
            btn:HookScript("PostClick", onClick)
        end
    end
end
if C_Timer and C_Timer.NewTicker then ns.perf.NewTicker(5, hookAll) end

ns:On("UNIT_SPELLCAST_SENT", function(unit, _, _, spellID)
    if unit ~= "player" then return end
    local spell = (A.SpellInfo(A.Safe(spellID) or 0))
    sent = { t = GetTime(), spell = spell }
    if other and GetTime() - other.t <= Au.WINDOW then settleOther(spell)
    elseif other then settleOther(nil) end
    if not last then return end
    if GetTime() - last.t > Au.WINDOW then settle(nil) return end
    settle(spell)
end)

ns:OnLoad(function(saved)
    saved.audit = saved.audit or {}
    saved.audit.list = saved.audit.list or {}
    saved.audit.counts = saved.audit.counts or {}
end)
ns:PerCharacter("audit")

ns.commands.audit = function(arg)
    arg = (arg or ""):lower()
    local d = db()
    if arg == "reset" then
        wipe(d.list); wipe(d.counts); d.disagreed = nil
        ns:Print("press audit cleared")
        return
    end
    local shotsArg = arg:match("^shots%s+(o[nf]f?)$")
    if shotsArg then
        d.shots = (shotsArg == "on")
        ns:Print("press audit screenshots: " .. shotsArg)
        return
    end
    ns:Print("press audit (does the key cast what the icon shows?):")
    for _, line in ipairs(Au.Report(d)) do print("  " .. line) end
    print("  /flow audit reset   /flow audit shots on|off   /flow mark [note]")
end

-- "It just happened": the moment, as Flow sees it, and a screenshot.
ns.commands.mark = function(arg)
    local C = ns.cast
    local held = C and C.Held and C:Held()
    local shot = shoot()
    ns:Log("mark", string.format("%s | icon %s | key locked to %s | advice %s | in a fight %s%s",
        (arg and arg ~= "") and arg or "(no note)", tostring(E.iconShows), tostring(held and held.spell),
        tostring(E.current and (E.current.spell or E.current.label)), tostring(InCombatLockdown() and true or false),
        shot and " | screenshot" or ""))
    ns:Print("marked for the diagnostics" .. (shot and ", with a screenshot." or "."))
end

ns:Register("help", "audit", { order = 48, title = "Press audit", lines = {
    "/flow audit: how often your key cast what the icon showed, and each press where the two disagreed (a screenshot is taken then).",
    "/flow mark [note]: note the moment something looked wrong, with a screenshot, for the diagnostics.",
} })

-- (0.35.760) The game refused the press itself ("Not enough mana", "Out of range"): a cast that follows
-- within the window is another key's, so the press is "nothing", not "something else".
Au.REFUSE_SECS = 0.4
ns:On("UI_ERROR_MESSAGE", function(_, message)
    local now = GetTime()
    local text = A.Safe(message)
    for _, p in ipairs({ last, other }) do
        if p and now - (p.t or 0) <= Au.REFUSE_SECS and not p.refused then p.refused = text or true end
    end
end)
