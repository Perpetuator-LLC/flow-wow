-- Self-tests for the game's help tips (26.53.79, HelpTips.lua) and what Flow leaves in sight for one (Fade.lua). The tips and
-- frames are plain tables made here: the game's own frames are only read, once, to see that its tips are made as Flow thinks.

local _, ns = ...
local HT = ns.helpTips

-- A frame that is a plain table: what Fade.lua and HelpTips.lua ask of one. touched: every write to it.
local function fake(parent, name)
    local f = { alpha = 1, mouse = true, parent = parent, name = name, kids = {}, touched = 0 }
    function f:GetName() return self.name end
    function f:GetParent() return self.parent end
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(a) self.alpha = a; self.touched = self.touched + 1 end
    function f:GetEffectiveAlpha() return self.alpha * ((self.parent and not self.ignore) and self.parent:GetEffectiveAlpha() or 1) end
    function f:IsVisible() return true end
    function f:IsMouseEnabled() return self.mouse end
    function f:EnableMouse(on) self.mouse = on; self.touched = self.touched + 1 end
    function f:IsIgnoringParentAlpha() return self.ignore or false end
    function f:SetIgnoreParentAlpha(on) self.ignore = on; self.touched = self.touched + 1 end
    function f:GetChildren() return unpack(self.kids) end
    if parent then parent.kids[#parent.kids + 1] = f end
    return f
end
-- The game's tips as far as Flow reads them, with none up. show(parent, on) puts one up, hide(tip) takes it away; the frame
-- is used again for the next, as the game does.
local function game()
    local g, spare = { finder = HT.Finder() }, nil
    function g.show(parent, on)
        local tip = spare or fake(nil)
        spare = nil
        tip.parent = parent
        parent.kids[#parent.kids + 1] = tip
        tip.AnchorAndRotate = function() end
        tip.info, tip.relativeRegion = { text = "The Journey has been rebuilt!" }, on or parent
        return tip
    end
    function g.hide(tip)
        for i, kid in ipairs(tip.parent.kids) do if kid == tip then table.remove(tip.parent.kids, i) break end end
        tip.parent, tip.info, tip.relativeRegion, spare = nil, nil, nil, tip
    end
    return g
end
-- A keeper of its own over `frames`, going by that game's tips. -> keeper, world (world.inFight)
local function keeper(frames, g)
    local w = { inFight = false }
    w.get = function(name) return frames[name] end
    w.fight = function() return w.inFight end
    w.held = function(stays, frames, how)
        if how then g.finder.Look(frames, how) end
        return HT.Held(g.finder.Tips(), stays)
    end
    return ns.fade.New(w), w
end
-- As many looks as it takes to come round to looking for new tips.
local function round(K) for _ = 1, ns.fade.DEEP do K.Look() end end
local BUTTON = "LibDBIcon10_Questie"

ns:Register("test", "help tips: a hidden add-on button comes back while a tip hangs from it, and goes again after", function(t)
    local map, g = fake(nil, "Minimap"), game()
    local b, other = fake(map, BUTTON), fake(map, "LibDBIcon10_Other")
    local K = keeper({ [BUTTON] = b, LibDBIcon10_Other = other }, g)
    K.Set("addons", { BUTTON, "LibDBIcon10_Other" }, true)
    t:ok(b.alpha == 0 and not b.mouse, "no tip: hidden")
    local tip = g.show(b, b)   -- (Questie shows its hint as it finishes loading, well after Flow hid the button)
    round(K)
    t:ok(b.alpha == 1 and b.mouse, "a tip on it: in sight and clickable within a few looks")
    t:eq(tip:GetEffectiveAlpha(), 1, "and so is the tip")
    t:eq(other.alpha, 0, "the other add-on's button stays hidden")
    t:eq(table.concat(K.Spared(), ","), BUTTON, "the diagnostics can name it")
    t:ok(K.Say(BUTTON):find("a help tip hangs from it", 1, true) ~= nil, "and say why: " .. K.Say(BUTTON))
    for _ = 1, 10 do K.Look() end
    t:eq(b.alpha, 1, "for as long as the tip is up")
    g.hide(tip)
    K.Look()
    t:ok(b.alpha == 0 and not b.mouse and #K.Spared() == 0, "Got it: hidden again at the next look")
    g.show(b, b)
    K.Look()
    t:eq(b.alpha, 1, "a tip seen once is known: the next one is seen at once")
    K.Set("addons", {}, false)
    t:ok(b.alpha == 1 and b.mouse, "and back as it was when the choice is turned off")
end)

ns:Register("test", "help tips: one that's up before Flow hides anything keeps its button; nothing is ever done to the tip", function(t)
    local bar, g = fake(nil, "PartyFrame"), game()
    local part = fake(bar, "PartyMember")
    local tip = g.show(part, part)
    local K, w = keeper({ PartyFrame = bar }, g)
    K.Set("unit", { "PartyFrame" }, true, { deep = true })
    t:ok(bar.alpha == 1 and part.mouse, "a tip on a part of it: the whole frame stays")
    for _ = 1, 2 * ns.fade.DEEP do K.Look() end
    tip.info = nil
    K.Apply(true)
    t:eq(bar.alpha, 1, "closing, but still the game's to put away: the frame waits for it")
    g.hide(tip)
    w.inFight = true
    K.Look()
    t:eq(bar.alpha, 1, "the tip goes in a fight: it waits")
    w.inFight = false
    K.Apply(true)
    t:eq(bar.alpha, 0, "the fight over: hidden")
    t:eq(tip.touched, 0, "Flow never changed the tip, its mouse included")
end)

ns:Register("test", "help tips: the game's bag tip points at the bag button; a part that stays needs nothing above it", function(t)
    local ui, g = fake(nil, "UIParent"), game()
    local bag, map = fake(ui, "MainMenuBarBackpackButton"), fake(ui, "Minimap")
    local K = keeper({ MainMenuBarBackpackButton = bag, Minimap = map }, g)
    K.Set("bags", { "MainMenuBarBackpackButton", "Minimap" }, true)
    local tip = g.show(ui, bag)
    round(K)
    t:ok(bag.alpha == 1 and map.alpha == 0, "what it points at comes back though the tip isn't its child; nothing else does")
    g.hide(tip)
    K.Look()
    t:eq(bag.alpha, 0, "and goes again")
    local frame = fake(ui, "PlayerFrame")
    local combo = fake(frame, "ComboFrame")
    local K2 = keeper({ PlayerFrame = frame, ComboFrame = combo }, g)
    g.show(combo, combo)
    K2.Set("unit", { "PlayerFrame" }, true, { keep = { "ComboFrame" } })
    t:ok(frame.alpha == 0 and combo:GetEffectiveAlpha() == 1, "a tip on a part Flow keeps in sight is seen as it is")
end)

ns:Register("test", "help tips: found by looking through the frames asked for and beside what they're in; one off limits is left alone", function(t)
    local g = game()
    local ui = fake(nil, "UIParent")
    local bar, far = fake(ui, "PartyFrame"), fake(fake(ui, "Elsewhere"), "Part")
    local deep = fake(fake(fake(bar), nil), "Buff")
    local F = g.finder
    t:eq(#F.Tips(), 0, "none found yet")
    local tip = g.show(deep, deep)
    F.Look({ bar }, "inside")
    t:ok(#F.Tips() == 1 and F.Tips()[1].on == deep and F.Tips()[1].parent == deep, "one on a part of a part")
    t:eq(F.last, "Buff", "and where it was, for the diagnostics")
    g.hide(tip)
    t:eq(#F.Tips(), 0, "put away: gone without another look")
    F = HT.Finder(function() return false, "Questie" end)
    tip = g.show(ui, bar)
    F.Look({ bar }, "inside")
    t:eq(#F.Tips(), 0, "only its parts asked for: one beside it isn't found")
    F.Look({ bar })
    t:ok(#F.Tips() == 1 and F.Tips()[1].on == bar and F.Tips()[1].who == "Questie", "one beside it that points at it; whose it is")
    g.hide(tip)
    g.show(far, far)
    F = HT.Finder()
    F.Look({ bar })
    t:eq(#F.Tips(), 0, "one inside a frame that has nothing to do with it isn't looked for")
    local no = fake(bar, "Shut")
    no.IsForbidden = function() return true end
    no.GetChildren = function() error("asked a frame that's off limits") end
    no.AnchorAndRotate, no.relativeRegion = function() end, bar
    t:runs("no error", F.Look, { bar, no })
    t:eq(#F.Tips(), 0, "and it doesn't count")
    t:ok(next(HT.Held(nil)) == nil, "can't be told: nothing is held")
end)

ns:Register("test", "help tips: a client whose tips are another kind: it can't be told, and the diagnostics say what it has", function(t)
    local mixin = { AnchorAndRotate = function() end }
    t:ok(HT.Known({}, mixin), "as Flow knows them")
    t:ok(not HT.Known(nil, mixin) and not HT.Known({}, nil) and not HT.Known({}, {}), "another kind")
    t:eq(HT.Shape("HelpTip", { Show = function() end, framePool = {}, width = 3 }), "HelpTip: Show function, framePool table, width number", "names and types only")
    t:ok(HT.Shape("HelpTip", nil) == "HelpTip: nil" and HT.Shape("HelpTip", {}) == "HelpTip: empty", "nothing there")
end)

ns:Register("test", "taint: Flow looks for the game's help tips and leaves no mark on them", function(t)
    if type(_G.HelpTip) ~= "table" or not issecurevariable then return end
    t:ok(type(HT.Now()) == "table", "this client's tips are made as Flow thinks: " .. HT.Shape("HelpTipTemplateMixin", _G.HelpTipTemplateMixin))
    local F = HT.Finder(issecurevariable)   -- (one of its own: what the diagnostics say of the real one stays yours)
    F.Look({ _G.MinimapCluster or Minimap })
    t:ok(F.looked > 0, "it went through the minimap's parts and what stands beside it: " .. F.looked)
    pcall(HT.Lines)
    local function clean(tbl, field, what)
        if type(tbl) ~= "table" then return end
        local _, who = issecurevariable(tbl, field)
        t:ok(who ~= "Flow", what .. " isn't marked by Flow")
    end
    clean(_G, "HelpTip", "HelpTip")
    clean(_G, "HelpTipTemplateMixin", "their mixin")
    clean(_G.HelpTip, "framePool", "the list")
    clean(_G.HelpTipTemplateMixin, "AnchorAndRotate", "a function of theirs")
    for _, e in ipairs(F.Tips()) do clean(e.tip, "info", "a tip that's up"); clean(e.tip, "relativeRegion", "what it points at") end
end)

-- A watch with everything passed in. -> watch, its world
local function watch(o)
    local w = { said = {}, save = {}, inFight = true, seen = false, tips = { { who = "Questie" } } }
    for k, v in pairs(o or {}) do w[k] = v end
    return HT.New({
        tips = function() return w.tips end, hint = function() return w.seen end, fight = function() return w.inFight end,
        saved = function() return w.save end, say = function(m) w.said[#w.said + 1] = m end, now = function() return 5 end,
    }), w
end

ns:Register("test", "help tips: bars blocked by Questie's hint: said once a character, after the fight", function(t)
    local W, w = watch()
    W.Tell()
    t:eq(#w.said, 0, "nothing blocked: nothing said")
    for i = 1, 20 do W.Blocked("Questie", "StanceButton" .. i .. ":SetShown()") end
    W.Tell()
    t:eq(#w.said, 0, "not in the fight")
    w.inFight = false
    W.Tell()
    t:eq(#w.said, 1, "said after it")
    t:ok(w.said[1]:find("/questie journey", 1, true) and w.said[1]:find("/reload", 1, true), "with what to do")
    W.Tell()
    W.Blocked("Questie", "StanceButton1:SetShown()")
    local W2, w2 = watch({ save = w.save, inFight = false })
    W2.Blocked("Questie", "ActionButton1:SetAttribute()")
    t:ok(#w.said == 1 and #w2.said == 0, "once, the next session too")
end)

ns:Register("test", "help tips: nothing is said when it wasn't Questie's hint, or it can't be known", function(t)
    local function quiet(o, addon, func, why)
        o.inFight = false
        local W, w = watch(o)
        W.Blocked(addon or "Questie", func or "MultiBarRightButton8:SetAttribute()")
        W.Tell()
        t:eq(#w.said, 0, why)
    end
    quiet({}, "Flow", nil, "another add-on blamed")
    quiet({}, nil, "PartyFrame:Show()", "not a bar")
    quiet({ seen = true }, nil, nil, "the hint was put away")
    quiet({ hint = 1, tips = {} }, nil, nil, "no tip of Questie's was up")
    local W, w = watch({ inFight = false })
    w.seen = nil
    W.Blocked("Questie", "ActionButton1:SetAttribute()")
    t:eq(#w.said, 0, "a Questie without such hints")
    W, w = watch({ inFight = true })
    W.Look()
    w.tips = {}   -- (it was on the world map, which has been closed since)
    W.Blocked("Questie", "StanceBar:SetShownBase()")
    w.inFight = false
    W.Tell()
    t:eq(#w.said, 1, "one that was up earlier this session: said")
end)

ns:Register("test", "help tips: whether Questie's hint was put away is read without making anything in its data", function(t)
    local made = 0
    local db = setmetatable({}, { __index = function() made = made + 1; return {} end })
    t:eq(HT.HintSeen({ db = db }), nil, "its data not set up yet: not known")
    t:eq(made, 0, "and nothing made by asking")
    db.global = {}
    t:eq(HT.HintSeen({ db = db }), nil, "a Questie from before the hints")
    db.global.journeyHintsSeen = {}
    t:eq(HT.HintSeen({ db = db }), false, "never put away")
    db.global.journeyHintsSeen.entry = true
    t:eq(HT.HintSeen({ db = db }), true, "put away")
    t:ok(HT.HintSeen(nil) == nil and HT.HintSeen({}) == nil and HT.HintSeen({ db = 3 }) == nil, "no Questie, or another shape: not known")
    for _, f in ipairs({ "StanceBarButtonContainer1:SetShown()", "MainActionBar:SetAttribute()", "GamepadMainActionBarFramePageUnitTopCenteredAnchorStanceBar:Hide()" }) do
        t:ok(HT.IsBar(f), f .. " is one of the bars")
    end
end)

ns:Register("test", "help tips: the diagnostics say what's up, on what, whether it's seen, and Questie's hint", function(t)
    local g = game()
    local b = fake(fake(nil, "Minimap"), BUTTON)
    local tip = g.show(b, b)
    b.alpha = 0
    local F = HT.Finder(function() return false, "Questie" end)
    F.Look({ b })
    local l = table.concat(HT.LinesOf(F.Tips(), false, {}, nil, F), "\n")
    t:ok(l:find("on LibDBIcon10_Questie, a child of LibDBIcon10_Questie, put up by Questie, drawn at 0.00: NOBODY CAN SEE IT", 1, true) ~= nil, l)
    t:ok(l:find("never put away", 1, true) ~= nil, "the hint")
    b.alpha = 1
    t:eq(HT.Drawn(tip), "drawn at 1.00", "seen")
    t:eq(HT.NameOf(tip), "a part of LibDBIcon10_Questie", "one without a name goes by what it's in")
    l = table.concat(HT.LinesOf({}, true, { BUTTON }, 0, F), "\n")
    t:ok(l:find("none up; 1 found so far, the last on " .. BUTTON, 1, true) ~= nil and l:find("put away; left in sight for a tip: " .. BUTTON, 1, true) ~= nil, l)
    t:ok(HT.LinesOf(nil, nil, {}, nil)[1]:find("can't tell", 1, true) ~= nil, "a client that keeps them otherwise")
    local all = table.concat(ns.problems.Lines(), "\n")
    t:ok(all:find("Questie's hint about its Journey", 1, true) ~= nil, "they stand under the problems")
end)
