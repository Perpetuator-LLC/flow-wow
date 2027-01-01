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
--     4. the gear sets it's in: each one's picture, side by side as the professions (26.53.229: "if it is selected, up in the
--        top right corner I should see balance and restoration. All the icons that piece of gear is used for"), in the order of
--        your "Keep set for" ticks; then the icon of each other spec you keep that it's better for. A spec you've unticked
--        has neither.
--     5. better for a spec (an upgrade later, another spec you keep): each such spec's icon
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

-- Pure: the specs a verdict says it's better for, without those whose set it's in. In the order of your ticks.
function KC.Better(v, sets)
    local has, out = {}, {}
    for _, s in ipairs(sets or {}) do for _, r in ipairs(s.roles or {}) do has[r] = true end end
    for _, w in ipairs(type(v) == "table" and type(v.whys) == "table" and v.whys or {}) do
        if w.action ~= "sell" and KC.RULE_KIND[w.rule] == "spec" then
            for _, r in ipairs(w.roles and #w.roles > 0 and w.roles or { w.role }) do
                if not has[r] then has[r] = true; out[#out + 1] = r end
            end
        end
    end
    return out
end
-- One picture's key: the game's sets give a number, Flow's own a path.
local keys = {}
local function picture(m)
    if type(m) == "table" then return tostring(m.atlas or m.file) end
    if not keys[m] then keys[m] = tostring(ns.setRecipes.GameIcon(m)):lower() end
    return keys[m]
end
-- Pure: the one reason the top-right corner shows.
--   v: D:Decide's verdict (action, icon, icons, whys = { { rule, reason, icon, icons, role, roles } }, boe)
--   sets: the gear sets it's in that count (SetMarks: { { name, icon, roles } }); roleIcon: role -> icon path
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
    local better = {}
    for _, r in ipairs(KC.Better(v, sets)) do better[#better + 1] = roleIcon and roleIcon(r) or nil end
    for _, w in ipairs(type(v.whys) == "table" and v.whys or {}) do
        local kind = KC.RULE_KIND[w.rule]
        if kind == "spec" then offer("spec", better, w.reason)
        elseif w.role and kind == nil then
            local path = w.role and roleIcon and roleIcon(w.role)
            offer("spec", path and { path } or {}, w.reason)
        elseif kind ~= "set" then
            local icons = (type(w.icons) == "table" and #w.icons > 0) and w.icons or (w.icon and { w.icon } or {})
            offer(kind or "other", icons, w.reason)
        end
    end
    if type(sets) == "table" and #sets > 0 then
        local icons = {}
        for _, s in ipairs(sets) do icons[#icons + 1] = ns.setMarks.IconOf(s) end
        for _, path in ipairs(better) do icons[#icons + 1] = path end
        offer("set", icons, "gear set")
    end
    if not best and v.icon then best = { kind = "other", icons = { v.icon }, reason = v.reason } end
    if not best then return nil end
    -- The same picture once only (a profession's material for two of its own recipes...).
    local seen, one = {}, {}
    for _, m in ipairs(best.icons) do
        local k = picture(m)
        if not seen[k] then seen[k] = true; one[#one + 1] = m end
    end
    best.icons = one
    -- A set or a spec draws its own picture (trimmed); everything else is the "what" mark's.
    if best.kind ~= "set" and best.kind ~= "spec" and best.kind ~= "boe" then best.mark = "what" else best.mark = best.kind end
    return best
end

-- The pick for a painted slot (cached on the ctx: every mark of the corner asks; and kept for the verdict, which stays the
-- same one from paint to paint until something about your bags changes).
local picks = setmetatable({}, { __mode = "k" })   -- { [verdict] = { pick, and what it was picked from } }
local function iconOf(r) return ns:RoleIconPath(r) end
function KC.ForCtx(ctx)
    if type(ctx) ~= "table" then return nil end
    if ctx.keepPick == nil then
        local v = ctx.v
        if type(v) ~= "table" then return nil end
        local sets = ctx.id and v.action == "keep" and ns.setMarks.For(ctx.id) or nil
        local was = picks[v]
        if not (was and was.sets == sets and was.action == v.action and was.whys == v.whys and was.icon == v.icon and was.boe == v.boe) then
            was = { sets = sets, action = v.action, whys = v.whys, icon = v.icon, boe = v.boe, pick = KC.Pick(v, sets, iconOf) or false }
            picks[v] = was
        end
        ctx.keepPick = was.pick
    end
    return ctx.keepPick or nil
end
function KC.Wants(ctx, mark)
    local p = KC.ForCtx(ctx)
    return p ~= nil and p.mark == mark
end

-- The spec's picture in the corner.
ns:Register("bagMark", "spec", { group = "kind", order = 12, x = 2, y = 2,
    build = function(m) return ns.bagIcons.KindRow(m, true) end,
    wants = function(ctx) return KC.Wants(ctx, "spec") end,
    paint = function(f, ctx)
        local p = KC.ForCtx(ctx)
        ns.bagIcons.PaintKind(f, p and p.icons or {})
    end })
-- What Flow does with a thing of yours, by its link: in your bags, else in your bank. nil: neither, or not read.
function KC.VerdictOf(link)
    local bag, slot, l = D:FindInBags(link)
    if bag then return D:Decide(bag, slot, l) end
    local id = tonumber(tostring(link):match("item:(%d+)"))
    local bank = ns.db.bank and ns.db.bank.items
    return id and bank and (bank[id] or 0) > 0 and D:DecideId(id) or nil
end

-------------------------------------------------------------------------------
-- The Flow Seller block (the tooltip's Ctrl view)
-------------------------------------------------------------------------------

KC.DOING = { sell = "sell at a vendor", ah = "list at the auction house", keep = "keep", de = "disenchant", equip = "put it on" }
KC.DONE = { sell = "Sold", ah = "Listed", keep = "Kept", de = "Disenchanted", equip = "Worn" }
KC.DIFF = ns.heldMats.COLOUR   -- the colour words (26.51.37: one table, HeldMats')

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
