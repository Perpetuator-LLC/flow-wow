-------------------------------------------------------------------------------
-- Flow - Frames/Auras.lua
-- (Flow Unit Frames, stage a) One area of buffs or debuffs on a unit frame: "Maybe they want the buffs and the debuffs in two
-- areas. I like to have my debuffs huge and above my unit frame". Each frame has two, each where, how big, how many and which.
--
-- WHO FILLS IT. In a fight the game doesn't let an add-on read somebody's auras, but it has a container for add-ons
-- ("CustomAuraContainerTemplate"): Flow says which ones, how many and how one looks, out of a fight, and the game fills it, in a
-- fight too, and never says with what. So nothing here reads an aura, and there's nothing for Flow to do when one comes or goes.
-- On a client without it Flow draws the ones it can read by itself (AR.Draw), as the samples are drawn.
--
-- An icon's size can't be changed once it's made (the game has locked it by then), so all are AR.BASE high and the container is scaled.
-- Nothing may be hung on a container: its size is the game's secret.
--
--   AR.New(f, harm) -> an area of frame f (f.unit: whose)
--   AR.Dress(a, spec, w, h, over, under, after, where, lift, free)   (free: the room round the frame, AR.Free; nil: no end to it. lift: the cast bar inside, which those on the frame keep off) out of a fight: as chosen now. w, h: the frame's; over, under: what hangs over and
--                                                    under it (a cast bar); after: an area at the same side that comes first; where: not at
--                                                    the side you chose but there (no room on the screen)
--   AR.Sides(areas) -> left, right                   how wide what you chose for each side of the frame is
--   AR.Again(a)                                      somebody else is that unit now
--   AR.Whose(a)                                      the frame has another unit (a raid's), in a fight too
--   AR.Sample(a, n, looks, unit)                     n made-up ones, never more than there may be; unit: after that one's own;
--                                                    looks: for the buffs you give (Frames/Signs.lua). On a real frame until the next AR.Dress
-------------------------------------------------------------------------------

local _, ns = ...
local AR = {}
ns.auraArea = AR

AR.BASE = 24             -- an icon, in the container's units
AR.GAP = 2               -- between two, and from the frame
AR.BESIDE = 4            -- from the frame's side
AR.ON = 2                -- and from its edge, for one that stands on it
AR.LEVEL = 18            -- so far over the frame: clear of its bars and words
AR.KINDS = { Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Poison = { 0, 0.6, 0 } }
AR.OTHER = { 0.8, 0.1, 0.1 }
AR.QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
AR.SAMPLES = { "Interface\\Icons\\Spell_Shadow_CurseOfSargeras", "Interface\\Icons\\Spell_Nature_CorrosiveBreath", "Interface\\Icons\\Spell_Frost_FrostNova",
    "Interface\\Icons\\Ability_Gouge" }
AR.GOOD = { "Interface\\Icons\\Spell_Nature_Regeneration", "Interface\\Icons\\Spell_Holy_WordFortitude", "Interface\\Icons\\Spell_Nature_Thorns", "Interface\\Icons\\Spell_Holy_MagicalSentry" }

AR.LEFT = { 175, 46, 2340, 540, 12, 5400 }       -- (the samples': seconds left)

local function finite(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function safe(v) return ns.api.Safe(v) end

-------------------------------------------------------------------------------
-- The rules (pure)
-------------------------------------------------------------------------------
function AR.Color(kind)
    local c = AR.KINDS[kind] or AR.OTHER
    return c[1], c[2], c[3]
end
-- What the game is asked for. which: "all", "mine", "remove". removes: { Curse = true, ... }, what you take off; n: how many kinds.
-- -> its filter and what else one must be (nil: nothing), or nil: none of them
function AR.Ask(harm, which, removes, n)
    local filter = harm and "HARMFUL" or "HELPFUL"
    if which == "mine" then return filter .. "|PLAYER" end
    if which == "remove" and harm then
        if (n or 0) == 0 then return nil end
        return filter, { includeDispelTypes = removes }
    end
    return filter
end
-- (26.53.317) `want` of them in a line along a side of the frame `w` long, with so much room past its one end (right, or down) and past its other (nil:
-- no end to it). They run past the first end where there's room, else past the other; where neither has enough, as many as the roomier one takes.
-- -> how many in a line, and whether they run from left to right (or down)
function AR.Along(want, step, w, forth, back)
    forth, back = forth or math.huge, back or math.huge
    local past = want * step - AR.GAP - w
    if past <= 0 or past <= forth then return want, true end
    if past <= back then return want, false end
    return math.max(1, math.floor((w + math.max(0, forth, back) + AR.GAP) / step)), forth >= back
end
-- Pure: how much room there is along one side of a frame, for what stands `from` to `to` out from it. free: { l, r, b, t: the screen's edges, and a list of
-- boxes like that which it must keep off }, all from the frame's lower left corner in its own units (UF.Rows). -> past the one end, past the other
function AR.Free(free, where, from, to, w, h)
    if not free then return nil, nil end
    local T = ns.guides.TOUCH
    if where == "top" or where == "bottom" then
        local low, high = where == "top" and h + from or -to, where == "top" and h + to or -from
        local right, left = free.r - w, -free.l
        for _, n in ipairs(free) do
            if n.b < high and n.t > low then
                if n.l >= w - 1 then right = math.min(right, n.l - w - T) elseif n.r <= 1 then left = math.min(left, -n.r - T) end
            end
        end
        return right, left
    end
    local low, high = where == "right" and w + from or -to, where == "right" and w + to or -from
    local down, up = -free.b, free.t - h
    for _, n in ipairs(free) do
        if n.l < high and n.r > low then
            if n.t <= 1 then down = math.min(down, -n.t - T) elseif n.b >= h - 1 then up = math.min(up, n.b - h - T) end
        end
    end
    return down, up
end
-- The line that's chosen ("all", or a number), by the room there is. Each row more reaches further out, where there may be less room: looked at again.
local function chosen(spec, step, where, from, w, h)
    local want = math.min(spec.row == "all" and spec.count or spec.row, spec.count)
    local long = (where == "top" or where == "bottom") and w or h
    local line, forth, deep = want, true, spec.size
    for _ = 1, 4 do
        line, forth = AR.Along(want, step, long, AR.Free(spec.free, where, from, from + deep, w, h))
        local now = math.ceil(spec.count / line) * step - AR.GAP
        if now <= deep then break end
        deep = now
    end
    return line, forth
end
-- Where an area stands. spec: { where, size, count, row ("fit" or nil, "all", a number: how many in a row, or under each other beside the frame), free }; w, h: the frame's; over, under; after: another area's plan at the same side.
-- -> { point, rel, x, y (from the frame's corner), right, down (the way it grows), line (how many side by side), deep (how far it reaches), long (along the
--      frame), past (how much of that is past its end) }
function AR.Plan(spec, w, h, over, under, after, out)
    out = out or {}
    local step = spec.size + AR.GAP
    local where = spec.where
    local beyond = after and after.where == where and after.deep + AR.GAP or 0
    local own = spec.row ~= nil and spec.row ~= "fit"
    out.where = where
    local flow
    if where == "top" or where == "bottom" then
        local line, right = math.max(1, math.floor((w + AR.GAP) / step)), true
        local from = AR.GAP + (where == "top" and over or where == "bottom" and under or 0) + beyond
        if own then line, right = chosen(spec, step, where, from, w, h) end
        out.line = math.min(line, spec.count)
        out.deep = math.ceil(spec.count / out.line) * step - AR.GAP
        out.long, out.past = out.line * step - AR.GAP, math.max(0, out.line * step - AR.GAP - w)
        out.right, out.down, out.x = right, where == "bottom", 0
        local end_ = right and "LEFT" or "RIGHT"
        if where == "top" then out.point, out.rel, out.y = "BOTTOM" .. end_, "TOP" .. end_, from
        else out.point, out.rel, out.y = "TOP" .. end_, "BOTTOM" .. end_, -from end
    elseif where == "on" then
        -- (On the frame itself: what hurts at its right end, in the middle; what's good at its lower left.)
        out.line, out.deep, out.down, out.long, out.past = spec.count, 0, false, 0, 0
        out.right = not spec.harm
        if spec.harm then out.point, out.rel, out.x, out.y, flow = "RIGHT", "RIGHT", -AR.ON, (spec.lift or 0) / 2, "TOPRIGHT"
        else out.point, out.rel, out.x, out.y = "BOTTOMLEFT", "BOTTOMLEFT", AR.ON, AR.ON + (spec.lift or 0) end
    else
        -- (Beside it: as many lines as the frame is high, one at least.)
        local lines, down = math.max(1, math.floor((h + AR.GAP) / step)), true
        if own then lines, down = chosen(spec, step, where, AR.BESIDE + beyond, w, h) end
        out.line = math.ceil(spec.count / lines)
        out.deep = out.line * step - AR.GAP
        out.long = math.ceil(spec.count / out.line) * step - AR.GAP
        out.past = math.max(0, out.long - h)
        out.right, out.down, out.y = where == "right", down, 0
        if lines == 1 then out.down, out.y = true, (spec.size - h) / 2 end
        local end_ = out.down and "TOP" or "BOTTOM"
        if where == "right" then out.point, out.rel, out.x = end_ .. "LEFT", end_ .. "RIGHT", AR.BESIDE + beyond
        else out.point, out.rel, out.x = end_ .. "RIGHT", end_ .. "LEFT", -(AR.BESIDE + beyond) end
    end
    out.flow = flow or out.point                    -- (the corner it fills from, which is no side's middle)
    return out
end
-- Pure: the box an area takes, from the frame's lower left corner (for the other one to keep off, AR.Free).
function AR.Rect(P, w, h)
    if P.where == "top" or P.where == "bottom" then
        local l = P.right and 0 or w - P.long
        local b = P.where == "top" and h + P.y or P.y - P.deep
        return { l = l, r = l + P.long, b = b, t = b + P.deep }
    elseif P.where == "on" then return nil end
    local l = P.where == "right" and w + P.x or P.x - P.deep
    local b = P.down and h + P.y - P.long or P.y
    return { l = l, r = l + P.deep, b = b, t = b + P.long }
end
-- How much longer than the side it stands at each is: past the frame's left, right, upper and lower edge. (Not in AR.Room: what's locked to the frame
-- stays where it is, and the row keeps off it.)
function AR.Past(areas)
    local l, r, t, b = 0, 0, 0, 0
    for _, a in ipairs(areas) do
        local P = a.on and a.plan
        if P and (P.where == "top" or P.where == "bottom") then if P.right then r = math.max(r, P.past) else l = math.max(l, P.past) end
        elseif P and P.y == 0 then if P.down then b = math.max(b, P.past) else t = math.max(t, P.past) end end
    end
    return l, r, t, b
end
-- How far the areas reach out of the frame: left, right, up, down.
function AR.Room(areas)
    local out = { left = 0, right = 0, top = 0, bottom = 0 }
    for _, a in ipairs(areas) do
        local P = a.on and a.plan
        if P and out[P.where] then out[P.where] = math.max(out[P.where], math.max(math.abs(P.x), math.abs(P.y) * ((P.where == "top" or P.where == "bottom") and 1 or 0)) + P.deep) end
    end
    return out.left, out.right, out.top, out.bottom
end
function AR.Sides(areas)
    local out = { left = 0, right = 0 }
    for _, a in ipairs(areas) do
        local where = a.on and a.spec.chosen
        if out[where] then out[where] = out[where] + AR.BESIDE + a.plan.deep end
    end
    return out.left, out.right
end
-- The ones to draw, at most `max`, yours first, then as the game has them. list: { { icon, mine, kind, ... } }; one with no icon is left out.
-- removes: only these kinds (nil: any).
function AR.Pick(list, max, only, removes)
    local out = {}
    for pass = 1, only == "mine" and 1 or 2 do
        for _, a in ipairs(list or {}) do
            if type(a) == "table" and a.icon and (a.mine and true or false) == (pass == 1) and #out < max
                and (only ~= "remove" or not removes or removes[a.kind or ""]) then out[#out + 1] = a end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- The game's container
-------------------------------------------------------------------------------
AR.stats = { made = 0, refused = 0 }          -- containers made; calls the game refused, and the last one (why)
function AR.NewBox(f) return CreateFrame("AuraContainer", nil, f, "CustomAuraContainerTemplate") end
local function try(what, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        AR.stats.refused = AR.stats.refused + 1
        AR.stats.why = what .. ": " .. tostring(err)
    end
    return ok, err
end
AR.Try = try
-- (Frames/Signs.lua has a container of its own.)
function AR.Do(box, method, ...)
    local fn = box[method]
    if not fn then return try(method, error, "this client hasn't got it") end
    return try(method, fn, box, ...)
end
local function ask(a, method, ...) return AR.Do(a.box, method, ...) end
-- The parts of one icon, as Flow has them. (For the game's own too: it calls this as it makes each, and fills them in.)
local function parts(b)
    b:SetSize(AR.BASE, AR.BASE)
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetAllPoints(b)
    b.edge:SetTexture("Interface\\Buttons\\WHITE8X8")
    b.edge:SetVertexColor(0, 0, 0, 1)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetPoint("TOPLEFT", 1.5, -1.5)
    b.tex:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
    b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
    if ok and cd then
        b.cd = cd
        cd:SetAllPoints(b.tex)
        cd:EnableMouse(false)
        if cd.SetReverse then cd:SetReverse(true) end
        ns.iconTime.Put(cd)
    end
    b.top = CreateFrame("Frame", nil, b)                      -- (over the cooldown's shade)
    b.top:SetAllPoints(b)
    b.count = b.top:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetJustifyH("RIGHT")
    b.count:SetPoint("TOPRIGHT", 0, 0)                        -- (the time is at the lower edge)
end
AR.Parts = parts
-- The times on an area's icons, as chosen now and as large as they are now. (Each is kept by its cooldown: the game's own icons, too.)
local function timed(a, b)
    if not b.cd then return end
    a.times = a.times or {}
    a.times[#a.times + 1] = b.cd
    ns.iconTime.Show(b.cd, a.spec.size or AR.BASE, ns.barParts.PixelsOf(a.f))
end
AR.Timed = timed
function AR.Times(a)
    for _, cd in ipairs(a.times or {}) do ns.iconTime.Show(cd, a.spec.size, ns.barParts.PixelsOf(a.f)) end
end
local function gameIcon(harm, f, a)
    local function make(b)
        parts(b)
        if a then timed(a, b) end
        -- (Clicks go through it to the frame, which one may stand on; its tooltip stays.)
        try("SetMouseClickEnabled", b.SetMouseClickEnabled, b, false)
        try("SetIcon", b.SetIcon, b, b.tex)
        try("SetApplicationCount", b.SetApplicationCount, b, b.count)
        if b.cd then try("SetDurationCooldown", b.SetDurationCooldown, b, b.cd) end
        local styles = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
        if harm and styles then
            try("AddDispelTypeTexture", b.AddDispelTypeTexture, b, b.edge, { style = styles.PreserveAsset, showWhenHarmful = true, showWithoutDispelType = true })
        end
    end
    -- (The game calls this, in a fight too: an error is f's, the frame it stands on.)
    return function(b)
        local ok, err = pcall(make, b)
        if not ok then ns.unitFrames.Slip(f, err) end
    end
end
AR.GameIcon = gameIcon
-- Can the game fill one here? Found out by the first one made.
function AR.Fills() return AR.can ~= false end

-------------------------------------------------------------------------------
-- Flow's own icons: the samples, and a client without the container
-------------------------------------------------------------------------------
-- Every aura of one kind on a unit, as far as the game says (filter "HELPFUL" or "HARMFUL").
function AR.Read(unit, harm)
    local out, filter = {}, harm and "HARMFUL" or "HELPFUL"
    for i = 1, 40 do
        local name, icon, count, kind, duration, expires, caster, inst, spell
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
            if not ok or type(a) ~= "table" then break end
            name, icon, count = safe(a.name), safe(a.icon), safe(a.applications)
            kind, duration, expires, caster = safe(a.dispelName), safe(a.duration), safe(a.expirationTime), safe(a.sourceUnit)
            inst, spell = safe(a.auraInstanceID), safe(a.spellId)
        elseif UnitAura then
            local ok, n, ic, c, k, d, e, src, _, _, id = pcall(UnitAura, unit, i, filter)
            n = ok and safe(n) or nil
            if not n then break end
            name, icon, count, kind, duration, expires, caster = n, safe(ic), safe(c), safe(k), safe(d), safe(e), safe(src)
            spell = safe(id)
        else
            break
        end
        if icon then
            out[#out + 1] = { name = name, icon = icon, count = finite(count) and count or 0, kind = kind,
                duration = finite(duration) and duration or 0, expires = finite(expires) and expires or 0,
                mine = caster == "player" or caster == "pet", inst = inst, spell = spell, harm = harm or nil }
        end
    end
    return out
end
-- What an icon shows, for its tooltip (AuraTip.lua). who: a target can be another one the next moment.
function AR.AuraOf(ic)
    local a = ic.aura
    if not a or a.sample then return nil end
    return { unit = ic.auraUnit, who = UnitGUID and safe(UnitGUID(ic.auraUnit)) or nil, name = a.name, harm = a.harm, inst = a.inst,
        spell = a.spell, at = a.expires > 0 and a.expires or math.huge, view = "Flow Unit Frames (" .. tostring(ic.auraUnit) .. ")" }
end
-- The i-th place of an area, for a region AR.BASE high.
function AR.At(a, region, i)
    local P, k = a.plan, a.spec.size / AR.BASE
    local step = AR.BASE + AR.GAP / k
    local col, row = (i - 1) % P.line, math.floor((i - 1) / P.line)
    region:SetScale(k)
    region:ClearAllPoints()
    region:SetPoint(P.point, a.f, P.rel, P.x / k + (P.right and 1 or -1) * col * step, P.y / k + (P.down and -1 or 1) * row * step)
end
local function ownIcon(a, i)
    local ic = a.icons[i]
    if not ic then
        ic = CreateFrame("Frame", nil, a.f)
        ic:SetFrameLevel(a.f:GetFrameLevel() + AR.LEVEL)
        ic.auraUnit = a.f.unit          -- (not .unit: a frame with that is a unit frame to click-casting and Flow's click card)
        parts(ic)
        timed(a, ic)
        if not a.made then ns.auraTip.Attach(ic, AR.AuraOf) end
        a.icons[i] = ic
    end
    AR.At(a, ic, i)
    return ic
end
function AR.Draw(a, list)
    for i = 1, math.max(#list, #a.icons) do
        local d = list[i]
        local ic = d and ownIcon(a, i) or a.icons[i]
        ic.aura = d
        ic.auraUnit = a.f.unit
        ic:SetShown(d ~= nil)
        if d then
            ic.tex:SetTexture(d.icon)
            ic.count:SetText(d.count > 1 and tostring(d.count) or "")
            if a.harm then ic.edge:SetVertexColor(AR.Color(d.kind)) else ic.edge:SetVertexColor(0, 0, 0, 1) end
            if ic.cd then
                if d.duration > 0 and d.expires > 0 then pcall(ic.cd.SetCooldown, ic.cd, d.expires - d.duration, d.duration)
                else pcall(ic.cd.Clear, ic.cd) end
            end
        end
        if not a.made then ns.auraTip.Changed(ic) end
    end
end
-- As the game says now. (Only where the game can't fill one itself.)
function AR.Update(a, there)
    if a.spots then return ns.groupSigns.Look(a) end
    if a.box or not a.on then return end
    AR.Draw(a, there and AR.Pick(AR.Read(a.f.unit, a.harm), a.spec.count, a.spec.which, a.removes) or {})
end

-------------------------------------------------------------------------------
-- One area
-------------------------------------------------------------------------------
-- made: a sample's (never the game's).
function AR.New(f, harm, made)
    return { f = f, harm = harm and true or false, made = made and true or false, icons = {}, spec = {}, on = false }
end
function AR.Spec(a, from, where)
    local s, d = a.spec, a.harm and "debuff" or "buff"
    s.where, s.size, s.count, s.which = where or from[d .. "s"], from[d .. "Size"], from[d .. "Count"], from[d .. "Which"] or "all"
    s.chosen = from[d .. "s"]
    s.row = from[d .. "Row"] or "fit"
    s.harm = a.harm
    -- (The buffs you give: as many as there are.)
    if s.which == "watch" then s.count = math.max(1, #ns.frameActs.Gives()) end
    return s
end
local function fill(a, filter, others)
    local spec, P, k = a.spec, a.plan, a.spec.size / AR.BASE
    if not a.box then
        local ok, box = pcall(AR.NewBox, a.f)
        if not (ok and type(box) == "table" and box.AddAuraGroup) then
            AR.can, AR.stats.why = false, "no container: " .. tostring(ok and "not one for add-ons" or box)
            return
        end
        a.box = box
        AR.stats.made = AR.stats.made + 1
        local sort = type(AuraContainerSortMethod) == "table" and AuraContainerSortMethod.Default or nil
        ok = ask(a, "AddAuraGroup", "all", filter, { initializeFrame = gameIcon(a.harm, a.f, a), maxFrameCount = spec.count, candidateFilters = others, sortMethod = sort,
            layout = { elementSpacing = AR.GAP / k, lineSpacing = AR.GAP / k, elementWidth = AR.BASE, elementHeight = AR.BASE } })
        if not ok then
            AR.can = false
            box:Hide()
            a.box = nil
            return
        end
        AR.can = true
    else
        ask(a, "SetAuraGroupFilterString", "all", filter)
        ask(a, "SetAuraGroupCandidateFilters", "all", others)
        ask(a, "SetAuraGroupMaxFrameCount", "all", spec.count)
        ask(a, "SetAuraGroupLayout", "all", { elementSpacing = AR.GAP / k, lineSpacing = AR.GAP / k, elementWidth = AR.BASE, elementHeight = AR.BASE })
    end
    local box = a.box
    box:SetScale(k)
    box:ClearAllPoints()
    box:SetPoint(P.point, a.f, P.rel, P.x / k, P.y / k)
    box:SetFrameLevel(a.f:GetFrameLevel() + AR.LEVEL)
    local way = AnchorUtil and AnchorUtil.FlowDirection
    if way then
        ask(a, "SetFlowLayoutAnchorPoint", P.flow)
        ask(a, "SetFlowLayoutGrowthDirection", P.right and way.Right or way.Left, P.down and way.Down or way.Up)
    end
    ask(a, "SetFlowLayoutMaximumLineSize", P.line * (AR.BASE + AR.GAP / k))
    ask(a, "SetAuraGroupEnabled", "all", true)
    if a.f.unit then ask(a, "SetUnit", a.f.unit) end
    box:Show()
end
function AR.Dress(a, from, w, h, over, under, after, where, lift, free)
    local spec = AR.Spec(a, from, where)
    spec.lift, spec.free = lift or 0, free
    a.on = spec.where ~= nil and spec.where ~= false and spec.where ~= "off"
    a.plan = a.on and AR.Plan(spec, w, h, over, under, after, a.plan) or nil
    local removes, n
    if a.on and spec.which == "remove" then removes, n = ns.frameActs.Removes() end
    a.removes = removes
    if a.on then AR.Times(a) end
    local filter, others
    local watch = a.on and spec.which == "watch"
    if watch and #ns.frameActs.Gives() == 0 then a.on = false end
    if watch then ns.groupSigns.Dress(a) elseif a.spots then ns.groupSigns.Away(a) end
    if a.on and not watch then filter, others = AR.Ask(a.harm, spec.which, removes, n) end
    if a.made then
        if not filter and not watch then a.on = false end
        return
    end
    if filter and AR.Fills() then fill(a, filter, others) end
    if not filter then
        if a.box then ask(a, "SetAuraGroupEnabled", "all", false); a.box:Hide() end
        a.on = watch and a.on or false
    end
    if a.box or not a.on or watch then AR.Draw(a, {}) end
end
-- Another unit is that frame's now (a raid's): in a fight too.
function AR.Whose(a)
    if a.box and a.f.unit and a.on and not a.spots then ask(a, "SetUnit", a.f.unit); ask(a, "UpdateAllAuras") end
    if a.spots then ns.groupSigns.Whose(a) end
end
-- Another one is that unit now: the game looks again.
function AR.Again(a)
    if a.box and a.on and not a.spots then ask(a, "UpdateAllAuras") end
    if a.slots and a.spots then AR.Do(a.slots, "UpdateAllAuras") end
end
local NAMES = { "Curse", "Poison", "Magic", "Disease" }
function AR.Sample(a, n, looks, unit)
    if a.spots then
        if unit then return ns.groupSigns.Look(a) end
        return ns.groupSigns.Sample(a, looks)
    end
    if a.box then a.box:Hide() end                                     -- (the game's own, till the area is dressed again)
    local most = a.on and a.spec.count or 0
    local list = unit and a.on and AR.Pick(AR.Read(unit, a.harm), most, a.spec.which, a.removes) or {}
    local icons, kinds = a.harm and AR.SAMPLES or AR.GOOD, {}
    for _, kind in ipairs(a.harm and NAMES or {}) do
        if a.spec.which ~= "remove" or a.removes[kind] then kinds[#kinds + 1] = kind end
    end
    for i = #list + 1, math.min(n, most) do
        local left = AR.LEFT[(i - 1) % #AR.LEFT + 1]
        list[i] = { sample = true, icon = icons[(i - 1) % #icons + 1], count = i == 2 and 3 or 0, duration = left * 1.5, expires = GetTime() + left,
            kind = a.spec.which == "remove" and kinds[(i - 1) % #kinds + 1] or kinds[i] }
    end
    AR.Draw(a, list)
end

-- What this client lets Flow know of somebody's buffs, in a fight and out of one: asked once each, a little after it began or ended.
-- "hidden" means an add-on can't tell, so Flow never says "missing" from it.
AR.told = {}
function AR.Say(unit)
    local out = {}
    for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, 1, filter)
        local said
        if not ok then said = "refused"
        elseif type(a) ~= "table" then said = a == nil and "nothing" or "hidden"
        else
            said = (safe(a.name) and "name" or "name hidden") .. ", " .. (ns.plateSquare.Hidden(a.dispelName) and "kind hidden" or "kind told")
                .. ", " .. (safe(a.spellId) and "spell" or "spell hidden")
        end
        out[#out + 1] = filter:lower() .. ": " .. said
    end
    return unit .. " " .. table.concat(out, "; ")
end
function AR.Tell(fight)
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
    local out = {}
    for _, unit in ipairs({ "player", "target", "party1", "raid1" }) do
        if UnitExists(unit) then out[#out + 1] = AR.Say(unit) end
    end
    local S2 = C_Secrets
    for _, name in ipairs({ "ShouldAurasBeSecret", "HasSecretRestrictions" }) do
        if S2 and S2[name] then
            local ok, v = pcall(S2[name])
            out[#out + 1] = name .. " " .. tostring(ok and safe(v))
        end
    end
    AR.told[fight and "fight" or "peace"] = table.concat(out, " | ")
end
-- (Once each a session while the frames are used: it's a question about the client.)
local function askLater(fight)
    if AR.told[fight and "fight" or "peace"] or not ns.unitFrames.Enabled() then return end
    ns.perf.Later(3, function()
        if (InCombatLockdown() and true or false) == fight then AR.Tell(fight) end
    end)
end
ns:On("PLAYER_REGEN_DISABLED", function() askLater(true) end)
ns:On("PLAYER_REGEN_ENABLED", function() askLater(false) end)

-- The diagnostics ("--- unit frames").
function AR.Lines()
    local st = AR.stats
    return { ns.groupSigns.Line(), ns.iconTime.Line(), string.format("buffs and debuffs filled by the game: %s, containers %d, calls refused %d%s",
        AR.can == nil and "not tried yet" or AR.can and "yes" or "no", st.made, st.refused, st.why and " (the last: " .. st.why .. ")" or ""),
        "what add-ons are told in a fight: " .. (AR.told.fight or "not asked yet"),
        "and out of one: " .. (AR.told.peace or "not asked yet") }
end
