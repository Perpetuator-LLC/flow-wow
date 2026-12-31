-------------------------------------------------------------------------------
-- Flow - Crafting/CraftForm.lua (26.53.90)
-- Flow's Make buttons take you out of a form that forbids crafting, then make the thing.
--
-- "I clicked make 4, and it just kept telling me that I was shape-shifted, and it almost feels like it
-- should just break me out of that."
--
-- What the game allows, looked up and not guessed:
--   * CancelShapeshiftForm() (the game's /cancelform) is protected: an add-on may not call it, in a fight or
--     out of one. The game's own "leave the form when needed" setting (autoUnshift) didn't help the crafts Flow
--     started (combat logs, 14 November to 30 December: 9 refused, "You are in shapeshift form").
--   * A secure button of Flow's may cast the form's own spell again, which leaves the form.
--   * Starting a craft needs your click (the game's rule for C_TradeSkillUI.CraftRecipe), so Flow never starts one
--     from an event: that would be a blocked action.
-- So while you're in such a form and the mouse is on a Make button, a secure button lies exactly over it. A press
-- and its release are two clicks to the game (as in Nav/MapOpen.lua): the press leaves the form, the release makes
-- the thing. One click, when the server has taken the form off by the time you let go. When it hasn't, nothing is
-- sent to be refused: the form goes a moment later and the box says to press Make once more.
--
-- Which recipes: by what the game did (FormSpells.lua's record, FlowDB.facts.forms), the recipe in this form first,
-- then in another one. Not seen yet: everything but First Aid is taken for refused. The same logs have three kinds of
-- bandage made in Cat, Bear and Travel Form, and cooking refused in all of them.
--
-- The secure button is never a child of the box nor anchored to it (the box would become protected, and couldn't be
-- shown or hidden in a fight). It's gone as a fight starts, and then everything is as it was.
--
-- Not Flow's: standing up, getting off a mount and standing still are left to the game and to you.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local F = {}
ns.craftForm = F

-- The game's own numbers for shapeshifts (GetShapeshiftFormID): Cat, Tree of Life, Travel, Aquatic, Bear, Dire Bear,
-- Ghost Wolf, the two flight forms, Moonkin. Not Shadowform, stealth, stances or auras: those don't count as one.
F.SHAPES = { [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [8] = true, [16] = true, [27] = true, [29] = true, [31] = true }
F.GHOST_WOLF, F.GHOST_WOLF_SPELL = 16, 2645   -- (a shaman's: it stands on no stance bar)
F.FINE = { ["First Aid"] = true }             -- seen made in Cat, Bear and Travel Form
F.WAIT = 1.5       -- seconds the form has to go before Flow takes it that it won't
F.SAY = 20         -- seconds the box says what to do next
F.KEEP = 6         -- clicks kept for the diagnostics
F.WAYS = { "spell", "cancelaura" }   -- the form's own spell again; then the game's "cancel this effect"
F.way = 1          -- which of them (the next one after the form stayed; past the last: neither works)
F.log = {}         -- the last clicks, for the diagnostics

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Is it a shapeshift? id: the game's number for it (nil: not told); name: its name.
function F.IsShape(id, name)
    if id and F.SHAPES[id] then return true end
    local FN = ns.formsNoList
    return (FN and FN.IsShapeshift(name)) and true or false
end

-- Does the game refuse this recipe in this form? rec: what Flow saw the game do with it
-- ({ keep, out, no = { [form] = true } }; nil: never seen in a form); prof: its profession.
function F.Refuses(form, rec, prof)
    if not form then return false end
    rec = rec or {}
    local keep, out, no = rec.keep or {}, rec.out or {}, rec.no or {}
    if no[form] or out[form] then return true end
    if keep[form] then return false end
    -- (Not in this one: a recipe is barred from shapeshifts or it isn't.)
    if next(no) or next(out) then return true end
    if next(keep) then return false end
    return not F.FINE[prof or ""]
end

-- What a click on Make does. s: { fight, form, refuses, mounted, air, moving, needs, stuck }
--   "make"     the plain craft; what stands in its way is the game's to say (moving, mounted)
--   "leave"    leave the form, then make it
--   "station"  you're not at what it needs (a fire, an anvil): leaving the form would be for nothing
--   "stuck"    neither way got you out: you have to
function F.Plan(s)
    if s.fight or not (s.form and s.refuses) then return "make" end
    if s.mounted or s.air or s.moving then return "make" end
    if s.needs then return "station" end
    if s.stuck then return "stuck" end
    return "leave"
end

-- What Flow says instead of a click the game would refuse (nil: nothing).
function F.Words(plan, form, button, needs)
    form, button = tostring(form or "your form"), tostring(button or "Make")
    if plan == "station" then return "This needs: " .. tostring(needs) .. "." end
    if plan == "stuck" then return string.format("The game keeps you in %s. Leave it yourself, then press %s.", form, button) end
    if plan == "leave" then return string.format("You can't make this in %s. Press %s again: it takes you out first.", form, button) end
    return nil
end
-- And after a click: how it stands. out: you're out of the form.
function F.After(out, form, button)
    if out then return string.format("You're out of %s. Press %s.", tostring(form), tostring(button)) end
    return string.format("Still in %s. Press %s again.", tostring(form), tostring(button))
end

-- One click for the diagnostics. e: { at, recipe, n, form, way, key, held, gone, sent, usable, made, said, stayed }
function F.Line(e)
    local s = string.format("%s %s in %s: %s", tostring(e.at), tostring(e.recipe) .. (e.n and (" x" .. e.n) or ""), tostring(e.form),
        e.key and "the key left it" or ("left by its " .. (e.way == "spell" and "own spell" or tostring(e.way)) .. " on the press"))
    if e.gone then s = s .. string.format(", the form was off after %d ms", e.gone) end
    if e.stayed then s = s .. ", THE FORM STAYED" end
    if e.held then s = s .. string.format(", button held %d ms", e.held) end
    if not e.key then s = s .. (e.sent and ", craft sent on the release (one click)" or ", craft not sent (one more press)") end
    if e.usable ~= nil then s = s .. "; the game called it usable in the form: " .. tostring(e.usable) end
    if e.made then s = s .. "; it was made" end
    if e.said then s = s .. "; the game said: " .. tostring(e.said) end
    return s
end

-------------------------------------------------------------------------------
-- In the game
-------------------------------------------------------------------------------

-- What a self-test stands in, in place of the game's answer: { form = "Cat Form", mounted, air, moving }. A test starts in no form.
F.stand, F.NOTHING = nil, {}

-- The shapeshift you're in: its spell's name, or nil.
function F.Now()
    if F.stand then return F.stand.form end
    local id = GetShapeshiftFormID and A.Safe(GetShapeshiftFormID()) or nil
    if id == F.GHOST_WOLF then return (A.SpellInfo(F.GHOST_WOLF_SPELL)) end
    local name = A.Form()
    if name and F.IsShape(id, name) then return name end
    return nil
end

local ids = {}   -- [recipe's name] = its number, as the open window lists it
local function recipeID(recipe)
    if ids[recipe] then return ids[recipe] end
    local T = C_TradeSkillUI
    if not (T and T.GetAllRecipeIDs and T.GetRecipeInfo) then return nil end
    for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
        local info = T.GetRecipeInfo(id)
        if info and info.name then ids[info.name] = id end
    end
    return ids[recipe]
end
-- What the recipe asks you to stand at and you don't ("Cooking Fire"), or nil.
function F.Needs(recipe)
    local T = C_TradeSkillUI
    local id = T and T.GetRecipeRequirements and recipeID(recipe)
    if not id then return nil end
    for _, r in ipairs(T.GetRecipeRequirements(id) or {}) do
        if r.met == false and type(r.name) == "string" then return r.name end
    end
    return nil
end
-- Does the game itself call the recipe usable now? Only for the diagnostics: if it says no in a form, that could
-- replace what Flow remembers.
function F.Usable(recipe)
    local id = C_Spell and C_Spell.IsSpellUsable and recipeID(recipe)
    if not id then return nil end
    local ok, v = pcall(C_Spell.IsSpellUsable, id)
    if not ok then return nil end
    return A.Safe(v)
end

local function yes(fn, ...)
    if not fn then return false end
    local ok, v = pcall(fn, ...)
    return ok and A.Safe(v) == true
end
-- How it stands for a recipe now. full: also what it needs you to stand at (asked at a click, not at every look).
function F.State(recipe, prof, full)
    local form = F.Now()
    local store = form and ns.formSpells and ns.formSpells.Store() or nil
    local s = { fight = InCombatLockdown() and true or false, form = form, stuck = F.way > #F.WAYS }
    if not form then return s end
    s.refuses = F.Refuses(form, store and store[recipe], prof)
    if not s.refuses then return s end
    if F.stand then
        s.mounted, s.air, s.moving = F.stand.mounted, F.stand.air, F.stand.moving
    else
        s.mounted, s.air = yes(IsMounted), yes(IsFlying)
        s.moving = ((GetUnitSpeed and A.Safe(GetUnitSpeed("player"))) or 0) > 0
    end
    if full then
        local ok, needs = pcall(F.Needs, recipe)
        s.needs = ok and needs or nil
    end
    return s
end

-- The Make buttons: [button] = what they'd make now, fn() -> { recipe, n, prof } or nil.
local jobs = {}
local overlay      -- the secure button; .link: the Make button it lies over
F.pressed = nil    -- between a press and its release: that click's line for the diagnostics
F.waiting = nil    -- the click whose form hasn't gone yet
F.say = nil        -- { recipe, text, till }: what the box says next
local refresh = {} -- the boxes to draw again

local function redraw() for _, fn in ipairs(refresh) do pcall(fn) end end
local function say(recipe, text)
    F.say = { recipe = recipe, text = text, till = GetTime() + F.SAY }
    redraw()
end
-- What a box says about this recipe now, instead of its usual line (nil: nothing).
function F.Said(recipe)
    local s = F.say
    if s and s.recipe == recipe and GetTime() < s.till then return s.text end
    return nil
end

function F.Disarm()
    if not (overlay and overlay:IsShown()) or InCombatLockdown() then return end
    local link = overlay.link
    overlay.link = nil
    overlay:Hide()
    if link then
        link:UnlockHighlight()
        if link:IsEnabled() then link:SetButtonState("NORMAL") end
    end
end

-- What the press does, set just before the game acts on it. Out of a fight only.
local function point(b, way, form)
    b:SetAttribute("*type1", way)   -- (with Shift, Ctrl or Alt held too)
    b:SetAttribute("spell", way and form or nil)
end

local function note(e)
    F.log[#F.log + 1] = e
    while #F.log > F.KEEP do table.remove(F.log, 1) end
end

-- The press. -> true when it leaves the form.
function F.Press(link)
    local job = jobs[link] and jobs[link]()
    -- (A second press while the first is on its way would cast the form again, and could put you back in it.)
    if F.waiting and GetTime() - F.waiting.t < F.WAIT then point(overlay, nil) return false end
    F.pressed, F.waiting = nil, nil
    if not job then point(overlay, nil) return false end
    local s = F.State(job.recipe, job.prof, true)
    if F.Plan(s) ~= "leave" then point(overlay, nil) return false end
    local way = F.WAYS[F.way]
    F.pressed = { at = date("%H:%M:%S"), t = GetTime(), recipe = job.recipe, n = job.n, form = s.form, way = way, usable = F.Usable(job.recipe) }
    note(F.pressed)
    point(overlay, way, s.form)
    return true
end

-- You let go (over: still on the button). Out of the form: the button does what it always does. Not yet: wait for it.
function F.Release(link, over)
    local e = F.pressed
    F.pressed = nil
    if e then
        e.held = math.floor((GetTime() - e.t) * 1000 + 0.5)
        if F.Now() or not over then
            F.waiting = e
            e.link = link
            if not F.Now() then F.Gone() end
            ns.perf.Later(F.WAIT, function() F.Late(e) end)
            return false
        end
        e.sent = true
        F.say = nil
    end
    if over then
        local click = link:GetScript("OnClick")
        if click then click(link, "LeftButton") end
    end
    return over and true or false
end

-- The form is gone after the release: the next click makes it.
function F.Gone()
    local e = F.waiting
    if not e then return end
    F.waiting = nil
    say(e.recipe, F.After(true, e.form, e.link:GetText()))
end
-- It hasn't gone in time: the other way next, or neither.
function F.Late(e)
    if F.waiting ~= e then return end
    if not F.Now() then F.Gone() return end
    F.waiting = nil
    if F.Now() ~= e.form then return end
    e.stayed = true
    F.way = F.way + 1
    local button = e.link:GetText()
    say(e.recipe, F.way > #F.WAYS and F.Words("stuck", e.form, button) or F.After(false, e.form, button))
    F.Look(e.link)
    ns:Log("craft", F.Line(e))
end

local function build()
    local b = CreateFrame("Button", "FlowCraftFormButton", UIParent, "SecureActionButtonTemplate")
    b:SetFrameStrata("TOOLTIP")
    b:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    b:SetAttribute("useOnKeyDown", true)   -- (the game acts on the press, whatever its own setting; the release is Flow's)
    b:Hide()
    b:SetScript("OnEnter", function(self)
        local link = self.link
        local tip = link and link:GetScript("OnEnter")
        if tip then tip(link) end
        local form = F.Now()
        if form and GameTooltip:IsShown() then
            GameTooltip:AddLine("You're in " .. form .. ": it takes you out first.", 0.6, 0.9, 1, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        if InCombatLockdown() then return end
        if F.pressed and self.link then F.Release(self.link, false) end   -- (let go somewhere else: nothing is made)
        F.Disarm()
    end)
    b:SetScript("PreClick", function(self, _, down)
        if InCombatLockdown() or not down or not self.link then return end
        self.link:SetButtonState("PUSHED")
        F.Press(self.link)
    end)
    b:SetScript("PostClick", function(self, _, down)
        if down or not self.link or InCombatLockdown() then return end
        local link = self.link
        if link:IsEnabled() then link:SetButtonState("NORMAL") end
        F.Release(link, true)
        F.Look(link)
    end)
    return b
end
function F.Overlay() overlay = overlay or build() return overlay end   -- (tests)

-- The mouse is on a Make button, or something changed while it may be: lay the secure button over it, or take it away.
-- over: the mouse is on it (nil: asked).
function F.Look(link, over)
    if InCombatLockdown() or F.pressed then return false end
    if over == nil then over = link:IsVisible() and link:IsMouseOver() end
    local job = over and link:IsEnabled() and jobs[link] and jobs[link]() or nil
    if not job or F.Plan(F.State(job.recipe, job.prof)) ~= "leave" then
        if overlay and overlay.link == link then F.Disarm() end
        return false
    end
    if overlay and overlay.link == link and overlay:IsShown() then return true end
    local x, y, w, h = ns.mapOpen.Rect(link:GetLeft(), link:GetBottom(), link:GetWidth(), link:GetHeight(),
        link:GetEffectiveScale() / UIParent:GetEffectiveScale())
    if not x then return false end
    local b = F.Overlay()
    F.Disarm()
    b:ClearAllPoints()
    b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
    b:SetSize(w, h)
    b.link = link
    point(b, nil)
    b:Show()
    link:LockHighlight()
    return true
end

-- A Make button that should do this. job(): what it would make now, { recipe, n, prof } or nil; draw(): draws its box.
function F.Cover(link, job, draw)
    jobs[link] = job
    refresh[#refresh + 1] = draw
    link:HookScript("OnEnter", function(self) F.Look(self, true) end)
    link:HookScript("OnHide", function(self) if overlay and overlay.link == self then F.pressed = nil F.Disarm() end end)
end

-- For a Make button's own click: true when Flow has said why it isn't sent to the game (which would refuse it).
function F.Stops(link, recipe, prof)
    local s = F.State(recipe, prof, true)
    local words = F.Words(F.Plan(s), s.form, link:GetText(), s.needs)
    if not words then return false end
    say(recipe, words)
    ns:Print(words)
    F.Look(link)
    return true
end

-- The Flow key on a Make button (Actions.lua craft:make): in such a form it leaves the form first, the next press
-- makes it. nil: nothing in the way.
function F.KeyStep(recipe, prof, label)
    if F.way > 1 then return nil end   -- (a key can only cast the spell, and that didn't do it)
    local s = F.State(recipe, prof)
    if F.Plan(s) ~= "leave" then return nil end
    F.keyed = { t = GetTime(), recipe = recipe, form = s.form }
    return { type = "spell", spell = s.form, unit = "player", icon = select(2, A.SpellInfo(s.form)),
             label = string.format("Leave %s to %s", s.form, label) }
end

ns:On("UPDATE_SHAPESHIFT_FORM", function()
    local e = F.pressed or F.waiting
    if not next(jobs) or (InCombatLockdown() and not e) then return end
    local now, t = F.Now(), GetTime()
    if e and not e.gone and now ~= e.form then e.gone = math.floor((t - e.t) * 1000 + 0.5) end
    if F.waiting and not now then F.Gone() end
    local k = F.keyed
    if k and not now and t - k.t < 1 then
        note({ at = date("%H:%M:%S"), t = t, recipe = k.recipe, form = k.form, key = true })
        F.keyed = nil
    end
    if InCombatLockdown() then return end
    for link in pairs(jobs) do F.Look(link) end
end)
-- A fight starts: the secure button goes (it can't be hidden once the fight is on).
ns:On("PLAYER_REGEN_DISABLED", function() F.pressed, F.waiting = nil, nil F.Disarm() end)

-- What came of the last one.
ns:On("UNIT_SPELLCAST_START", function(unit, _, spellID)
    if unit ~= "player" then return end
    local e = F.log[#F.log]
    if not (e or F.say) then return end
    local name = A.SpellInfo(A.Safe(spellID) or 0)
    if F.say and F.say.recipe == name then F.say = nil redraw() end
    if e and not e.made and e.recipe == name and GetTime() - e.t < F.SAY then
        e.made = true
        ns:Log("craft", F.Line(e))
    end
end)
-- The game refused a craft of Flow's in a form after all (it was taken for one that's fine there): remembered.
-- recipe: what was just sent; msg: the game's words; words: its words for "you're in shapeshift form".
function F.Learn(recipe, form, msg, words, store)
    if not (recipe and form and msg and msg == words) then return false end
    return ns.formSpells.NoteNo(store, recipe, form)
end
function F.Sent(recipe) F.sent = { recipe = recipe, t = GetTime() } end
ns:On("UI_ERROR_MESSAGE", function(_, msg)
    local s, now = F.sent, GetTime()
    if not s or now - s.t > 1 then return end
    msg = A.Safe(msg)
    local e = F.log[#F.log]
    if e and e.sent and not e.made and not e.said and e.recipe == s.recipe then e.said = msg end
    if F.Learn(s.recipe, F.Now(), msg, _G.SPELL_FAILED_NOT_SHAPESHIFT, ns.formSpells.Store()) then
        for link in pairs(jobs) do F.Look(link) end
    end
end)

ns:Register("testAside", "craft in a form", {
    of = function() return F end, none = { "pressed", "waiting", "say", "sent", "keyed" }, empty = { "log" }, keep = { "stand", "way" },
    start = function() F.stand, F.way = F.NOTHING, 1 end,
})

-- The diagnostics ("--- craft in a form").
function F.Lines()
    local out = { string.format("shapeshift now: %s; left by: %s; the game's own setting to leave a form when needed (autoUnshift): %s",
        tostring(F.Now() or "none"), F.WAYS[F.way] or "NOTHING WORKED", tostring(GetCVar and A.Safe(GetCVar("autoUnshift")))) }
    for _, e in ipairs(F.log) do out[#out + 1] = "  " .. F.Line(e) end
    if #F.log == 0 then out[2] = "  no Make button pressed in a form that forbids it this session" end
    return out
end
