-------------------------------------------------------------------------------
-- Flow - Rotation/SpellQueue.lua
-- (26.53.62) What the game has queued to cast next, and when a press will be queued.
--
-- "When I'm performing an action and I hit one of my flow button hotkeys, can it queue that so I can have like heals
-- queued? And can we show like a little queue thing of what's going to cast next?"
--
-- The game does it by itself: it keeps ONE press made near the end of a cast or of the global cooldown and casts it
-- when it can. An add-on can't cast, nor keep a list of casts: one press, one cast. So this only shows what the game
-- does:
--   next    a press the game has kept: its spell's icon at the right end of the cast bar on the button's edge
--           (CastEdge.lua), with a name when it goes on someone else ("Regrowth: Ann"), until it goes off or falls away
--   when    the cast bar turns blue for the stretch in which a press will be kept; after an instant spell the last
--           stretch of the global cooldown shows there too (SQ.Gap)
--   early   a press made before that: the icon in grey for a moment. That press didn't count
-- Flow Cast Bar shows all three too, with the same icon (SQ.NewMark, SQ.Dress).
--
-- How it's known, best first:
--   1. the game's word: IsCurrentSpell is true for a spell that waits (one that isn't the spell being cast), and a
--      failed cast or "Another action is in progress" is a no
--   2. Flow's own reckoning: the press, how long before the end it came, how long the window is (the game's setting
--      SpellQueueWindow, else SQ.WINDOW), and no refusal
-- Where they disagree the game's word goes, and it's noted ("--- spell queue": SpellQueueLog.lua, which also keeps for
-- every press how long before the end it came and whether its spell followed: that says how long the window really is).
--
-- A channelled spell is no wall: a press cuts it short at once, unless it comes in the last stretch. So no press is too
-- early for a channel, only for the global cooldown at its start.
--
-- Nothing here touches a secure button but to hook its clicks. The icons are pictures of Flow's own, made with the
-- face's other parts out of a fight (PressFace.lua). It works only while a cast or a cooldown runs.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local SQ = {}
ns.spellQueue = SQ

SQ.WINDOW = 0.4        -- seconds: the game's own default, for a client without the setting
SQ.TICK = 0.05         -- seconds between looks while something runs
SQ.GREY = 0.6          -- how long a press that didn't count shows
SQ.AFTER = 0.5         -- a queued spell not begun this long after the end has fallen away
SQ.REFUSE = 0.3        -- a refusal this soon after a press is that press's
SQ.ASK = 0.15          -- the game has had this long to say a press waits
SQ.GCD = 1.6           -- a cooldown no longer than this is the global one
SQ.GCD_SPELL = 61304   -- the game's own name for the global cooldown

SQ.ways = {}           -- how the global cooldown was read, counted (the diagnostics)

function SQ.On()
    local r = ns.db and ns.db.rotation
    return not (type(r) == "table" and r.spellQueue == false)
end
-- Is it looked at, at all? For the buttons, or for Flow Cast Bar (CastBar.lua), which shows the same at its end.
function SQ.Watched() return SQ.On() or ns.castBar.Wants() end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
SQ.CVAR = "SpellQueueWindow"
-- The game's setting in milliseconds and its default (nil: this client has none).
function SQ.Setting()
    local get, def = GetCVar, GetCVarDefault
    local ok, v = pcall(get or tostring, SQ.CVAR)
    local okD, d = pcall(def or tostring, SQ.CVAR)
    return get and ok and tonumber(A.Safe(v)) or nil, def and okD and tonumber(A.Safe(d)) or nil
end
-- Seconds. (Read as each cast begins, so a change counts from the next one.)
function SQ.ReadWindow()
    local ms = SQ.Setting()
    SQ.ms = ms
    SQ.win = ms and ms >= 0 and ms / 1000 or SQ.WINDOW
    return SQ.win
end
function SQ.Window() return SQ.win or SQ.ReadWindow() end

-------------------------------------------------------------------------------
-- What runs now: SQ.busy = { kind = "cast" | "channel" | "gcd", spell, guid, s, e (the cast's), gs, ge (the global cooldown's) }
-------------------------------------------------------------------------------
-- Pure: when the next spell can begin. A channel doesn't hold one up: only the global cooldown does.
function SQ.FreeAt(b)
    if not b then return nil end
    local e = b.kind == "cast" and b.e or nil
    if b.ge and (not e or b.ge > e) then e = b.ge end
    return e
end
-- Pure: will a press now be kept? b: what runs; win: the window. -> true / false, seconds before the end it's for
--   (nil: nothing to wait for, the press goes at once)
function SQ.Reckon(b, now, win)
    local free = SQ.FreeAt(b)
    if free and now < free then return free - now <= win + 0.001, free - now end
    if b and b.kind == "channel" and b.e and now < b.e and b.e - now <= win then return true, b.e - now end
    return nil
end
-- Pure: is this moment in the stretch that turns the bar blue? (A channel's own last stretch, not its cooldown's. Never
-- while your line is out: the press then reels in, Interact, and the game keeps spells only.)
SQ.LINE = "Fishing"
function SQ.Open(b, now, win)
    if not b or (b.kind == "channel" and b.spell == SQ.LINE) then return false end
    if b.kind == "channel" then return b.e ~= nil and now < b.e and b.e - now <= win end
    return SQ.Reckon(b, now, win) == true
end
-- Pure: the last stretch of a global cooldown with no cast on: how far along the whole cooldown is (0..1), else nil.
function SQ.GapAt(b, now, win)
    if not (b and b.gs and b.ge) or b.ge <= b.gs or now >= b.ge or b.ge - now > win then return nil end
    return math.max(0, math.min(1, (now - b.gs) / (b.ge - b.gs)))
end

-- The global cooldown now: start, end (nil: none, or the game won't say). In a fight the times of cooldowns can be
-- hidden: then what the spell's own data says it sets off (GetSpellBaseCooldown's second answer), from its cast on.
function SQ.ReadGCD(spell, id, at)
    for _, what in ipairs({ SQ.GCD_SPELL, id or spell }) do
        local ok, s, d = pcall(A.CooldownRaw, what)
        if ok and type(s) == "number" and type(d) == "number" and s > 0 and d > 0 and d <= SQ.GCD then
            return s, s + d, what == SQ.GCD_SPELL and "the game" or "the spell"
        end
    end
    local ms = SQ.DataGCD(id)
    if ms and ms > 0 and at then return at, at + ms / 1000, "the spell's data" end
    return nil
end
-- Milliseconds of global cooldown a spell sets off, by the game's data (0: none; nil: not said).
function SQ.DataGCD(id)
    if not (GetSpellBaseCooldown and id) then return nil end
    local ok, _, ms = pcall(GetSpellBaseCooldown, id)
    ms = ok and A.Safe(ms) or nil
    return type(ms) == "number" and ms or nil
end

-- Something of yours began. at: when.
function SQ.Begin(kind, spell, id, guid, at)
    local b = { kind = kind, spell = spell, id = id, guid = guid, at = at }
    if kind ~= "gcd" then
        local s, e = ns.castEdge.Now()
        if s then b.s, b.e, b.e0 = s / 1000, e / 1000, e / 1000 end
    end
    SQ.busy = b
    SQ.ReadWindow()
    SQ.Wake()
    return b
end
-- The cast bar's reading of the same cast, every frame (CastEdge.lua): a hit that sets a cast back moves its end.
function SQ.Cast(s, e)
    local b = SQ.busy
    if b and b.kind ~= "gcd" and e then b.s, b.e = s / 1000, e / 1000 end
end

-------------------------------------------------------------------------------
-- A press: SQ.press = { t, spell, id, icon, who, left, est, state = "queued" | "early" | "gone", told, refused, words, ... }
-------------------------------------------------------------------------------
-- The game's words for "not yet": the only refusals that say a press came too early.
local soon
function SQ.TooSoon(msg)
    if type(msg) ~= "string" then return false end
    if not soon then
        soon = {}
        for _, name in ipairs({ "ERR_ABILITY_COOLDOWN", "ERR_SPELL_COOLDOWN", "SPELL_FAILED_NOT_READY", "SPELL_FAILED_SPELL_IN_PROGRESS" }) do
            if type(_G[name]) == "string" then soon[_G[name]] = true end
        end
    end
    return soon[msg] == true
end

-- A press of spell. o: { id, icon, who, bar = true (your own bars), gcd = ms it sets off, cd = its own cooldown still runs }
function SQ.Pressed(spell, now, o)
    o = o or {}
    local b = SQ.busy
    local est, left = SQ.Reckon(b, now, SQ.Window())
    -- (Off the global cooldown: it goes at once, beside what waits.)
    if est ~= nil and o.gcd == 0 and b.kind ~= "cast" then return nil end
    -- (Nothing holds it up: it goes at once, there's nothing to say.)
    if est == nil then
        if SQ.press and SQ.press.spell ~= spell then SQ.Drop("replaced", now); SQ.Paint(now) end
        return nil
    end
    local old = SQ.press
    if old then SQ.Drop("replaced", now, old.spell == spell) end
    est = est and not o.cd   -- (its own cooldown outlasts this one: "not ready yet")
    local p = { t = now, spell = spell, id = o.id, icon = o.icon, who = o.who, bar = o.bar, cd = o.cd, guid = o.guid,
        left = left, est = est and "queued" or "early", win = SQ.win, kind = b.kind, free = now + left, during = b.spell }
    p.state = p.est
    SQ.press = p
    SQ.Paint(now)
    SQ.Wake()
    return p
end

-- The press is over, however it went: kept for the record. again: the same spell was pressed once more; a refusal that
-- comes a moment later may still be this one's, so it waits in SQ.before.
function SQ.Drop(how, now, again)
    local p = SQ.press
    if not p then return end
    SQ.press = nil
    p.how = p.how or how
    if SQ.before then SQ.Record(SQ.before) end
    SQ.before = nil
    if again and not p.refused then p.over = now; SQ.before = p else SQ.Record(p) end
end
function SQ.Record(p)
    local L = ns.spellQueueLog
    if L then L.Keep(p) end
end

local function gone(p, now)
    if p.state == "queued" then p.state = "gone" end
    SQ.Paint(now)
end
-- The game refused a cast. guid: its number for the cast; words: what it said, if it did.
function SQ.Failed(spell, guid, now, words)
    local p, q = SQ.press, SQ.before
    -- (Two presses of one spell: an answer with the first one's number, or with none while only the first was too early.)
    if q and q.spell == spell and now - q.t <= SQ.REFUSE and not q.refused
        and ((guid and q.guid == guid) or (not (guid and p and p.guid == guid) and q.est == "early" and p and p.est == "queued" and p.t < now)) then
        q.refused, q.words = true, words
        return q
    end
    if not p or p.refused or p.spell ~= spell or (guid and p.guid and p.guid ~= guid) then return nil end
    p.refused, p.words, p.refusedAt = true, words, now
    if p.est == "early" or SQ.TooSoon(words) then
        if p.est == "queued" then p.odd = "Flow reckoned it was kept, the game refused it" end
        p.state, p.greyAt = "early", now
        SQ.Paint(now)
    else
        gone(p, now)
    end
    return p
end
-- The game's words, just before or after the failed cast they belong to. clicking: they came during the click itself.
function SQ.Said(msg, now, clicking)
    local p = SQ.press
    if not p or now - p.t > SQ.REFUSE or p.words then return end
    if p.refused then
        p.words = msg
        if p.state == "gone" and SQ.TooSoon(msg) then
            p.state, p.greyAt, p.odd = "early", now, "Flow reckoned it was kept, the game refused it"
            SQ.Paint(now)
        end
    elseif clicking then
        SQ.Failed(p.spell, nil, now, msg)
    end
end
-- A spell of yours began: the one that was waiting, or another in its place. cast: it has a cast bar or is a channel.
function SQ.Began(spell, now, cast)
    local p = SQ.press
    if not p then return nil end
    if p.spell == spell then
        p.after = now - p.free
        if p.est == "early" and not (p.refused or p.odd) and p.after >= -0.1 then p.odd = "Flow reckoned it was too early, and it went off" end
        SQ.Drop(p.after < -0.1 and "at once" or "followed", now)
    elseif cast then
        SQ.Drop("another spell went", now)
    end
    SQ.Paint(now)
    return p
end

-- Pure: does this client's IsCurrentSpell tell? yes / no: how often it said "waiting" for a press whose spell then
-- followed, and how often it never did. (Until it has shown that it does, its "no" counts for nothing.)
function SQ.Tells(yes, no) return (yes or 0) >= 3 and (no or 0) * 10 <= (yes or 0) end

-- One look at the press waiting. current: the game's answer (true / false; nil: it can't say, the same spell is being cast)
function SQ.Look(now, current, tells)
    local p = SQ.press
    if not p then return end
    if p.refused then
        -- (no more to ask)
    elseif current then
        p.told = p.told or now
        if p.state ~= "queued" then
            if p.est == "early" then p.odd = "Flow reckoned it was too early, the game kept it" end
            p.state, p.greyAt = "queued", nil
            SQ.Paint(now)
        end
    elseif current == false and now < p.free - 0.05 then
        if p.told then
            gone(p, now)
        elseif tells and p.state == "queued" and now - p.t >= SQ.ASK then
            p.odd = "Flow reckoned it was kept, the game says nothing waits"
            gone(p, now)
        end
    end
    -- (Gone from the screen, still watched: should its spell go off at the end after all, the window is longer than
    -- the setting says.)
    if p.state == "early" and now - (p.greyAt or p.t) >= SQ.GREY then
        p.state = "gone"
        SQ.Paint(now)
    end
    if now >= p.free + SQ.AFTER then
        SQ.Drop("nothing", now)
        SQ.Paint(now)
    end
end

-------------------------------------------------------------------------------
-- The picture
-------------------------------------------------------------------------------
local marks = {}
SQ._marks = marks   -- (tests)
-- Pure: the icon's side on a face this wide.
function SQ.Size(w) return math.floor(math.max(12, math.min(24, (w or 0) * 0.42)) + 0.5) end
-- The icon itself, without a place: whoever shows it says where (a button's face; Flow Cast Bar).
function SQ.NewMark(parent, side)
    local m = CreateFrame("Frame", nil, parent)
    m:SetSize(side, side)
    m.back = m:CreateTexture(nil, "BACKGROUND")
    m.back:SetPoint("TOPLEFT", -1, 1); m.back:SetPoint("BOTTOMRIGHT", 1, -1)
    m.tex = m:CreateTexture(nil, "ARTWORK")
    m.tex:SetAllPoints()
    m.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    m.name = m:CreateFontString(nil, "OVERLAY")
    m.name:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
    m.name:SetPoint("LEFT", m, "RIGHT", 3, 0)
    m:Hide()
    return m
end
-- What it shows for a press. how: SQ.Shows' word.
function SQ.Dress(m, p, how)
    local grey = how == "early"
    local c = grey and ns.theme.muted or ns.theme.queued
    m.back:SetColorTexture(c[1], c[2], c[3], 1)
    m.tex:SetTexture(p.icon or 134400)
    m.tex:SetDesaturated(grey)
    m.tex:SetVertexColor(grey and 0.6 or 1, grey and 0.6 or 1, grey and 0.6 or 1)
    m.name:SetText(p.who and not grey and (p.spell .. ": " .. p.who) or "")
    m.state = how
    m:Show()
end
-- One face's icon, at the right end of its cast bar (made with the face's other parts: PressFace.lua).
function SQ.MarkFor(parent)
    local m = marks[parent]
    if m or not parent then return m end
    local ok, w = pcall(parent.GetWidth, parent)
    m = SQ.NewMark(parent, SQ.Size(ok and A.Safe(w) or 0))
    m:SetPoint("CENTER", parent, "BOTTOMRIGHT", 0, 1)
    m:SetFrameLevel(parent:GetFrameLevel() + 8)
    marks[parent] = m
    parent.flowQueue = m
    return m
end
-- Pure: what to draw for a press. -> "queued" | "early" | nil
function SQ.Shows(p)
    if not p then return nil end
    if p.state == "queued" then return "queued" end
    -- (A press of your own bars that came to nothing isn't Flow's to tell.)
    return p.state == "early" and not p.bar and "early" or nil
end
-- Pure: which face it goes on: one that shows the cast bar, else the press's own, else button 1's picture. A key's big
-- icon before a small one. all: { ["2:key"] = frame }; during: the spell being cast; spell: the one waiting.
function SQ.FaceFor(all, during, spell, visible, fallback)
    for _, want in ipairs({ during or false, spell or false }) do
        local best, bestId
        for id, f in pairs(want and all or {}) do
            if f.faceSpell == want and visible(f) then
                local rank = (id:find(":key", 1, true) and "0" or "1") .. id
                if not bestId or rank < bestId then best, bestId = f, rank end
            end
        end
        if best then return best end
        -- (The cast bar of a spell no press holds is on button 1's picture.)
        if want == during and during and fallback and visible(fallback) then return fallback end
    end
    return fallback and visible(fallback) and fallback or nil
end
local function isVisible(f) return f.IsVisible and f:IsVisible() and true or false end

local up   -- the mark on screen
function SQ.Paint(now, all, visible, fallback)
    local p = SQ.press
    local how = SQ.Shows(p)
    ns.castBar.Next(p, how)
    if not SQ.On() then how = nil end
    local face
    if how then
        local PF = ns.pressFace
        face = SQ.FaceFor(all or PF and PF.Faces() or {}, p.during, p.spell, visible or isVisible, fallback or _G.FlowRotationIcon)
    end
    local m = face and SQ.MarkFor(face) or nil
    if up and up ~= m then up:Hide() end
    up = m
    if not m then return nil end
    SQ.Dress(m, p, how)
    return m, now
end

-------------------------------------------------------------------------------
-- Reading the game
-------------------------------------------------------------------------------
-- Who a helpful spell goes on, when that isn't you. sentTo: the name the game gave with the cast; unit: the press's.
function SQ.Who(spell, sentTo, unit)
    if A.Harmful(spell) ~= false then return nil end
    local name = sentTo
    if name == nil then
        local ranged = true
        if C_Spell and C_Spell.SpellHasRange then
            local ok, r = pcall(C_Spell.SpellHasRange, spell)
            ranged = not ok or ns.rotation.Yes(r, true)
        end
        unit = unit or "target"
        -- (No unit on the press: the game takes your friendly target, else you. ns.SecureUnit.)
        local okU, helps = pcall(function() return UnitExists(unit) and ns.rotation.Yes(UnitCanAssist("player", unit), false) end)
        if not (ranged and okU and helps) then return nil end
        local okN, n = pcall(UnitName, unit)
        name = okN and A.Safe(n) or nil
    end
    if type(name) ~= "string" or name == "" then return nil end
    name = name:match("^[^-]+") or name
    if name == A.Safe((UnitName("player"))) then return nil end
    return name
end

-- What a click of a secure button casts: the spell and its unit (nil: no spell). get: the game's own reader.
function SQ.ReadPress(btn, button, get)
    get = get or SecureButton_GetModifiedAttribute or function(f, name) return f:GetAttribute(name) end
    if get(btn, "type", button) ~= "spell" then return nil end
    local spell = get(btn, "spell", button)
    if spell == nil or spell == "" then return nil end
    local unit = get(btn, "unit", button)
    return spell, unit ~= "" and unit or nil
end
-- Pure: is this the half of a click that casts? down: the key went down (nil: a client that doesn't say).
function SQ.Acts(down, useKeyDown) return down == nil or (down and true or false) == (useKeyDown and true or false) end

local function facts(spell, id)
    local name, icon, _, sid = A.SpellInfo(id or spell)
    return name or (type(spell) == "string" and spell) or nil, icon, id or sid
end
local clicking   -- the press whose click runs now
function SQ.OnPreClick(btn, button, down, now, get)
    if not SQ.Watched() or button == "RightButton" then return end
    now = now or GetTime()
    local spell, unit = SQ.ReadPress(btn, button, get)
    local L = ns.spellQueueLog
    -- (The key coming up counts whatever the press holds by then: a cast line has made it Interact.)
    if L and down == false then L.Key(btn, button, down, nil, now) end
    if not spell then return end
    local name, icon, id = facts(spell)
    if L and name and down then L.Key(btn, button, down, name, now) end
    if not SQ.busy or not name or not SQ.Acts(down, ns.clickSlots.UseKeyDown()) then return end
    local _, left = SQ.Reckon(SQ.busy, now, SQ.Window())
    clicking = SQ.Pressed(name, now, { id = id, icon = icon, who = SQ.Who(name, nil, unit), gcd = SQ.DataGCD(id),
        cd = (A.Cooldown(name) or 0) > (left or 0) + 0.05 or nil })
end
function SQ.OnPostClick() clicking = nil end

-- UNIT_SPELLCAST_SENT: the game took a press and sent it. During a cast that's one it may keep; from your own bars it's
-- the first Flow hears of it.
function SQ.OnSent(spell, id, target, guid, now)
    local b = SQ.busy
    if not b then return end
    local name, icon, sid = facts(spell, id)
    if not name then return end
    local p = SQ.press
    if p and p.spell == name and not p.guid and not p.refused and (clicking == p or now - p.t <= SQ.REFUSE or now >= p.free - 0.1) then
        p.guid, p.sent = guid, now
        if target ~= nil then
            p.who = SQ.Who(name, target)
            SQ.Paint(now)
        end
        return
    end
    if clicking or not SQ.Watched() then return end
    local _, left = SQ.Reckon(b, now, SQ.Window())
    if not left or left <= 0.05 then return end
    p = SQ.Pressed(name, now, { id = sid, icon = icon, who = SQ.Who(name, target or ""), gcd = SQ.DataGCD(sid), bar = true, guid = guid })
    if p then p.sent = now end
end

-- The game says one of your spells waits, and it wasn't a press Flow saw: looked for on your own bars.
-- slots, action, current: the game's, or a test's.
SQ.SWINGS = { [6603] = true, [75] = true, [5019] = true }   -- (Attack, Auto Shot, Shoot: on or off, never waiting)
function SQ.OnBars(now, slots, action, current)
    local b = SQ.busy
    if not b or SQ.press or not SQ.Watched() then return nil end
    local _, left = SQ.Reckon(b, now, SQ.Window())
    if not left then return nil end
    action, current = action or GetActionInfo, current or IsCurrentAction
    if not (action and current) then return nil end
    for slot = 1, slots or 120 do
        local ok, on = pcall(current, slot)
        if ok and A.Safe(on) then
            local okA, kind, id = pcall(action, slot)
            if okA and kind == "spell" and id and not SQ.SWINGS[id] and SQ.DataGCD(id) ~= 0 then
                local name, icon = facts(nil, id)
                if name and name ~= b.spell then
                    local p = SQ.Pressed(name, now, { id = id, icon = icon, who = SQ.Who(name), bar = true })
                    if p then SQ.Look(now, true) end
                    return p
                end
            end
        end
    end
end

-- One look while something runs: the global cooldown, the game's answer about the press, and what's over.
function SQ.Tick(now)
    local b = SQ.busy
    if b then
        if not b.ge and now - b.at <= 0.35 then
            local s, e, how = SQ.ReadGCD(b.spell, b.id, b.at)
            if s and e > now then
                b.gs, b.ge = s, e
                SQ.ways[how] = (SQ.ways[how] or 0) + 1
                if b.kind == "gcd" then ns.castBar.Global(b) end
            end
        end
        local over = math.max(b.at + 0.35, b.e or 0, b.ge or 0)
        if now >= over + (SQ.press and SQ.AFTER or 0.1) then SQ.busy = nil end
    end
    local p = SQ.press
    if p then
        -- (A hit that set the cast back moved the end the press waits for.)
        local free = SQ.FreeAt(b)
        if b and b.kind == "cast" and free and math.abs(free - p.free) > 0.02 and free > now and b.spell == p.during then
            p.moved = p.moved or math.abs(free - p.free) > 0.05 or nil
            p.free = free
        end
        local current
        if p.spell ~= p.during then current = SQ.IsCurrent(p.id or p.spell) end
        SQ.Look(now, current, ns.spellQueueLog and ns.spellQueueLog.Tells() or false)
    end
    if SQ.before and now - SQ.before.t > SQ.REFUSE then
        SQ.Record(SQ.before)
        SQ.before = nil
    end
    return SQ.busy ~= nil or SQ.press ~= nil or SQ.before ~= nil
end
function SQ.IsCurrent(spell)
    local ok, r = pcall(A.IsCurrent, spell)
    if ok then return r end
    return nil
end

-- For the cast bar (CastEdge.lua). While casting: is the bar blue? With no cast: the last stretch of the global
-- cooldown, how far along it is, and the spell whose faces show it (nil: nothing).
function SQ.Blue(now) return SQ.busy ~= nil and SQ.On() and SQ.Open(SQ.busy, now, SQ.Window()) end
function SQ.Gap(now)
    local b = SQ.busy
    if not b or not SQ.On() then return nil end
    local p = SQ.GapAt(b, now, SQ.Window())
    if p then return p, b.spell end
end

local driver = CreateFrame("Frame")
driver:Hide()
ns.perf.SetOnUpdate(driver, function(self)
    if not SQ.Tick(GetTime()) then self:Hide() end
end, SQ.TICK)
function SQ.Wake() driver:Show() end
SQ._driver = driver   -- (tests)

local function mine(unit) return unit == "player" and SQ.Watched() end
local function named(id)
    id = A.Safe(id)
    return id and (A.SpellInfo(id)) or nil, id
end
-- A cast or a channel began. kind: "cast" | "channel"
function SQ.OnStart(kind, guid, id, now)
    local name, sid = named(id)
    if name then SQ.Began(name, now, true) end
    SQ.Begin(kind, name, sid, A.Safe(guid), now)
end
-- A spell went off: the end of a cast, or an instant one. (The game also says it for a passive of yours that did
-- something: those set off no global cooldown, so nothing new runs.)
function SQ.OnSucceeded(guid, id, now)
    local name, sid = named(id)
    guid = A.Safe(guid)
    local b = SQ.busy
    if b and b.kind ~= "gcd" and ((guid and b.guid == guid) or (not (guid and b.guid) and name == b.spell)) then
        if b.kind == "cast" then b.e = math.min(b.e or now, now) end
        return
    end
    if name then SQ.Began(name, now) end
    local s, e = SQ.ReadGCD(name, sid, now)
    -- (Only a cooldown that this spell set off: it began as the spell went, and it isn't the one already running.)
    if b and s and math.abs(s - (b.gs or b.at)) < 0.1 then return end
    if s and e > now and math.abs(now - s) <= 0.3 then SQ.Begin("gcd", name, sid, guid, now)
    elseif (not b or (SQ.FreeAt(b) or b.at) <= now) and SQ.DataGCD(sid) ~= 0 then SQ.Begin("gcd", name, sid, guid, now) end   -- (not said yet: Tick reads it)
end
-- Your cast ended before its time: moving, a kick, Escape.
function SQ.OnStopped(guid, now)
    local b = SQ.busy
    guid = A.Safe(guid)
    if not b or b.kind == "gcd" or (guid and b.guid and guid ~= b.guid) then return end
    if b.e and b.e > now then
        b.e = now
        if SQ.press then SQ.press.moved = true end
    end
end

ns:On("UNIT_SPELLCAST_START", function(unit, guid, id) if mine(unit) then SQ.OnStart("cast", guid, id, GetTime()) end end)
ns:On("UNIT_SPELLCAST_CHANNEL_START", function(unit, guid, id) if mine(unit) then SQ.OnStart("channel", guid, id, GetTime()) end end)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, guid, id) if mine(unit) then SQ.OnSucceeded(guid, id, GetTime()) end end)
for _, ev in ipairs({ "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTED" }) do
    ns:On(ev, function(unit, guid) if mine(unit) then SQ.OnStopped(guid, GetTime()) end end)
end
for _, ev in ipairs({ "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_FAILED_QUIET" }) do
    ns:On(ev, function(unit, guid, id)
        if not (mine(unit) and (SQ.press or SQ.before)) then return end
        local name = named(id)
        if name then SQ.Failed(name, A.Safe(guid), GetTime()) end
    end)
end
ns:On("UNIT_SPELLCAST_SENT", function(unit, target, guid, id)
    if not (mine(unit) and SQ.busy) then return end
    local _, sid = named(id)
    if sid then SQ.OnSent(nil, sid, A.Safe(target), A.Safe(guid), GetTime()) end
end)
ns:On("UI_ERROR_MESSAGE", function(_, msg) if SQ.press then SQ.Said(A.Safe(msg), GetTime(), clicking ~= nil and clicking == SQ.press) end end)
ns:On("CURRENT_SPELL_CAST_CHANGED", function() if SQ.busy and not SQ.press and not clicking then SQ.OnBars(GetTime()) end end)

-- Every button that casts for you: the four, and each one's small icons for the mouse.
SQ.BUTTONS = { "FlowCastButton", "FlowBuffButton", "FlowButton3", "FlowButton4", "FlowKeySlot1", "FlowKeySlot2", "FlowKeySlot3", "FlowKeySlot4" }
local hooked = {}
SQ._hooked = hooked
function SQ.Hook(btn)
    if not btn or hooked[btn] or not (btn.HookScript and btn.GetObjectType and btn:GetObjectType() == "Button") then return false end
    hooked[btn] = true
    btn:HookScript("PreClick", function(self, button, down)
        local ok, err = pcall(SQ.OnPreClick, self, button, down)
        if not ok then clicking = nil; ns:Log("buttons", "spell queue: " .. tostring(err)) end
    end)
    btn:HookScript("PostClick", SQ.OnPostClick)
    return true
end
function SQ.HookAll()
    local n = 0
    for _, name in ipairs(SQ.BUTTONS) do if SQ.Hook(_G[name]) then n = n + 1 end end
    for _, f in pairs(ns.pressFace and ns.pressFace.Faces() or {}) do if SQ.Hook(f) then n = n + 1 end end
    return n
end
ns.perf.NewTicker(5, SQ.HookAll)
ns:On("PLAYER_REGEN_DISABLED", function() SQ.HookAll() end)

ns:Register("testAside", "spell queue", { of = function() return SQ end, none = { "busy", "press", "before", "win", "ms" }, empty = { "ways" } })

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "combat",
        window = "buttons", part = "looks", label = "Show what's queued to cast next",
        note = "(a small icon by the cast bar)",
        tip = "The game keeps one press made just before a cast or the global cooldown ends, and casts it as soon as it can. The cast bar on your buttons turns blue "
            .. "when a press will be kept, and the spell's small icon stands beside it until it goes. In grey: you pressed too early, press again. The latest press replaces the one before.",
        synonyms = { "queue", "spell queue", "next spell", "cast bar", "early" },
        get = function() return SQ.On() end,
        set = function(on)
            ns.db.rotation = ns.db.rotation or {}
            ns.db.rotation.spellQueue = on and true or false
            if not on then
                if not SQ.Watched() then SQ.busy, SQ.press, SQ.before = nil, nil, nil end
                SQ.Paint(GetTime())
            end
        end,
    })
end
