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
--   AR.Dress(a, spec, w, h, over, under, after)      out of a fight: as chosen now. w, h: the frame's; over, under: what hangs over and
--                                                    under it (a cast bar); after: an area at the same side that comes first
--   AR.Again(a)                                      somebody else is that unit now
--   AR.Sample(a, n)                                  made-up ones
-------------------------------------------------------------------------------

local _, ns = ...
local AR = {}
ns.auraArea = AR

AR.BASE = 24             -- an icon, in the container's units
AR.GAP = 2               -- between two, and from the frame
AR.BESIDE = 4            -- from the frame's side
AR.KINDS = { Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Poison = { 0, 0.6, 0 } }
AR.OTHER = { 0.8, 0.1, 0.1 }
AR.QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
AR.SAMPLES = { "Interface\\Icons\\Spell_Shadow_CurseOfSargeras", "Interface\\Icons\\Spell_Nature_CorrosiveBreath", "Interface\\Icons\\Spell_Frost_FrostNova",
    "Interface\\Icons\\Ability_Gouge" }
AR.GOOD = { "Interface\\Icons\\Spell_Nature_Regeneration", "Interface\\Icons\\Spell_Holy_WordFortitude", "Interface\\Icons\\Spell_Nature_Thorns", "Interface\\Icons\\Spell_Holy_MagicalSentry" }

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
-- Where an area stands. spec: { where, size, count }; w, h: the frame's; over, under; after: another area's plan at the same side.
-- -> { point, rel, x, y (from the frame's corner), right, down (the way it grows), line (how many side by side), deep (how far it reaches) }
function AR.Plan(spec, w, h, over, under, after, out)
    out = out or {}
    local step = spec.size + AR.GAP
    local where = spec.where
    local beyond = after and after.where == where and after.deep + AR.GAP or 0
    out.where = where
    if where == "top" or where == "bottom" then
        local line = math.max(1, math.floor((w + AR.GAP) / step))
        out.line = math.min(line, spec.count)
        out.deep = math.ceil(spec.count / out.line) * step - AR.GAP
        out.right, out.down, out.x = true, where == "bottom", 0
        if where == "top" then out.point, out.rel, out.y = "BOTTOMLEFT", "TOPLEFT", AR.GAP + (over or 0) + beyond
        else out.point, out.rel, out.y = "TOPLEFT", "BOTTOMLEFT", -(AR.GAP + (under or 0) + beyond) end
    else
        -- (Beside it: as many lines as the frame is high, one at least.)
        local lines = math.max(1, math.floor((h + AR.GAP) / step))
        out.line = math.ceil(spec.count / lines)
        out.deep = out.line * step - AR.GAP
        out.right, out.down, out.y = where == "right", true, 0
        if lines == 1 then out.y = (spec.size - h) / 2 end
        if where == "right" then out.point, out.rel, out.x = "TOPLEFT", "TOPRIGHT", AR.BESIDE + beyond
        else out.point, out.rel, out.x = "TOPRIGHT", "TOPLEFT", -(AR.BESIDE + beyond) end
    end
    return out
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
local function ask(a, method, ...)
    local fn = a.box[method]
    if not fn then return try(method, error, "this client hasn't got it") end
    return try(method, fn, a.box, ...)
end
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
    end
    b.top = CreateFrame("Frame", nil, b)                      -- (over the cooldown's shade)
    b.top:SetAllPoints(b)
    b.count = b.top:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetJustifyH("RIGHT")
    b.count:SetPoint("BOTTOMRIGHT", 0, 1)
end
AR.Parts = parts
local function gameIcon(harm)
    return function(b)
        parts(b)
        try("SetIcon", b.SetIcon, b, b.tex)
        try("SetApplicationCount", b.SetApplicationCount, b, b.count)
        if b.cd then try("SetDurationCooldown", b.SetDurationCooldown, b, b.cd) end
        local styles = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
        if harm and styles then
            try("AddDispelTypeTexture", b.AddDispelTypeTexture, b, b.edge, { style = styles.PreserveAsset, showWhenHarmful = true, showWithoutDispelType = true })
        end
    end
end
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
    if not a then return nil end
    return { unit = ic.auraUnit, who = UnitGUID and safe(UnitGUID(ic.auraUnit)) or nil, name = a.name, harm = a.harm, inst = a.inst,
        spell = a.spell, at = a.expires > 0 and a.expires or math.huge, view = "Flow Unit Frames (" .. tostring(ic.auraUnit) .. ")" }
end
local function ownIcon(a, i)
    local ic = a.icons[i]
    if not ic then
        ic = CreateFrame("Frame", nil, a.f)
        ic.auraUnit = a.f.unit          -- (not .unit: a frame with that is a unit frame to click-casting and Flow's click card)
        parts(ic)
        if not a.made then ns.auraTip.Attach(ic, AR.AuraOf) end
        a.icons[i] = ic
    end
    local P, k = a.plan, a.spec.size / AR.BASE
    local step = AR.BASE + AR.GAP / k
    local col, row = (i - 1) % P.line, math.floor((i - 1) / P.line)
    ic:SetScale(k)
    ic:ClearAllPoints()
    ic:SetPoint(P.point, a.f, P.rel, P.x / k + (P.right and 1 or -1) * col * step, P.y / k + (P.down and -1 or 1) * row * step)
    return ic
end
function AR.Draw(a, list)
    for i = 1, math.max(#list, #a.icons) do
        local d = list[i]
        local ic = d and ownIcon(a, i) or a.icons[i]
        ic.aura = d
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
function AR.Spec(a, from)
    local s, d = a.spec, a.harm and "debuff" or "buff"
    s.where, s.size, s.count, s.which = from[d .. "s"], from[d .. "Size"], from[d .. "Count"], from[d .. "Which"] or "all"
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
        ok = ask(a, "AddAuraGroup", "all", filter, { initializeFrame = gameIcon(a.harm), maxFrameCount = spec.count, candidateFilters = others, sortMethod = sort,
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
    local way = AnchorUtil and AnchorUtil.FlowDirection
    if way then
        ask(a, "SetFlowLayoutAnchorPoint", P.point)
        ask(a, "SetFlowLayoutGrowthDirection", P.right and way.Right or way.Left, P.down and way.Down or way.Up)
    end
    ask(a, "SetFlowLayoutMaximumLineSize", P.line * (AR.BASE + AR.GAP / k))
    ask(a, "SetAuraGroupEnabled", "all", true)
    ask(a, "SetUnit", a.f.unit)
    box:Show()
end
function AR.Dress(a, from, w, h, over, under, after)
    local spec = AR.Spec(a, from)
    a.on = spec.where ~= nil and spec.where ~= false and spec.where ~= "off"
    a.plan = a.on and AR.Plan(spec, w, h, over, under, after, a.plan) or nil
    local removes, n
    if a.on and spec.which == "remove" then removes, n = ns.frameActs.Removes() end
    a.removes = removes
    local filter, others
    if a.on then filter, others = AR.Ask(a.harm, spec.which, removes, n) end
    if a.made then return end
    if filter and AR.Fills() then fill(a, filter, others) end
    if not filter then
        if a.box then ask(a, "SetAuraGroupEnabled", "all", false); a.box:Hide() end
        a.on = false
    end
    if a.box or not a.on then AR.Draw(a, {}) end
end
-- Another one is that unit now: the game looks again.
function AR.Again(a) if a.box and a.on then ask(a, "UpdateAllAuras") end end
local NAMES = { "Curse", "Poison", "Magic" }
function AR.Sample(a, n)
    local list = {}
    local icons = a.harm and AR.SAMPLES or AR.GOOD
    for i = 1, a.on and math.min(n, a.spec.count) or 0 do
        local kind = a.harm and NAMES[i] or nil
        if a.spec.which ~= "remove" or a.removes[kind or ""] then
            list[#list + 1] = { icon = icons[(i - 1) % #icons + 1], count = i == 2 and 3 or 0, kind = kind, duration = 0, expires = 0 }
        end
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
    return { string.format("buffs and debuffs filled by the game: %s, containers %d, calls refused %d%s",
        AR.can == nil and "not tried yet" or AR.can and "yes" or "no", st.made, st.refused, st.why and " (the last: " .. st.why .. ")" or ""),
        "what add-ons are told in a fight: " .. (AR.told.fight or "not asked yet"),
        "and out of one: " .. (AR.told.peace or "not asked yet") }
end
