-------------------------------------------------------------------------------
-- Flow - Items/KeepCorner.lua (0.35.1028)
-- One corner for why Flow keeps a thing, and the tooltip's Flow Seller block.
--
-- "Flow isn't selling my Apothecary Gloves. It has a resto icon in the top left and the herbalism icon
-- top right, so it's conflicted ... Any gear we're keeping should show the reason in the top right ...
-- Don't show it in the top left." The gloves were in the Restoration gear set (its picture top left,
-- SetMarks.lua) and gave +5 Herbalism (its icon top right). Now:
--   top left: only what Flow will do (your step's mark, the bank, the coin, the auction house, X, DE);
--   top right: ONE icon, the strongest reason it's kept, by KC.ORDER:
--     1. a profession's tool or gear (Fishing Pole, Skinning Knife, +5 Herbalism gloves): its profession
--     2. a profession's material: that profession (or up to three, side by side, as before)
--     3. a quest's item: the quest mark
--     4. a gear set it's in: the set's picture
--     5. better for a spec (an upgrade later, another spec you keep): that spec's icon
--     6. anything else kept with an icon of its own (food, a potion, a goal)
--     7. a bind-on-equip piece to list: the green BoE
--   A thing for a profession is kept for that whatever set it's in; a set says more than "better for".
--   The spec badge along the bottom (arrows: better / worse than each spec wears) stays: it's the
--   numbers, not the reason. No item shows the same icon twice.
--
-- "When I hold Ctrl it should say 'too low for your level' or similar: explain why the thing got vendored
-- instead of kept." The tooltip's Ctrl view gets "Flow Seller: sell at a vendor" and every rule's reason,
-- the deciding one first (D.AllReasons: the rules' own words), and for a thing you make, whether making
-- more still gives skill.
-------------------------------------------------------------------------------

local _, ns = ...
local KC = {}
ns.keepCorner = KC
local D = ns.disposition

KC.ORDER = { tool = 1, material = 2, quest = 3, set = 4, spec = 5, other = 6, boe = 7 }
-- Which kind of reason each rule gives (rules not named: "other" when it has an icon).
KC.RULE_KIND = {
    professionTool = "tool", professionGear = "tool",
    professionMaterial = "material", ownClassReagent = "material",
    quest = "quest", questNeeds = "quest", leftover = "quest",
    inSet = "set", deletedSet = "set",
    laterOrOtherRole = "spec", needsTraining = "spec",
}

-- Pure: the one reason the top-right corner shows.
--   v: D:Decide's verdict (action, icon, icons, whys = { { rule, reason, icon, icons, role } }, boe)
--   sets: the gear sets it's in (SetMarks: { { name, icon } }); roleIcon: role -> icon path
-- -> { kind, icons = { mark... }, reason } or nil (nothing there).
function KC.Pick(v, sets, roleIcon)
    if type(v) ~= "table" then return nil end
    -- (0.35.1050: with its mark; it returned without one, so the corner drew no BoE mark.)
    if v.action == "ah" and v.boe == true then return { kind = "boe", mark = "boe", icons = {}, reason = v.reason } end
    if v.action ~= "keep" then
        -- Sold or listed: the old "what it is" icon, when its rule gave one (a profession's spare material).
        if v.icon then return { kind = "icon", icons = (type(v.icons) == "table" and #v.icons > 0) and v.icons or { v.icon }, reason = v.reason } end
        return nil
    end
    local best, bestRank
    local function offer(kind, icons, reason)
        local rank = KC.ORDER[kind] or 99
        if #icons > 0 and (not bestRank or rank < bestRank) then best, bestRank = { kind = kind, icons = icons, reason = reason }, rank end
    end
    for _, w in ipairs(type(v.whys) == "table" and v.whys or {}) do
        local kind = KC.RULE_KIND[w.rule]
        if kind == "spec" or (w.role and kind == nil) then
            local path = w.role and roleIcon and roleIcon(w.role)
            offer("spec", path and { path } or {}, w.reason)
        elseif kind ~= "set" then
            local icons = (type(w.icons) == "table" and #w.icons > 0) and w.icons or (w.icon and { w.icon } or {})
            offer(kind or "other", icons, w.reason)
        end
    end
    if type(sets) == "table" and #sets > 0 then
        offer("set", { sets[1].icon or (ns.setMarks and ns.setMarks.FALLBACK) or "Interface\\Icons\\INV_Chest_Chain_04" }, "gear set")
    end
    if not best and v.icon then best = { kind = "other", icons = { v.icon }, reason = v.reason } end
    if not best then return nil end
    -- The same picture once only (a profession's material for two of its own recipes...).
    local seen, one = {}, {}
    for _, m in ipairs(best.icons) do
        local k = type(m) == "table" and tostring(m.atlas or m.file) or tostring(m)
        if not seen[k] then seen[k] = true; one[#one + 1] = m end
    end
    best.icons = one
    -- A set or a spec draws its own picture (trimmed); everything else is the "what" mark's.
    if best.kind ~= "set" and best.kind ~= "spec" and best.kind ~= "boe" then best.mark = "what" else best.mark = best.kind end
    return best
end

-- The pick for a painted slot (cached on the ctx: every mark of the corner asks).
function KC.ForCtx(ctx)
    if type(ctx) ~= "table" then return nil end
    if ctx.keepPick == nil then
        local SM = ns.setMarks
        local sets = (SM and ctx.id and ctx.v and ctx.v.action == "keep") and SM.For(ctx.id) or {}
        ctx.keepPick = KC.Pick(ctx.v, sets, function(r) return ns:RoleIconPath(r) end) or false
    end
    return ctx.keepPick or nil
end
function KC.Wants(ctx, mark)
    local p = KC.ForCtx(ctx)
    return p ~= nil and p.mark == mark
end

-- The spec's picture in the corner.
ns:Register("bagMark", "spec", { group = "kind", order = 12, x = 2, y = 2,
    build = function(m)
        local t = m:CreateTexture(nil, "OVERLAY")
        t:SetSize(14, 14)
        t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        return t
    end,
    wants = function(ctx) return KC.Wants(ctx, "spec") end,
    paint = function(t, ctx)
        local p = KC.ForCtx(ctx)
        t:SetTexture(p and p.icons[1])
    end })

-------------------------------------------------------------------------------
-- The Flow Seller block (the tooltip's Ctrl view)
-------------------------------------------------------------------------------

KC.DOING = { sell = "sell at a vendor", ah = "list at the auction house", keep = "keep", de = "disenchant", equip = "put it on" }
KC.DONE = { sell = "Sold", ah = "Listed", keep = "Kept", de = "Disenchanted", equip = "Worn" }
KC.DIFF = { optimal = "orange", medium = "yellow", easy = "green", trivial = "grey" }

-- Pure: the profession recipe of yours that makes this item: prof, recipe name, its colour ("trivial"...).
--   crafting: ns.db.crafting ({ [prof] = { recipes = { [name] = { item, diff } } } })
function KC.MadeBy(id, crafting)
    if not id or type(crafting) ~= "table" then return nil end
    for prof, d in pairs(crafting) do
        if type(d) == "table" and type(d.recipes) == "table" then
            for name, r in pairs(d.recipes) do
                if type(r) == "table" and tonumber(r.item) == id then return prof, name, r.diff end
            end
        end
    end
    return nil
end

-- Pure: the words for a thing you make. -> text or nil
function KC.MadeText(prof, recipe, diff, action)
    if not prof then return nil end
    local colour = KC.DIFF[diff or ""]
    local skill
    if diff == "trivial" then skill = "grey for your skill now: making more gives no skill-up"
    elseif colour then skill = colour .. " for your skill: making more still gives skill-ups"
    else skill = "its colour at your skill isn't known yet" end
    local fate = (action == "sell" or action == "ah") and "; this one is spare, so it goes" or ""
    return string.format("Made with your %s (%s): %s%s", prof, tostring(recipe), skill, fate)
end

-- Pure: the block's lines. v: the verdict (action, reason, reasons); all: D.AllReasons (every rule that
-- answered, in order); made: KC.MadeText's line or nil. -> { text... }
-- The deciding reason first ("Sold: ..."), then what else would keep it ("Would keep: ...", overruled) or
-- the other reasons it's kept ("Also: ...").
function KC.SellerLines(v, all, made)
    if type(v) ~= "table" then return {} end
    local out = { "Flow Seller: " .. (KC.DOING[v.action] or tostring(v.action)) }
    local first = (type(v.whys) == "table" and v.whys[1] and v.whys[1].reason) or (v.reasons and v.reasons[1]) or v.reason
    out[#out + 1] = string.format("  %s: %s", KC.DONE[v.action] or "Decided", tostring(first or "no rule matched"))
    local said = { [first or ""] = true }
    for _, r in ipairs(type(v.reasons) == "table" and v.reasons or {}) do
        if not said[r] then said[r] = true; out[#out + 1] = "  Also: " .. r end
    end
    for _, a in ipairs(all or {}) do
        if a.reason and not said[a.reason] then
            said[a.reason] = true
            if a.action == "keep" and v.action ~= "keep" then
                out[#out + 1] = "  Would keep, overruled: " .. a.reason
            elseif a.action ~= "keep" and a.action ~= v.action and v.action == "keep" then
                out[#out + 1] = string.format("  Would %s, but kept: %s", KC.DOING[a.action] or tostring(a.action), a.reason)
            end
        end
    end
    if made then out[#out + 1] = "  " .. made end
    return out
end

-- The block for a verdict (game data read here; the words are the pure functions').
function KC.Block(v)
    if type(v) ~= "table" then return {} end
    local item = v.item
    local okA, all = pcall(D.AllReasons, item)
    local id = item and item.id
    local made
    if id then
        local prof, recipe, diff = KC.MadeBy(id, ns.db and ns.db.crafting)
        made = KC.MadeText(prof, recipe, diff, v.action)
    end
    return KC.SellerLines(v, okA and all or {}, made)
end
