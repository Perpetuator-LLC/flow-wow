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
    if not cast or press.empty then return "nothing" end   -- (26.52.25: an empty press sends nothing: the cast is another key's)
    if press.icon == nil or cast == press.icon then return "ok" end
    if cast == press.set then return "key" end
    if useOf then
        local u = (press.icon and useOf(press.icon)) or (press.set and useOf(press.set))
        if u and u == cast then return "ok" end
    end
    if press.refused then return "nothing" end
    -- (26.52.6) A press whose icon and secure attribute agreed, on a plain spell or item button (type "spell" or
    -- "item", read from the button at the click): the game can only have sent that spell from it, so any other
    -- cast came from somewhere else: a key on your action bars, a click binding, or a press of yours the game
    -- had queued before this one. "button 2 (key): icon Ferocious Bite, key set to Ferocious Bite on target,
    -- cast Claw / Rake / Rejuvenation / Mark of the Wild" and "icon Starfire ... cast Wrath", x27 on 26.51.47
    -- after 26.51.18 had taken Flow's own buttons out: the press is "nothing", not "something else".
    if press.plain and press.icon ~= nil and press.icon == press.set then return "nothing" end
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
    return string.format("%s%s icon %s, key set to %s%s, cast %s; %s%s%s%s", r.at or "?",
        r.b and (" button " .. r.b .. (r.press and (" (" .. Au.PressName(r.press) .. ")") or "") .. ":") or "",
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

-- (26.53.23) A self-test presses buttons that hold nothing, or not what they show: three "icon and key disagreed" lines and a
-- screenshot at each run, kept among yours. While one runs no picture is taken and no problem noted, and the lists and
-- counts it writes to are its own (testAside, below).
local function testing() return ns.tests ~= nil and ns.tests.running == true end
local function shoot()
    if testing() then return false end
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

-- (0.35.914) Which press of a button a click was. (26.53.23) A key's click has a name for its combination ("careshift",
-- "flowkey": EmptyPress.lua), and what's held as it runs says nothing: let go early, the key coming up was kept as another
-- press. For the mouse and your own bindings the modifier held picks the press. Pure:
-- button: the click's name; mod: the modifier held (HeldRing.Mod: "shift", "ctrl", "alt", "more" or nil).
local function hasName(button) return button == ns.emptyPress.KEY or ns.emptyPress.SlotOf(button) ~= nil end
function Au.PressId(button, mod)
    if hasName(button) then return button end
    return tostring(button or "LeftButton") .. (mod and ("+" .. mod) or "")
end
-- Pure: a press's words in a kept line ("LeftButton+alt", "carealt" -> "Alt").
local MODWORD = { shift = "Shift", ctrl = "Ctrl", alt = "Alt", more = "Ctrl + Shift" }
function Au.PressName(id)
    local icon = tostring(id):match("^icon:(.+)$")
    if icon then return "small icon " .. (MODWORD[icon] or icon) end
    local button, mod = tostring(id):match("^([^+]*)%+?(.*)$")
    if button == ns.emptyPress.KEY then return "key" end
    local slot = ns.emptyPress.SlotOf(button)
    if slot then return MODWORD[slot] end
    if mod ~= "" then return MODWORD[mod] or mod end
    if button == "LeftButton" or button == "" then return "key" end
    return button
end
-- Pure: a second click this soon is the same press (key down, key up) only when it's the same press of
-- the same button. Another press of it is a press of its own: before 0.35.914 a quick Alt (Thorns) after
-- the key (Remove Curse, which the game refused) was taken as the key's cast: "icon Remove Curse, key set
-- to Remove Curse on player, cast Thorns", button 4, x6 on 0.35.899.
function Au.SamePress(prev, b, id, now)
    return prev ~= nil and prev.b == b and prev.press == id and now - (prev.t or -math.huge) < Au.REPEAT
end

-------------------------------------------------------------------------------
-- (26.52.25) Every press of buttons 2 to 4, the last Au.PRESS_KEEP of this session
-------------------------------------------------------------------------------
-- "I pressed Alt + F and it ate my fish": four fish were gone and nothing Flow had kept could say which press ate
-- each. Now each press is written down whole: what was held, what that press's icon showed, what the game had it set
-- to and on whom, whether you were moving, your form, and what was sent. In the diagnostics, "presses of buttons 2 to 4".
Au.PRESS_KEEP = 40
Au.presses = {}
-- Does an item need you standing still? (Food and drink, a bandage: the item's own class in the game.)
function Au.StillItem(item)
    local id = type(item) == "string" and tonumber(item:match("(%d+)")) or nil
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not (id and f) then return false end
    local ok, _, _, _, _, _, class, sub = pcall(f, id)
    return ok and class == 0 and (sub == 5 or sub == 7) or false
end
-- Pure: what's wrong with a press, in words for Flow's problems list ({}: nothing). r: the press (Au.PressLine's
-- fields, and mod: a modifier picked it; keyItem: the item on the button's key; still: its item needs you still);
-- kind: what came of it (Au.Judge), nil: only just pressed.
function Au.PressFaults(r, kind)
    local out = {}
    if kind == nil and r.mod and r.type == "item" and r.set and r.set == r.keyItem and r.icon ~= r.set then
        out[#out + 1] = "a press with a modifier used the key's own item"
    end
    if (kind == "ok" or kind == "key") and r.still and (tonumber(r.speed) or 0) > 0 then
        out[#out + 1] = "food, a drink or a bandage was used while you were moving"
    end
    return out
end
local function named(v)
    local id = type(v) == "string" and tonumber(v:match("^item:(%d+)")) or nil
    local f = id and C_Item and C_Item.GetItemNameByID
    local ok, name = pcall(f or tostring, id)
    name = f and ok and A.Safe(name) or nil
    return name and (v .. " (" .. tostring(name) .. ")") or tostring(v)
end
-- Pure (but for an item's name): one press, in a line.
function Au.PressLine(r)
    local set = (r.set and (r.type or "?") .. " " .. named(r.set) .. (r.unit and (" on " .. tostring(r.unit)) or ""))
        or (ns.emptyPress.Empty(r.type) and "nothing") or tostring(r.type)
    if r.slot then set = set .. " on your equipment slot " .. tostring(r.slot) end
    return string.format("%s button %s %s%s: icon %s; set to %s; %s; %s%s; sent %s%s%s", tostring(r.at), tostring(r.b), Au.PressName(r.press),
        r.down == false and " (the key coming up)" or "",
        r.icon and named(r.icon) or r.words or "empty", set,
        r.speed == nil and "moving: the game doesn't say" or (r.speed > 0 and string.format("moving (%.1f yd/s)", r.speed) or "standing still"),
        r.form or "no form", r.combat and ", in a fight" or "", tostring(r.sent or "nothing"),
        r.refused and (" (refused: " .. tostring(r.refused) .. ")") or "", (r.held and ("; keys held: " .. r.held) or "") .. (r.after and ("; then: " .. r.after) or ""))
end
-- (26.52.115) Which modifier keys the game says are down, each by itself: "I was only holding Control and Shift", and
-- the game had read Alt, then none. HR.Mod answers with one of Flow's four presses or nothing, so Ctrl + Alt, or all
-- three, read as no modifier at all, and the kept line couldn't tell which it was. Left and right apart.
-- Pure: down: { lctrl, rctrl, lshift, rshift, lalt, ralt } (true / false). -> "left Ctrl + left Shift", or "none"
Au.MODKEYS = { { "lctrl", "left Ctrl" }, { "rctrl", "right Ctrl" }, { "lshift", "left Shift" }, { "rshift", "right Shift" }, { "lalt", "left Alt" }, { "ralt", "right Alt" } }
function Au.HeldWords(down)
    local out = {}
    for _, k in ipairs(Au.MODKEYS) do if down[k[1]] then out[#out + 1] = k[2] end end
    return #out > 0 and table.concat(out, " + ") or "none"
end
function Au.HeldNow()
    local function on(f) return f ~= nil and f() and true or false end
    return Au.HeldWords({ lctrl = on(IsLeftControlKeyDown), rctrl = on(IsRightControlKeyDown), lshift = on(IsLeftShiftKeyDown),
        rshift = on(IsRightShiftKeyDown), lalt = on(IsLeftAltKeyDown), ralt = on(IsRightAltKeyDown) })
end
-- Every combination the game has reported this session, and how often: whether Ctrl + Shift ever reached it.
Au.combos = {}
function Au.NoteCombo(words, into)
    into = into or Au.combos
    if words ~= "none" then into[words] = (into[words] or 0) + 1 end
end
function Au.ComboLine(from)
    local list = {}
    for words, n in pairs(from or Au.combos) do list[#list + 1] = { words, n } end
    table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    for i, e in ipairs(list) do list[i] = e[1] .. " x" .. e[2] end
    return "  modifier keys the game has reported held this session: " .. (#list > 0 and table.concat(list, ", ") or "none yet")
end
ns:On("MODIFIER_STATE_CHANGED", function() Au.NoteCombo(Au.HeldNow()) end)
-- (26.52.54) What came of an item, half a second after the press. "Sent nothing" is all an item says that you equip or
-- put on another item: seven presses with a lure on them (24 Dec 12:12) said no more, so the kept line couldn't tell a
-- lure the game refused from one it was still waiting to be shown a pole for. Pure: waits: the game waits for you to
-- click a target (nil: it won't say); worn: the item is on you; enchant: your weapon has a temporary enchant (nil: not asked).
Au.AFTER = 0.5
function Au.AfterWords(waits, worn, enchant)
    local out = {}
    if waits then out[#out + 1] = "the game waits for you to click what it goes on" end
    if worn then out[#out + 1] = "it's equipped" end
    if enchant ~= nil then out[#out + 1] = enchant and "your weapon has a temporary enchant" or "nothing on your weapon" end
    return #out > 0 and table.concat(out, ", ") or nil
end
local function after(rec)
    if rec.type ~= "item" or not (C_Timer and C_Timer.After) then return end
    C_Timer.After(Au.AFTER, function()
        local function ask(f, ...)
            if type(f) ~= "function" then return nil end
            local ok, v = pcall(f, ...)
            if ok then return ns.rotation.Yes(v, nil) end
        end
        local enchant
        if rec.slot then enchant = ask(GetWeaponEnchantInfo) or false end
        rec.after = Au.AfterWords(ask(SpellIsTargeting), ask((C_Item and C_Item.IsEquippedItem) or IsEquippedItem, rec.set), enchant)
        if other and other.rec == rec and other.refused then rec.refused = other.refused end
    end)
end
function Au.PressLines()
    local out = { string.format("the last %d presses of buttons 2 to 4 this session, newest last (%d kept):", Au.PRESS_KEEP, #Au.presses), ns.emptyPress.Line() }
    out[#out + 1] = Au.ComboLine()
    if #Au.presses == 0 then out[#out + 1] = "  none yet" end
    for _, r in ipairs(Au.presses) do out[#out + 1] = "  " .. Au.PressLine(r) end
    for _, l in ipairs(ns.keyTrail.Lines()) do out[#out + 1] = l end   -- (26.52.116)
    return out
end
local function noteFaults(r, kind)
    for _, text in ipairs(Au.PressFaults(r, kind)) do
        if ns.problems and ns.problems.Note then
            pcall(ns.problems.Note, "press", "button " .. tostring(r.b), text .. " (see \"presses of buttons 2 to 4\")")
        end
    end
end
-- Keeps a press. list: Au.presses (the tests give their own).
function Au.KeepPress(r, list)
    local own = list ~= nil
    list = list or Au.presses
    list[#list + 1] = r
    while #list > Au.PRESS_KEEP do table.remove(list, 1) end
    if own or not testing() then noteFaults(r, nil) end
    return r
end

local function settleOther(cast)
    if not other then return end
    local d = db()
    d.others = d.others or {}
    local kind = Au.Judge(other, cast, Au.ItemUse)
    if other.rec then
        other.rec.sent = kind ~= "nothing" and cast or nil
        other.rec.refused = other.refused
        if not testing() then noteFaults(other.rec, kind) end
    end
    d.others[kind] = (d.others[kind] or 0) + 1
    if other.kept then other.kept.cast = cast end
    if kind == "other" or (kind == "key" and other.icon ~= nil) then
        local r = other.kept or { at = date("%H:%M:%S"), icon = other.icon, set = other.set, b = other.b, press = other.press,
            unit = other.unit, combat = other.combat }
        r.cast = cast
        if not other.kept then r.shot = shoot() or nil; keep(r) end
        ns:Log("press", "button " .. other.b .. ": " .. Au.Line(r))
        if ns.problems and ns.problems.Note and not testing() then
            pcall(ns.problems.Note, "press", "button " .. other.b, "it showed one thing and cast another (see the press audit)")
        end
    end
    other = nil
end

-- (26.52.25) The small icons are clicked too: [frame] = { b, slot } (hookAll).
local iconOf = {}
-- Pure: the step a press of button b shows. mod: the modifier held; steps: the button's, by X.HeldIndex; key: the
-- key's step. (26.53.23) A key's click says which press it is by its name; for the mouse it's the modifier held. A
-- modifier with nothing on it is an empty press, not the key.
function Au.StepFor(button, mod, steps, key)
    mod = ns.emptyPress.SlotOf(button) or mod
    if button == ns.emptyPress.KEY or not mod then return key end
    local i = ns.extraButtons.HeldIndex(mod)
    return i and steps and steps[i] or nil
end
-- What a press of one of these buttons showed and was set to. btn: the button (or a small icon of it); button: the
-- click's name; mod: the modifier held.
local function pressOf(btn, b, button, mod)
    local get = SecureButton_GetModifiedAttribute
    local function attr(name) if get then return get(btn, name, button) end return btn:GetAttribute(name) end
    -- (26.52.25: by the press's own type. Its spell or else its item named the key's for a press that holds the other.)
    local ty = attr("type")
    local set, unit = nil, attr("unit")
    if ty == "spell" or ty == "item" then set = attr(ty) end
    local icon, s = iconOf[btn], nil
    if icon then
        s = btn.step
        if b ~= 2 then
            local X, main = ns.extraButtons, _G["FlowButton" .. b]
            local i = X.HeldIndex(icon.slot)
            s = main and main.flowSteps and main.flowSteps[i] or nil
        end
    elseif b == 2 then
        local K, BB = ns.careKeys, ns.buffButton
        local slot = K and Au.CareSlot(button, K.BUTTON)
        if slot and K.HeldStep then s = K.HeldStep(slot)
        elseif BB and BB.Current and (button == ns.emptyPress.KEY or not mod) then s = BB.Current() end
    else
        -- (0.35.864: the press held, ringed on its small icon whether or not the big icon shows it)
        s = Au.StepFor(button, mod, btn.flowSteps, btn.flowStep)
    end
    -- (26.52.6) plain: a spell or item button, which can send only what it is set to (Au.Judge).
    -- (A step that's no spell and no item: its words, "Clear your target", for the kept line.)
    local empty = ns.emptyPress.Empty(ty)
    return { icon = s and (s.spell or s.item) or nil, set = set, unit = unit or (not empty and s and s.unit) or nil, type = ty, empty = empty or nil,
        slot = ty == "item" and attr("target-slot") or nil, words = s and not (s.spell or s.item) and (s.label or s.type) or nil,
        plain = (ty == "spell" or ty == "item") or nil, still = ty == "item" and ((s and s.still) or Au.StillItem(set)) or nil }
end
-- Which button and press a click was. -> b, id, mod (nil: not one of these buttons')
local function which(btn, button)
    local okM, mod = pcall(function() return ns.heldRing and ns.heldRing.Mod() or nil end)
    mod = okM and mod or nil
    local icon = iconOf[btn]
    if icon then return icon.b, "icon:" .. tostring(icon.slot), mod end
    return Au.OTHERS[btn:GetName() or ""], Au.PressId(button, mod), mod
end

local function onClick(btn, button, down)
    local b, id, mod = which(btn, button)
    if not b or button == "RightButton" then return end
    local now = GetTime()
    ns.keyTrail.Click(b, iconOf[btn] and id or button, down)
    if Au.SamePress(other, b, id, now) then return end
    if other then settleOther(nil) end
    local okP, p = pcall(pressOf, btn, b, button, mod)
    if not okP then return end
    other = { t = now, b = b, press = id, icon = p.icon, set = p.set, unit = p.unit, plain = p.plain, empty = p.empty, combat = InCombatLockdown() and true or false }
    local okF, form = pcall(A.Form)
    local main = _G[b == 2 and "FlowBuffButton" or ("FlowButton" .. b)]
    other.rec = Au.KeepPress({ at = date("%H:%M:%S"), b = b, press = id, icon = p.icon, type = p.type, set = p.set, unit = p.unit, still = p.still,
        slot = p.slot, words = p.words, held = Au.HeldNow(), down = down,
        speed = ns.buffItems and ns.buffItems.Speed() or nil, form = okF and form or nil, combat = other.combat,
        mod = (not iconOf[btn] and button ~= ns.emptyPress.KEY and Au.PressName(id) ~= "key") or nil,
        keyItem = main and main:GetAttribute("type") == "item" and main:GetAttribute("item") or nil })
    after(other.rec)
    if not Au.Agree(p.icon, p.set) then
        local r = { at = date("%H:%M:%S"), icon = p.icon, set = p.set, b = b, press = id, unit = p.unit, combat = other.combat }
        r.shot = shoot() or nil
        keep(r)
        other.kept = r
    end
    -- (The game sends the cast during the click, before PostClick: take it if it just came.)
    if sent and now - sent.t <= Au.REPEAT then settleOther(sent.spell) end
end

-- (26.51.18) The start of a press, before the game sends its cast. "button 2 (key): icon Ferocious Bite, key set
-- to Ferocious Bite on target, cast Claw / Rake / Rejuvenation; in a fight", x22 on 26.51.14: Ferocious Bite was
-- refused (no combo points: no cast at all), then a press of button 1 or 3 sent Claw or Rejuvenation, and as a
-- button's cast comes before its own PostClick, the press of button 2 still waiting took it. Now a press of any
-- of Flow's four buttons settles the one waiting (with no cast) before its own cast is sent, and tells the spell
-- rank check (Ranks.lua) which Flow press this was, so a lower rank from it isn't put down to a click binding.
Au.PRESSES = { FlowCastButton = 1, FlowBuffButton = 2, FlowButton3 = 3, FlowButton4 = 4 }
-- Button 1's presses are clicks of their own names (Cast.lua: "heal" is Shift + key).
local B1 = { LeftButton = "key", ctrl = "Ctrl", heal = "Shift", emerg = "Alt", more = "Ctrl + Shift" }
-- Pure: a press now (button b, press id, at now) ends the one waiting (prev) when it's another press.
function Au.Ends(prev, b, id, now)
    return prev ~= nil and not Au.SamePress(prev, b, id, now)
end
-- Pure: a press's words for the rank check ("button 4's Alt", "button 1's key").
function Au.PressWords(b, id)
    local name = (b == 1 and B1[id]) or Au.PressName(id)
    return "button " .. tostring(b) .. "'s " .. tostring(name)
end
local function preClick(btn, button)
    local b, id, mod = which(btn, button)
    b = b or Au.PRESSES[btn:GetName() or ""]
    if not b or button == "RightButton" then return end
    -- (26.53.4) A buff on its way, and on whom: the next one stands on the key at once (BuffCycle.lua).
    if ns.buffCycle and not InCombatLockdown() then
        if b == 1 then
            local s = E.current
            if s then ns.buffCycle.Pressed(1, s.spell, s.unit) end
        else
            local okP, p = pcall(pressOf, btn, b, button, mod)
            if okP and p.type == "spell" then ns.buffCycle.Pressed(b, p.set, p.unit) end
        end
    end
    ns.keyTrail.Pressed()
    if b == 1 then id = tostring(button or "LeftButton") end
    ns.useCount.Pressed(b, id)   -- (26.53.315)
    if Au.Ends(other, b, id, GetTime()) then settleOther(nil) end
    -- (A cast sent before a new press began was an earlier press's: its PostClick mustn't take it. The key's
    -- second click, key up, is the same press: what its key down sent stays.)
    if not other then sent = nil end
    if ns.ranks and ns.ranks.Clicked then
        local get = SecureButton_GetModifiedAttribute
        -- (26.53.67: a press that runs a macro is set to the macro's words, not to a spell left on the button.)
        local okS, set = pcall(function()
            if get and get(btn, "type", button) == "macro" then return get(btn, "macrotext", button) end
            return get and get(btn, "spell", button) or btn:GetAttribute("spell")
        end)
        ns.ranks.Clicked(Au.PressWords(b, id), okS and set or nil)
    end
end

local hooked, preHooked = {}, {}
local function hookAll()
    for name in pairs(Au.OTHERS) do
        local btn = _G[name]
        if btn and not hooked[name] and btn.HookScript then
            hooked[name] = true
            btn:HookScript("PostClick", onClick)
        end
    end
    for name in pairs(Au.PRESSES) do
        local btn = _G[name]
        if btn and not preHooked[name] and btn.HookScript then
            preHooked[name] = true
            btn:HookScript("PreClick", function(self, button) pcall(preClick, self, button) end)
        end
    end
    -- (26.52.25) And their small icons, clicked with the mouse.
    for _, deck in ns:Each("pressDeck") do
        local okD, list = pcall(deck)
        for _, e in ipairs(okD and type(list) == "table" and list or {}) do
            local f = e.frame
            if (tonumber(e.b) or 0) >= 2 and f and not iconOf[f] and f.HookScript and f.IsObjectType and f:IsObjectType("Button") then
                iconOf[f] = { b = e.b, slot = e.slot }
                f:HookScript("PreClick", function(self, button) pcall(preClick, self, button) end)
                f:HookScript("PostClick", onClick)
            end
        end
    end
end
Au._HookAll, Au._PressOf, Au._OnClick = hookAll, pressOf, onClick   -- (tests)
function Au._Other() return other end
function Au._ForgetOther() other = nil end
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
ns:Register("testAside", "press audit saved", { of = function() return ns.db and ns.db.audit end, none = { "disagreed" }, empty = { "list", "counts", "others" } })
ns:Register("testAside", "press audit", { of = function() return Au end, empty = { "presses" } })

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

-- (0.35.914) Pure: a failed cast of the spell a press was set to is that press refused, though the game
-- showed no error words for it (a cure with nothing to cure). p: the press; spell: the spell that failed.
function Au.FailedFor(p, spell, now)
    return p ~= nil and spell ~= nil and not p.refused and now - (p.t or 0) <= Au.REFUSE_SECS
        and (p.set == spell or p.icon == spell)
end
for _, event in ipairs({ "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_FAILED_QUIET" }) do
    ns:On(event, function(unit, _, spellID)
        if unit ~= "player" then return end
        local spell = (A.SpellInfo(A.Safe(spellID) or 0))
        local now = GetTime()
        for _, p in ipairs({ last, other }) do
            if Au.FailedFor(p, spell, now) then p.refused = "failed" end
        end
    end)
end
