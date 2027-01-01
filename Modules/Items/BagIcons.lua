-- Marks on your bag slots (Blizzard bags; other bag addons aren't covered).
-- Two corners, each for one kind of mark (0.35.317: "the icon in the top
-- right for what the type of the item is, and then up in the top left, what
-- it's going to do ... the auctioneer icon, however, is on the right. I think
-- that one should go on the left, and we should make this a generalization"):
--   top left, what Flow will do with it (group "action"):
--     (o) read or use it now: the step you're on uses it, or another step you
--     can do where you stand, or you can learn what it teaches (UseNow.lua),
--     the bank (Flow Banker puts it away at your next visit), the gold coin
--     (sell), the auctioneer's mark (the auction house), DE (disenchant)
--   top right, why it's kept (group "kind"), ONE reason, the strongest (KeepCorner.lua, 0.35.1028):
--     a profession's tool or gear, its material, a quest item "!", a gear set, a spec, BoE
--   bottom row (gear): one icon per spec, with a mark above: green arrow up =
--     better than that spec's gear, red arrow down = worse, grey dash = same
-- Every mark is a registration, ns:Register("bagMark", key, { group, order,
-- build, wants, paint, x, y }): its group decides its corner (B.CORNER), and
-- in each corner the first mark (lowest order) that wants the item shows. A
-- new mark is a new registration, in the corner its meaning belongs to.
-- The item tooltip says what Flow would do and why.  /flow bags on|off

local _, ns = ...
local D = ns.disposition
local B = {}
ns.bagIcons = B

-- What goes into your bank at your next visit (Flow Banker's own list, so the
-- icon and the Deposit button always agree; your choices in its window count).
-- Pure: the list's rows as a set. rows: { { id } } -> { [itemID] = true }
function B.BankSet(rows)
    local set = {}
    for _, r in ipairs(rows or {}) do
        if type(r) == "table" and r.id then set[r.id] = true end
    end
    return set
end
-- Pure: does this bag item get the bank icon? Never what you should use now
-- (that has the (o) in the same corner). use: UseNow.lua's answer for it, or nil.
function B.ToBank(id, set, use)
    return (id and set and set[id] and not use) and true or false
end
B.bankSet = {}
function B.RefreshBankSet()
    local K = ns.banker
    local ok, rows = pcall(function() return K and K.List and K.List() or {} end)
    B.bankSet = B.BankSet(ok and rows or {})
    return B.bankSet
end
B.BANK_TIP = "Flow Banker: goes into your bank at your next visit (Deposit there; change it in the Flow Banker)."

-- Puts the auctioneer's picture on a texture. -> true when the game has one.
B.AH_ATLASES = { "Auctioneer", "auctioneer" }
B.AH_FILE = "Interface\\Minimap\\Tracking\\Auctioneer"
function B.SetAuctionIcon(tex)
    if tex.SetAtlas and C_Texture and C_Texture.GetAtlasInfo then
        for _, name in ipairs(B.AH_ATLASES) do
            if C_Texture.GetAtlasInfo(name) and pcall(tex.SetAtlas, tex, name) then return true end
        end
    end
    tex:SetTexture(B.AH_FILE)
    return tex:GetTexture() ~= nil
end

-------------------------------------------------------------------------------
-- The two corners, and which mark each shows.
-------------------------------------------------------------------------------

-- Where a group's marks sit on the slot (x, y: the usual offset; a mark can
-- give its own, letters sit a little inside the edge).
B.CORNER = {
    action = { point = "TOPLEFT", x = -2, y = 2 },     -- what Flow will do with it
    -- (0.35.432: up and out over the corner, as the left one is, and a little further: it sat
    -- inside the border and covered more of the item's own picture.)
    kind   = { point = "TOPRIGHT", x = 3, y = 3 },     -- what it is
    -- (26.53.82) That it could go when the bags are nearly full (BagRoom.lua): beside the coin or the auctioneer's mark,
    -- which every such thing has, so both are read.
    drop   = { point = "TOPLEFT", x = 13, y = 3 },
}

-- The marks, by their order (built once: every registration is made as the
-- files load, before any bag is painted).
local markList
function B.MarkList()
    if markList then return markList end
    local list = {}
    for key, def in ns:Each("bagMark") do
        list[#list + 1] = { key = key, group = def.group, order = def.order or 50, wants = def.wants, def = def }
    end
    table.sort(list, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.key < b.key
    end)
    markList = list
    return list
end

-- Pure: the mark each corner shows: { [group] = key }. list: marks as
-- B.MarkList gives them ({ key, group, order, wants }), lowest order first;
-- ctx: { v = Flow's decision (D:Decide: action, icon, reason, item), id,
-- focus = to read or use now (UseNow.lua), bank = Flow Banker puts it away }.
function B.PickMarks(list, ctx)
    local out = {}
    for _, m in ipairs(list or {}) do
        if B.CORNER[m.group] and not out[m.group] and m.wants then
            local ok, want = pcall(m.wants, ctx)
            if ok and want then out[m.group] = m.key end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- The marks. Top left, what Flow will do with it (group "action").
-------------------------------------------------------------------------------

local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local function letters(m, text, r, g, b)
    local s = m:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    s:SetText(text)
    s:SetTextColor(r, g, b)
    return s
end
local function icon(m, size)
    local t = m:CreateTexture(nil, "OVERLAY")
    t:SetSize(size or 14, size or 14)
    return t
end

-- Flow's target marker (o) in the route colour: read or use this now ("Learn
-- Brilliant Smallfish: use the recipe in your bags"). Which: UseNow.lua.
ns:Register("bagMark", "step", { group = "action", order = 10, x = -3, y = 3,
    build = function(m)
        local f = CreateFrame("Frame", nil, m)
        f:SetSize(14, 14)
        f:SetFrameLevel(m:GetFrameLevel() + 2)
        local function disc(sub, inset)
            local t = f:CreateTexture(nil, "OVERLAY", nil, sub)
            t:SetTexture(CIRCLE)
            t:SetPoint("TOPLEFT", inset, -inset); t:SetPoint("BOTTOMRIGHT", -inset, inset)
            return t
        end
        f.edge, f.ring, f.hole, f.dot = disc(1, -1), disc(2, 0), disc(3, 2), disc(4, 4)
        f.edge:SetVertexColor(0, 0, 0, 0.9)
        f.hole:SetVertexColor(0.05, 0.05, 0.08, 1)
        return f
    end,
    wants = function(ctx) return ctx.focus end,
    paint = function(f)
        local c = ns.theme.route
        f.ring:SetVertexColor(c[1], c[2], c[3], 1)
        f.dot:SetVertexColor(c[1], c[2], c[3], 1)
    end })

-- The bank: Flow Banker puts it in at your next visit (0.35.300).
ns:Register("bagMark", "bank", { group = "action", order = 20,
    build = function(m)
        local t = icon(m)
        local okAtlas = t.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Banker")
            and pcall(t.SetAtlas, t, "Banker")
        if not okAtlas then t:SetTexture("Interface\\Icons\\INV_Misc_Bag_10") end
        return t
    end,
    wants = function(ctx) return ctx.bank end })

-- Sell: the gold coin.
ns:Register("bagMark", "sell", { group = "action", order = 30, x = -1, y = 1,
    build = function(m)
        local t = icon(m)
        t:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
        return t
    end,
    wants = function(ctx) return ctx.v.action == "sell" end })

-- The auction house: the game's auctioneer mark (0.35.304), or the letters
-- AH on a game without that picture (the mark after it).
ns:Register("bagMark", "ah", { group = "action", order = 40, x = -2, y = 2,
    build = function(m)
        local t = icon(m, 15)
        B.ahPicture = B.SetAuctionIcon(t)
        return t
    end,
    wants = function(ctx) return ctx.v.action == "ah" and B.ahPicture == true end })
ns:Register("bagMark", "ahLetters", { group = "action", order = 41, x = 2, y = -2,
    build = function(m) return letters(m, "AH", 0.4, 0.8, 1.0) end,
    wants = function(ctx) return ctx.v.action == "ah" end })

-- (0.35.663) Marked to destroy: a red X, whatever room you have. "There's no border on them yet,
-- indicating that this should be destroyed": the yellow and red borders come only as your bags fill
-- (BagBorder.lua); with 39 free nothing said so.
-- (0.35.664: "make them on the border instead of inside of it, just like the other icons": out over the
-- corner, as the coin and the auctioneer sit.)
ns:Register("bagMark", "destroy", { group = "action", order = 45, x = -2, y = 3,
    build = function(m) return letters(m, "X", 1, 0.3, 0.25) end,
    wants = function(ctx) return ctx.v.destroy == true end })

-- Disenchant.
ns:Register("bagMark", "de", { group = "action", order = 50, x = 2, y = -2,
    build = function(m) return letters(m, "DE", 0.75, 0.5, 1.0) end,
    wants = function(ctx) return ctx.v.action == "de" end })

-------------------------------------------------------------------------------
-- Top right, what it is (group "kind"): a quest item's "!", a profession's
-- icon for its tools and materials (Disposition.lua's icon for the reason
-- it's kept).
-------------------------------------------------------------------------------

-- What it is: a profession's icon, or one for each profession it's for
-- (0.35.473), side by side from the corner inwards, a little smaller and
-- overlapping when there are several. A thing for one profession looks as it did.
B.KIND_MAX = 3
-- Pure: each icon's size and how far it's shifted left of the corner.
function B.KindLayout(n)
    n = math.max(1, math.min(n or 1, B.KIND_MAX))
    local size = n == 1 and 14 or 11
    local step = n == 1 and 0 or 8
    local out = {}
    for i = 1, n do out[i] = { size = size, x = -(i - 1) * step } end
    return out
end
-- (0.35.722) A mark is a texture path (as ever), or { atlas = name } (the game's own picture: the
-- repeatable quest's), or { file, color } (a picture tinted: the quest mark in blue). QuestIcons.lua.
function B.PaintMark(t, mark)
    if type(mark) == "table" then
        if mark.atlas and t.SetAtlas and pcall(t.SetAtlas, t, mark.atlas) then
            t:SetVertexColor(1, 1, 1, 1)
            return "atlas"
        end
        t:SetTexture(mark.file or "Interface\\GossipFrame\\AvailableQuestIcon")
        local c = mark.color or { 1, 1, 1 }
        t:SetVertexColor(c[1], c[2], c[3], 1)
        return "file"
    end
    t:SetTexture(mark)
    t:SetVertexColor(1, 1, 1, 1)
    return "file"
end
-- (26.53.229) The corner's pictures, for a profession's mark, a gear set's and a spec's alike (SetMarks.lua, KeepCorner.lua).
-- Each picture is made when one is first shown there: most slots never need one. trim: a picture with the game's own
-- border, which is cut off.
function B.KindRow(m, trim)
    local f = CreateFrame("Frame", nil, m)
    f:SetSize(14, 14)
    f.icons, f.trim = {}, trim
    return f
end
-- size: of one alone (nil: 14)
function B.PaintKind(f, list, size)
    if f.list == list then return end   -- (painted already, and a pick's list is never changed: KeepCorner.lua)
    f.list = list
    local lay = B.KindLayout(#list)
    for i = 1, math.max(#f.icons, math.min(#list, B.KIND_MAX)) do
        local l, t = list[i] and lay[i], f.icons[i]
        if l then
            if not t then
                t = icon(f)
                t:SetDrawLayer("OVERLAY", B.KIND_MAX - i)   -- (the first on top)
                if f.trim then t:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
                f.icons[i] = t
            end
            B.PaintMark(t, list[i])
            local wide = #list == 1 and size or l.size
            t:SetSize(wide, wide)
            t:ClearAllPoints()
            t:SetPoint("TOPRIGHT", f, "TOPRIGHT", l.x, 0)
            t:Show()
        elseif t then t:Hide() end
    end
end
ns:Register("bagMark", "what", { group = "kind", order = 10,
    build = function(m) return B.KindRow(m) end,
    -- (0.35.1028) One reason only: the strongest by KeepCorner.lua's order (a set, a spec and BoE have
    -- marks of their own in this corner; only one of them shows).
    wants = function(ctx) return ns.keepCorner.Wants(ctx, "what") end,
    paint = function(f, ctx)
        local p = ns.keepCorner.ForCtx(ctx)
        B.PaintKind(f, p and p.icons or {})
    end })

-------------------------------------------------------------------------------
-- Painting a slot.
-------------------------------------------------------------------------------

local function marks(button)
    if button.flowMarks then return button.flowMarks end
    local m = CreateFrame("Frame", nil, button)
    m:SetAllPoints()
    m:SetFrameLevel(button:GetFrameLevel() + 5)
    -- Bottom: the spec badge (Gear/SpecBadge.lua): an icon per spec with an
    -- arrow right above it (better / worse / same as that spec's gear).
    m.specs = ns:SpecBadge(m, 10)
    m.specs:SetPoint("BOTTOMRIGHT", -1, 1)
    m.marks = {}
    for _, e in ipairs(B.MarkList()) do
        local c = B.CORNER[e.group]
        local ok, r = pcall(e.def.build, m)
        if c and ok and r then
            r:ClearAllPoints()
            r:SetPoint(c.point, m, c.point, e.def.x or c.x, e.def.y or c.y)
            r:Hide()
            m.marks[e.key] = r
        end
    end
    button.flowMarks = m
    return m
end

-- Each corner's mark for this thing, the others hidden. m: marks(button)'s
function B.ShowMarks(m, ctx)
    local list = B.MarkList()
    local pick = B.PickMarks(list, ctx)
    for _, e in ipairs(list) do
        local r = m.marks[e.key]
        if r then
            local on = pick[e.group] == e.key
            if on and e.def.paint then pcall(e.def.paint, r, ctx) end
            r:SetShown(on)
        end
    end
end
B._Marks = marks   -- (tests)

local function clear(button)
    local m = button.flowMarks
    if not m then return end
    m.specs:Hide()
    for _, r in pairs(m.marks) do r:Hide() end
end

-- Pure: Flow's decision for a thing lying in the bank (0.35.464). The same
-- rules as in your bags, but what Flow Banker would take out to sell (it's
-- over what your professions need, or Flow sells it) shows that, not "keep".
--   v: D:Decide's verdict; out: Flow Banker's take-out action for it ("ah" |
--   "sell" | "route" | "quest" | nil)
--   why: the Banker's reason for it
function B.BankVerdict(v, out, why)
    if type(v) ~= "table" then return v end
    if v.action == "keep" and (out == "ah" or out == "sell") then
        local w = {}
        for k, val in pairs(v) do w[k] = val end
        w.action = out
        w.reason = why or v.reason
        return w
    end
    return v
end

-- (26.53.182) Which slot took long and what in it: "slots, a few each frame, 40 ms of 51" named no slot, and one is enough to
-- make a frame long. Each part of a slot's painting is timed; the longest slots of the session are kept with their dearest
-- part and told in "--- turns" (B.SlotLines).
B.SLOT_LONG = 8
B.SLOTS_KEPT = 5
B.longSlots = {}
local clock = debugprofilestop or function() return 0 end
B.look = { ms = 0, most = 0 }   -- the slot being painted, or the last one
-- Pure: a part of the slot being painted took ms. s: the slot's look
function B.SlotPart(s, part, ms)
    s.ms = s.ms + ms
    if ms > s.most then s.most, s.part = ms, part end
end
-- Pure: keeps the longest. list: as B.longSlots; s: a slot's look, with id and inBank
function B.KeepLong(list, s, now)
    if s.ms < B.SLOT_LONG then return false end
    list[#list + 1] = { ms = s.ms, most = s.most, part = s.part, id = s.id, inBank = s.inBank, at = now }
    table.sort(list, function(a, b) return a.ms > b.ms end)
    for i = #list, B.SLOTS_KEPT + 1, -1 do list[i] = nil end
    return true
end
function B.SlotLines()
    local out = {}
    for _, s in ipairs(B.longSlots) do
        out[#out + 1] = string.format("  %s: one slot %s took %.0f ms to paint, %.0f of them %s: %s", date("%H:%M:%S", s.at),
            s.inBank and "in the bank" or "in your bags", s.ms, s.most, tostring(s.part), s.id and ns.itemName.Diag(s.id) or "an empty one")
    end
    return out
end

local lapAt = 0
local function lap(part)
    local t = clock()
    B.SlotPart(B.look, part, t - lapAt)
    lapAt = t
end
local function paint(button, bag, slot, inBank)
    local look = B.look
    look.ms, look.most, look.part = 0, 0, nil
    lapAt = clock()
    local link = bag and slot and (C_Container and C_Container.GetContainerItemLink or GetContainerItemLink)(bag, slot)
    look.id, look.inBank = B.IdOf(link), inBank
    -- The quality's border (BagBorder.lua, 0.35.429): on every item, whether or not Flow's marks are on.
    if ns.bagBorder then pcall(ns.bagBorder.PaintLink, button, link) end
    lap("its border")
    if not link or not ns.db.bags.enabled then clear(button) return end
    local v = D.Paced(D.Decide, D, bag, slot, link)
    lap("what Flow does with it")
    if not v then clear(button) return end
    -- (0.35.662) Marked to destroy: yellow as your bags fill, red when they're full (BagBorder.lua).
    if v.destroy and not inBank and ns.bagBorder then pcall(ns.bagBorder.PaintDestroy, button, ns.bagBorder.FreeNow()) end
    local m = marks(button)
    lap("making its marks")
    local id = look.id
    local use = not inBank and ns.useNow.For(id, v) or nil
    lap("what to use now")
    if inBank then v = B.BankVerdict(v, B.bankOut and B.bankOut[id] or nil, B.bankOutWhy and B.bankOutWhy[id] or nil) end
    m.bag, m.slot = not inBank and bag or nil, not inBank and slot or nil   -- (26.53.82: which stack the button shows, for the tooltip)
    local ctx = { v = v, id = id, focus = use ~= nil, bag = m.bag, slot = m.slot }
    -- (The "goes to the bank" mark is for your bags: a thing in the bank is there already.)
    ctx.bank = (not inBank) and v.action == "keep" and B.ToBank(id, B.bankSet, use)
    B.ShowMarks(m, ctx)
    lap("its marks")
    -- (26.52.126) The arrows go by what a click on each spec's set icon does: green goes on, yellow waits (KeepSets.lua).
    local g = v.item.gear
    if g and g.canUse then m.specs:Set(g.diffs, not inBank and ns.keepSets.MarkStates(g.diffs, bag .. ":" .. slot, id) or nil) else m.specs:Hide() end
    lap("the arrows of the specs")
end

-- Flow's marks on a slot Flow draws itself (Flow Banker's grids, 0.35.477):
-- "In the full banker where it shows the icons, it doesn't show all of the
-- upgrade or what professions they're good for, all the icons that we have."
-- By item ID, since such a cell isn't a bag slot: the same decision the bank's
-- own slots show (B.BankVerdict for a thing in the bank).
--   inBank: the cell is a thing in your bank; toBank: Flow Banker puts it away
function B.PaintId(button, id, inBank, toBank)
    if not button then return false end
    if not (id and ns.db.bags.enabled) then clear(button) return false end
    local ok, v = pcall(D.DecideId, D, id)
    if not (ok and v) then clear(button) return false end
    if inBank then
        if not B.bankOut and B._bankOutSet then B.bankOut, B.bankOutWhy = B._bankOutSet() end
        B.bankOut = B.bankOut or {}
        v = B.BankVerdict(v, B.bankOut[id], B.bankOutWhy and B.bankOutWhy[id] or nil)
    end
    local m = marks(button)
    local ctx = { v = v, id = id, focus = not inBank and ns.useNow.For(id, v) ~= nil, bank = (not inBank) and toBank == true }
    B.ShowMarks(m, ctx)
    local g = v.item and v.item.gear
    if g and g.canUse then m.specs:Set(g.diffs, not inBank and ns.keepSets.MarkStates(g.diffs, nil, id) or nil) else m.specs:Hide() end
    return true
end

-- Calls fn(button, bag, slot) for every visible Blizzard bag slot button.
local function eachButton(fn)
    local frames = {}
    if ContainerFrameCombinedBags then frames[#frames + 1] = ContainerFrameCombinedBags end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f then frames[#frames + 1] = f end
    end
    for _, f in ipairs(frames) do
        if f:IsShown() then
            if f.EnumerateValidItems then
                for _, b in f:EnumerateValidItems() do
                    fn(b, b.GetBagID and b:GetBagID() or f:GetID(), b:GetID())
                end
            elseif f.Items then
                for _, b in ipairs(f.Items) do
                    if b:IsShown() then fn(b, b.GetBagID and b:GetBagID() or f:GetID(), b:GetID()) end
                end
            elseif f:GetName() then
                local bag = f:GetID()
                for j = 1, 36 do
                    local b = _G[f:GetName() .. "Item" .. j]
                    if b and b:IsShown() then fn(b, bag, b:GetID()) end
                end
            end
        end
    end
end

-- (0.35.730) One item lit up in your bags: what Flow Auctions' Post next (or a buy button) is about to
-- do, while you point at it. A gold frame round each slot holding it; nil clears them.
-- (0.35.732) "I see the highlight, can we make the border yellow?" It was the action bar's glow, added
-- on (blended), which came out pale over a bright icon. Now a plain yellow border, B.LIGHT_EDGE thick.
B.LIGHT = { 1, 0.9, 0.1, 1 }
B.LIGHT_EDGE = 2
-- Four edges round a slot, shown and hidden together.
local function border(button)
    local edges = {}
    local e = B.LIGHT_EDGE
    for i = 1, 4 do
        local t = button:CreateTexture(nil, "OVERLAY", nil, 7)
        if i == 1 then t:SetPoint("TOPLEFT"); t:SetPoint("TOPRIGHT"); t:SetHeight(e)
        elseif i == 2 then t:SetPoint("BOTTOMLEFT"); t:SetPoint("BOTTOMRIGHT"); t:SetHeight(e)
        elseif i == 3 then t:SetPoint("TOPLEFT"); t:SetPoint("BOTTOMLEFT"); t:SetWidth(e)
        else t:SetPoint("TOPRIGHT"); t:SetPoint("BOTTOMRIGHT"); t:SetWidth(e) end
        edges[i] = t
    end
    return {
        edges = edges,
        SetVertexColor = function(_, r, g, b, a) for _, t in ipairs(edges) do t:SetColorTexture(r, g, b, a) end end,
        Show = function() for _, t in ipairs(edges) do t:Show() end end,
        Hide = function() for _, t in ipairs(edges) do t:Hide() end end,
        IsShown = function() return edges[1]:IsShown() end,
    }
end
B._Border = border   -- (tests)
local lit = {}
-- Pure: the item ID in a link ("|Hitem:2318:..." -> 2318), or nil.
function B.IdOf(link)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end
-- (26.52.83) `what` can also be bag slots, { ["bag:slot"] = true }: those are lit and the rest goes a little darker
-- (the pieces a gear set's icon would put on: SetIcons.lua). That's for as long as the mouse is there:
-- B.HighlightBack() ends it, and brings back an item that was lit before.
B.DIM = 0.5
local steady   -- the item lit until told otherwise
function B.Highlight(what)
    for b in pairs(lit) do
        if b.flowLight then b.flowLight:Hide() end
        if b.flowDim then b.flowDim:Hide() end
    end
    wipe(lit)
    local slots = type(what) == "table" and what or nil
    if not slots then steady = what end
    if not what or (slots and not next(slots)) then return 0 end
    local getLink = C_Container and C_Container.GetContainerItemLink or GetContainerItemLink
    local n = 0
    eachButton(function(button, bag, slot)
        local yes
        if slots then yes = slots[tostring(bag) .. ":" .. tostring(slot)] else yes = B.IdOf(getLink and getLink(bag, slot)) == what end
        if yes then
            if not button.flowLight then button.flowLight = border(button) end
            local c = B.LIGHT
            button.flowLight:SetVertexColor(c[1], c[2], c[3], c[4])
            button.flowLight:Show()
            lit[button] = true
            n = n + 1
        elseif slots then
            if not button.flowDim then
                button.flowDim = button:CreateTexture(nil, "OVERLAY", nil, 6)
                button.flowDim:SetAllPoints()
                button.flowDim:SetColorTexture(0, 0, 0, B.DIM)
            end
            button.flowDim:Show()
            lit[button] = true
        end
    end)
    return n
end
function B.HighlightBack() return B.Highlight(steady) end

-------------------------------------------------------------------------------
-- The bank (0.35.464). "All of the Flow icons for if the item should be
-- auctioned or is a quest item or if it's for professions and if it should be
-- vendored are completely missing from all of the items in the bank ... and
-- the gear improvement for each of the different specs."
-------------------------------------------------------------------------------
-- The same marks, borders and spec badges on the bank's own slots. The bank's
-- window differs from client to client, so its buttons are looked for three
-- ways (B.bankHow says which one found them; /flow bags prints it):
--   "panel"   the newer bank (BankFrame.BankPanel): each button knows its tab
--             and slot;
--   "classic" BankFrameItem1.. for the main bank (bank bags open as ordinary
--             bag windows, which the bags' own pass already covers).
-- Pure: a bank button's container and slot. -> bag, slot (nil: can't tell)
function B.BankSlotOf(b, mainBank)
    if type(b) ~= "table" then return nil end
    local function call(name)
        if type(b[name]) ~= "function" then return nil end
        local ok, v = pcall(b[name], b)
        return ok and type(v) == "number" and v or nil
    end
    local bag = call("GetBankTabID") or (type(b.bankTabID) == "number" and b.bankTabID) or call("GetBagID") or mainBank
    local slot = call("GetContainerSlotID") or (type(b.containerSlotID) == "number" and b.containerSlotID) or call("GetID")
    if not (bag and slot and slot > 0) then return nil end
    return bag, slot
end

function B.BankShown()
    return BankFrame ~= nil and BankFrame.IsShown ~= nil and BankFrame:IsShown() == true
end

-- Calls fn(button, bag, slot) for every bank slot button showing. -> how many, and how they were found
local function eachBankButton(fn)
    if not B.BankShown() then return 0, "closed" end
    local n = 0
    local function one(b, mainBank)
        if type(b) ~= "table" or not (b.IsShown and b:IsShown()) then return end
        local bag, slot = B.BankSlotOf(b, mainBank)
        if bag then n = n + 1; fn(b, bag, slot) end
    end
    local panel = BankFrame.BankPanel or _G.BankPanel
    if panel and panel.IsShown and panel:IsShown() then
        if panel.EnumerateValidItems then
            -- (Some clients hand back the button alone, some an index and the button.)
            for a, b in panel:EnumerateValidItems() do one(type(b) == "table" and b or a) end
        elseif panel.itemButtonPool and panel.itemButtonPool.EnumerateActive then
            for b in panel.itemButtonPool:EnumerateActive() do one(b) end
        end
        if n > 0 then return n, "panel" end
    end
    local main = BANK_CONTAINER or -1
    for i = 1, 200 do
        local b = _G["BankFrameItem" .. i]
        if not b then break end
        one(b, main)
    end
    return n, n > 0 and "classic" or "none found"
end

-- What Flow Banker would take out of the bank now: { [itemID] = action }.
local function bankOutSet()
    local out, why = {}, {}
    local K = ns.banker
    if K and K.TakeOut then
        local ok, rows = pcall(K.TakeOut)
        for _, r in ipairs(ok and rows or {}) do
            if r.id then out[r.id], why[r.id] = r.action, r.reason end
        end
    end
    return out, why
end

B._bankOutSet = bankOutSet   -- (B.PaintId, above, for Flow Banker's grids)
local dirty, acc, wasOpen = true, 0, false

-------------------------------------------------------------------------------
-- (0.35.930) Slots painted a few each frame. Opening the bank decided every
-- item in it in one frame: "the bank's slots" took 53.7 ms (hitches x18 on
-- 0.35.924), about 1.4 ms an item the first time it's decided. The slots to
-- paint go in a queue, and each frame paints them until B.SLOT_MS have gone
-- (always at least one), so a full bank fills in over a few frames and no
-- frame waits on all of it.
-------------------------------------------------------------------------------
B.SLOT_MS = 6
-- Flat, 4 to a slot: button, bag, slot, in the bank. qNext: the next to paint; qN: the last filled.
local queue, qNext, qN = {}, 1, 0
-- Pure: works through a flat list (4 to an entry) from i to n, calling fn(a, b, c, d), until budget
-- ms have gone by clock(), and always at least one. -> the next i (past n: all done)
function B.Drain(list, i, n, budget, clock, fn)
    if i > n then return i end
    local t0 = clock()
    repeat
        fn(list[i], list[i + 1], list[i + 2], list[i + 3])
        i = i + 4
    until i > n or clock() - t0 >= budget
    return i
end
local function clearQueue() wipe(queue); qNext, qN = 1, 0 end
local function queueSlot(b, bag, slot, inBank)
    queue[qN + 1], queue[qN + 2], queue[qN + 3], queue[qN + 4] = b, bag, slot, inBank or false
    qN = qN + 4
end
local function queueBankSlot(b, bag, slot) queueSlot(b, bag, slot, true) end
local function paintQueued(b, bag, slot, inBank)
    -- (A button gone since it was queued, a bag shut: nothing to paint.)
    if b and b.IsShown and b:IsShown() then
        pcall(paint, b, bag, slot, inBank)
        B.KeepLong(B.longSlots, B.look, time())
    end
end
B._Paint = paintQueued   -- (tests)
-- since (26.53.182): when this turn began: what went before the slots in it comes off their share, and with less than
-- B.SLOT_LEAST of it left they wait for the next turn, the driver's (the lists and 6 ms of slots were one run of 18 ms).
B.SLOT_LEAST = 1
-- Pure: what's left for the slots of a share, or nil: none this time.
function B.SlotShare(share, gone)
    local left = share - gone
    return (gone <= 0 or left >= B.SLOT_LEAST) and left or nil
end
local function drain(since)
    local left = B.SlotShare(ns.turns.Share(B.SLOT_MS), since and clock() - since or 0)
    if not left then return end
    qNext = B.Drain(queue, qNext, qN, left, clock, paintQueued)
    if qNext > qN then clearQueue() end
end
-- How many slots are still waiting to be painted. (tests, /flow bags)
function B.Waiting() return math.max(0, (qN - qNext + 1) / 4) end

-- The bank's slots go in the queue, with what Flow Banker takes out of it.
local function refreshBank()
    B.bankOut, B.bankOutWhy = bankOutSet()
    local ok, n, how = pcall(eachBankButton, queueBankSlot)
    if ok and how ~= B.bankHow then
        B.bankHow, B.bankButtons = how, n
        if how ~= "closed" then ns:Log("bags", string.format("the bank's slots: %d found (%s)", n or 0, tostring(how))) end
    elseif ok then
        B.bankButtons = n
    end
end
B._eachBankButton = eachBankButton   -- (tests)
-- (0.35.848) Timed as its own row with parts: "OnUpdate BagIcons.lua" took 60 ms now and then
-- (x13 on 0.35.845) and couldn't say whether it was Flow Banker's lists or the slots' decisions.
B.PERF = "bags: marks on the slots"
-- (26.53.74) The tick asks whether all is decided, but its turn may come frames later (TU.Due), and a bag change in between
-- forgets it all: Flow Banker's list then had up to 122 things decided in this one frame. -> true: asked again, not painted
function B.NotYet()
    if not (D and D.Warmed) or D.Warmed(true) then return false end
    dirty = true
    return true
end
-- (26.53.182) The lists are worked out one after the other, each in a turn of its own once B.LIST_MS of this one are gone: all
-- of them and 6 ms of slots were one piece of 18 ms. What's shown stays until the slot's own turn comes.
B.LIST_MS = 2
B.LISTS = {
    { "what your quests use", function() ns.questBags.Needs() end },   -- (kept a few seconds: Flow Banker's list asks for it next)
    { "Flow Banker's list", function()
        B.RefreshBankSet()
        clearQueue()
        eachButton(queueSlot)
    end },
    { "the bank's take-out list", function() refreshBank() end },
}
-- Works through a list's steps from `at` until budget ms have gone by clock(), and always one. -> the next (past the last: done)
--   stop(): true: no further now (-> nil); said(name): after each
function B.Steps(list, at, budget, now, stop, said)
    local t0 = now()
    repeat
        if stop() then return nil end
        list[at][2]()
        said(list[at][1])
        at = at + 1
    until at > #list or now() - t0 >= budget
    return at
end
local listAt, listWaits = 1, false
local refresh
refresh = ns.perf.Wrap(B.PERF, function()
    listWaits = false
    local t0 = clock()
    local mark = ns.perf.Marker(B.PERF)
    mark()
    local nextOne = B.Steps(B.LISTS, listAt, B.LIST_MS, clock, B.NotYet, mark)
    listAt = nextOne or 1
    if not nextOne then return end   -- (your things are being decided again: asked anew when that's done)
    if nextOne <= #B.LISTS then
        listWaits = true
        ns.turns.Next(refresh, { hand = true })
        return
    end
    listAt = 1
    drain(t0)
    mark("slots, a few each frame")
end)
-- All of it from the start: something changed. (Under way already: begun anew in the turn it waits for.)
local function refreshAll(h)
    listAt = 1
    if not listWaits then ns.turns.Due(refresh, h) end
end
-- (0.35.906) The now-and-then repaint while the backpack is open: your bags' slots only. It rebuilt
-- Flow Banker's list too, about every 3 s, and that list is the slow part (up to 60 ms, x8 on 0.35.890);
-- an item whose details come late already marks the bags changed (GET_ITEM_INFO_RECEIVED), so the list
-- is built again then.
local refreshSlots = ns.perf.Wrap(B.PERF, function()
    local mark = ns.perf.Marker(B.PERF)
    mark()
    if B.Waiting() == 0 then eachButton(queueSlot) end
    drain()
    mark("slots, a few each frame")
end)
-- (0.35.930) While the bank is open its slots are gone over again (see the tick below): timed too,
-- once the slots queued before are all painted.
local refreshBankSlots = ns.perf.Wrap(B.PERF, function()
    if B.NotYet() then return end
    local mark = ns.perf.Marker(B.PERF)
    mark()
    if B.Waiting() > 0 then return end
    local t0 = clock()
    refreshBank()
    mark("the bank's take-out list")
    drain(t0)
    mark("slots, a few each frame")
end)
-- (26.53.82) A mark changed and no bag did: your bags' slots once more, if any shows (they're painted as a bag opens).
-- (Queued whatever is still waiting: those painted before it changed are painted again.)
-- (26.53.182) keys: { ["bag:slot"] = true }: those only (nil: all of them).
local slotsCost = { cost = 0 }
local againAll, again = false, {}
local slotsAgain = ns.perf.Wrap(B.PERF, function()
    local mark = ns.perf.Marker(B.PERF)
    mark()
    eachButton(function(b, bag, slot)
        if againAll or again[tostring(bag) .. ":" .. tostring(slot)] then queueSlot(b, bag, slot) end
    end)
    againAll = false
    wipe(again)
    drain()
    mark("slots, a few each frame")
end)
function B.SlotsAgain(keys)
    if not B.AnyBagShown() then return false end
    if keys then for k in pairs(keys) do again[k] = true end else againAll = true end
    ns.turns.Due(slotsAgain, slotsCost)
    return true
end
local drainSlots = ns.perf.Wrap(B.PERF, function()
    local mark = ns.perf.Marker(B.PERF)
    mark()
    drain()
    mark("slots, a few each frame")
end)

-- Did what to use now change since last asked? sig: UseNow.lua's UN.Sig()
function B.UseChanged(sig)
    if sig == B.lastUse then return false end
    B.lastUse = sig
    return true
end
-- Pure: what the bag marks' tick does. dirty: something changed; open: the backpack is showing;
-- anyShown: any bag frame or the bank is showing; bankShown: the bank is; roll: a random 0..1.
-- -> "all" (Flow Banker's lists, your bags and the bank's slots), "slots" (your bags' slots only,
-- 0.35.906), "bank" (only the bank's slots), "later" (changed, but nothing shows it: wait, still dirty, until a bag or the bank
-- shows) or nil.
-- (0.35.848: every loot (BAG_UPDATE_DELAYED) rebuilt Flow Banker's two lists with every bag
-- shut, painting nothing: the 60 ms hitch while you play.)
-- (0.35.936) warmed == false: Flow is still deciding your bags (and bank) again, a few items each
-- frame (D.Warmed, Disposition.lua): "wait" (still dirty, asked again next frame), since the lists
-- would decide everything left in this one frame: Flow Banker's list 45 ms, the take-out list 56 ms
-- (x20 over 50 ms on 0.35.933). The bank's own pass waits the same way.
function B.TickWork(dirty, open, anyShown, bankShown, roll, warmed)
    if dirty then
        if not anyShown then return "later" end
        return warmed == false and "wait" or "all"
    end
    if open and (roll or 1) < 0.1 then return "slots" end
    if bankShown and warmed ~= false then return "bank" end
    return nil
end

-- Any of the game's bag frames showing (the backpack, a bag of its own, the combined bags).
function B.AnyBagShown()
    if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() then return true end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f and f:IsShown() then return true end
    end
    return false
end

ns:OnLoad(function(saved)
    saved.bags = saved.bags or {}
    if saved.bags.enabled == nil then saved.bags.enabled = true end
    local driver = CreateFrame("Frame")
    -- (26.53.66) In Flow's one line, before what nobody is looking at: the bag is open.
    local turn = ns.turns.Worker(function() return qN >= qNext end, drainSlots, { hand = true, slack = 1 })
    local repaint, reSlots, reBank = { hand = true, cost = 0 }, { cost = 0 }, { cost = 0 }
    ns.perf.SetOnUpdate(driver, function(_, dt)
        -- (0.35.930) Slots still waiting: a few more each frame.
        if qN >= qNext then turn() end
        acc = acc + dt
        if acc < 0.3 then return end
        acc = 0
        -- Repaint when bags open, when something changed, and now and then
        -- while open (item info can arrive late).
        local open = (ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown())
            or (ContainerFrame1 and ContainerFrame1:IsShown())
        if open and not wasOpen then dirty = true end
        wasOpen = open
        local bankShown = B.BankShown()
        local anyShown = open or bankShown or B.AnyBagShown()
        -- (26.53.109) What to use now changed: another step, one you've come to, a skill gained. Asked only while a bag shows.
        if anyShown and B.UseChanged(ns.useNow.Sig()) then dirty = true end
        -- (Only asked while something shows. With the bank's things, whether it's open or not: the
        -- take-out list asks about each of them either way, for Flow Banker's grids.)
        local warmed = true
        if anyShown and D and D.Warmed then warmed = D.Warmed(true) end
        local work = B.TickWork(dirty, open, anyShown, bankShown, math.random(), warmed)
        if work == "wait" then
            acc = 0.3   -- (looked at again next frame: the marks come as soon as all is decided)
        elseif work == "all" then
            dirty = false
            refreshAll(repaint)
        elseif work == "slots" then
            ns.turns.Due(refreshSlots, reSlots)
        elseif work == "later" then
            -- (Flow Banker's grids read B.bankOut while the bank is shut: read again when next asked.)
            B.bankOut, B.bankOutWhy = nil, nil
        elseif work == "bank" then
            -- (The bank's tabs change what its slots hold with no event Flow
            -- hears: while it's open its slots are gone over every time.
            -- Decisions are remembered, so this is cheap.)
            ns.turns.Due(refreshBankSlots, reBank)
        end
    end, function() return (qN >= qNext or acc >= 0.3) and 0 or 0.1 end)   -- (26.53.88: every frame only with something waiting)
end)

for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP",
                      "EQUIPMENT_SETS_CHANGED", "GET_ITEM_INFO_RECEIVED", "BAG_OPEN",
                      "BANKFRAME_OPENED", "PLAYERBANKSLOTS_CHANGED" }) do
    ns:On(ev, function() dirty = true end)
end

function B.MarkDirty() dirty = true end

ns.commands.bags = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then
        ns.db.bags.enabled = (arg == "on")
        dirty = true
        ns:Print("bag icons " .. arg)
    else
        ns:Print("/flow bags on|off. Top left, what Flow will do with it: (o) read or use it now (a step you can do here, or something you can learn), the bank icon (goes into your bank at your next visit), "
            .. "the gold coin (sell), the auctioneer's mark (auction house), DE (disenchant), a red X (nothing uses it: destroy it). "
            .. "With 4 free slots or fewer an amber x beside the coin or the auctioneer's mark: worth 10 silver or less, it could go; the one in a box first. Top right, what it is: a quest item's !, a profession's icon. "
            .. "Bottom: spec icons, green arrow up = better, yellow = better but waiting (hover it), red down = worse, grey dash = same.")
        print(string.format("  the same marks on the bank's slots: %s", B.bankHow and string.format("%d slot(s) found (%s)", B.bankButtons or 0, B.bankHow)
            or "the bank hasn't been open this session"))
        local left = D and D.WarmLeft and D.WarmLeft() or 0
        print(string.format("  verdicts forgotten %d time(s) this session (a bag, gear or skill change), %d of them while Flow was still deciding; %s",
            D and D.gen or 0, D and D.warmAgain or 0,
            left == 0 and "all decided again" or (left < 0 and "deciding again from the next frame" or (left .. " item(s) still to decide, a few each frame"))))
    end
end

-- (0.35.917) Under Ctrl (the part's second line): the numbers a vendor-or-auction verdict went by, with
-- how old the price is: "Vendor 25.2s. Cheapest listing 28s (any suffix, seen 1 day ago). Flow auctions
-- it from about 61s."
function B.PriceTip(tooltip, v)
    local words = type(v) == "table" and v.price and D.PriceWords(v.price, time(), ns.auction and ns.auction.Icons or nil)
    if words then tooltip:AddLine("  " .. words, 0.75, 0.7, 0.55, true) end
    return words
end

-- (0.35.1028) Under Ctrl: the Flow Seller block, what it will do and every reason, the deciding one first
-- (KeepCorner.lua, from the rules' own words).
function B.SellerTip(tooltip, v)
    local KC = ns.keepCorner
    if not (KC and type(v) == "table") then return nil end
    local ok, lines = pcall(KC.Block, v)
    if not ok then return nil end
    for i, text in ipairs(lines) do
        if i == 1 then tooltip:AddLine(text, 1, 0.82, 0) else tooltip:AddLine(text, 0.85, 0.85, 0.85, true) end
    end
    return lines
end

-- Tooltip line for items in your bags: what Flow would do, and why.
local ACTION_COLOR = { equip = "66ff66", keep = "ffd200", sell = "ffbf33", ah = "66ccff", de = "bf80ff" }
ns:Register("itemTip", "disposition", function(tooltip, link)
    if not ns.db.bags.enabled then return end
    local bag, slot, l = D:FindInBags(link)
    if not bag then
        -- Not in your bags, but in your bank (0.35.464): the same line, for what Flow does with it there.
        local bid = tonumber(tostring(link):match("item:(%d+)"))
        local items = ns.db.bank and ns.db.bank.items
        if not (bid and items and (items[bid] or 0) > 0) then return end
        local okV, bv = pcall(D.DecideId, D, bid)
        if not (okV and bv) then return end
        local out, why = B.bankOut, B.bankOutWhy
        if not out then out, why = bankOutSet() end
        bv = B.BankVerdict(bv, out[bid], why and why[bid] or nil)
        tooltip:AddLine(B.TipLine(D.LABEL[bv.action] or bv.action, ACTION_COLOR[bv.action], bv.reason, false), 0.9, 0.9, 0.9, true)
        B.PriceTip(tooltip, bv)
        B.SellerTip(tooltip, bv)
        tooltip:Show()
        return
    end
    local v = D:Decide(bag, slot, l)
    if not v then return end
    local id = tonumber(tostring(l):match("item:(%d+)"))
    local use = ns.useNow.For(id, v)
    local toBank = v.action == "keep" and B.ToBank(id, B.bankSet, use)
    tooltip:AddLine(B.TipLine(D.LABEL[v.action] or v.action, ACTION_COLOR[v.action], v.reason, toBank), 0.9, 0.9, 0.9, true)
    -- (26.53.109) Why it has the (o), in the (o)'s colour.
    local words = ns.useNow.TipWords(use, v.reason)
    if words then
        local c = ns.theme.route
        tooltip:AddLine(words, c[1], c[2], c[3], true)
    end
    B.PriceTip(tooltip, v)
    B.SellerTip(tooltip, v)
    tooltip:Show()
end)

-- Pure: Flow's one line on an item's tooltip (0.35.347: "look at how many
-- Flow tooltips there are, we need to consolidate those"). It was three:
-- which quest it's for, what Flow does with it and every reason, and that it
-- goes to the bank. Now one: what Flow does, where it goes, the reason that
-- matters.
--   Flow: Keep, to your bank at the next visit: for your quest: The Power to Destroy...
function B.TipLine(label, color, reason, toBank)
    local short = D.ShortReason(reason)
    return string.format("Flow: |cff%s%s|r%s%s", color or "ffffff", tostring(label),
        toBank and ", to your bank at the next visit" or "", short ~= "" and (": " .. short) or "")
end
