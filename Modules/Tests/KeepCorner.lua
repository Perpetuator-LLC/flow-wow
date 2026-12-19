-- Self-tests for 0.35.1028: one corner for why it's kept, the Flow Seller block, outgrown food named.
local _, ns = ...

local HERB, FISH, SKIN = "Interface\\Icons\\Trade_Herbalism", "Interface\\Icons\\Trade_Fishing", "Interface\\Icons\\INV_Misc_Pelt_Wolf_01"
local RESTO, SET = "Interface\\Icons\\Spell_Nature_HealingTouch", "Interface\\Icons\\INV_Chest_Chain_04"
local function roleIcon(r) return "role:" .. tostring(r) end

ns:Register("test", "bags: the top-right corner shows the one strongest reason it's kept", function(t)
    local KC = ns.keepCorner
    -- Apothecary Gloves: in the Restoration set and +5 Herbalism. Herbalism is why.
    local gloves = { action = "keep", whys = {
        { rule = "inSet", reason = "in your Restoration set" },
        { rule = "laterOrOtherRole", reason = "better for Restoration", role = "heal" },
        { rule = "professionGear", reason = "+5 Herbalism: put it on to gather", icon = HERB } } }
    local p = KC.Pick(gloves, { { name = "Restoration", icon = RESTO } }, roleIcon)
    t:ok(p and p.kind == "tool" and #p.icons == 1 and p.icons[1] == HERB and p.mark == "what", "gloves: Herbalism only, not the set or the spec")
    -- A fishing pole in a Fishing set with the same picture: once.
    p = KC.Pick({ action = "keep", whys = { { rule = "professionTool", reason = "tool for Fishing", icon = FISH } } },
        { { name = "Fishing", icon = FISH } }, roleIcon)
    t:ok(p and p.kind == "tool" and #p.icons == 1 and p.icons[1] == FISH, "fishing pole: Fishing, once")
    p = KC.Pick({ action = "keep", whys = { { rule = "professionTool", reason = "tool for Skinning", icon = SKIN } } }, {}, roleIcon)
    t:ok(p and p.icons[1] == SKIN and p.mark == "what", "skinning knife: Skinning")
    -- A spec's upgrade: that spec's icon, in its own mark.
    p = KC.Pick({ action = "keep", whys = { { rule = "laterOrOtherRole", reason = "better for Restoration", role = "heal" } } }, {}, roleIcon)
    t:ok(p and p.kind == "spec" and p.mark == "spec" and p.icons[1] == "role:heal", "an upgrade for a spec: that spec's icon")
    -- A set piece: the set's picture, before "better for".
    p = KC.Pick({ action = "keep", whys = { { rule = "inSet", reason = "in your Feral set" },
        { rule = "laterOrOtherRole", reason = "better for Feral", role = "tank" } } }, { { name = "Feral", icon = SET } }, roleIcon)
    t:ok(p and p.kind == "set" and p.mark == "set" and p.icons[1] == SET, "a set piece: the set's picture")
    -- A quest item before a set; the BoE to list; a sold thing with no icon.
    p = KC.Pick({ action = "keep", whys = { { rule = "quest", reason = "quest item", icon = "Q" } } }, { { name = "X", icon = SET } }, roleIcon)
    t:eq(p and p.kind, "quest", "a quest's item comes before a set")
    p = KC.Pick({ action = "ah", boe = true, reason = "list it" }, {}, roleIcon)
    t:ok(p and p.kind == "boe" and p.mark == "boe", "a BoE to list: the BoE mark")
    t:eq(KC.Pick({ action = "sell", reason = "junk" }, {}, roleIcon), nil, "junk: nothing top right")
    t:ok(KC.ORDER.tool < KC.ORDER.material and KC.ORDER.material < KC.ORDER.quest and KC.ORDER.quest < KC.ORDER.set
        and KC.ORDER.set < KC.ORDER.spec and KC.ORDER.spec < KC.ORDER.boe, "the order: profession, material, quest, set, spec, BoE")
    -- The top-left corner holds only what Flow does.
    local B = ns.bagIcons
    for _, m in ipairs(B.MarkList()) do
        if m.key == "set" or m.key == "boe" or m.key == "spec" or m.key == "what" then t:eq(m.group, "kind", m.key .. ": top right") end
    end
    local pick = B.PickMarks(B.MarkList(), { v = gloves })
    t:ok(pick.action == nil and pick.kind == "what", "the gloves on a slot: nothing top left, Herbalism's mark top right")
    pick = B.PickMarks(B.MarkList(), { v = { action = "keep", whys = { { rule = "laterOrOtherRole", reason = "r", role = "heal" } } } })
    t:eq(pick.kind, "spec", "a spec's upgrade on a slot: the spec mark top right")
    -- The spec mark builds and paints.
    local def = ns:Get("bagMark", "spec")
    local holder = CreateFrame("Frame", nil, UIParent)
    local okB, tex = pcall(def.build, holder)
    t:ok(okB and tex and pcall(def.paint, tex, { v = { action = "keep", whys = { { rule = "laterOrOtherRole", reason = "r", role = "heal" } } } }),
        "the spec mark builds and paints")
    holder:Hide()
end)

ns:Register("test", "bags: outgrown food names the better one and never sells what heals more", function(t)
    local D = ns.disposition
    local quail = { id = 1, level = 35, count = 12, restore = 874 }
    t:ok(D.Outgrown(25, 552, quail), "level 25 food beside 12 of a level 35 one that heals more: outgrown")
    t:ok(not D.Outgrown(25, 900, quail), "it heals more than the better-levelled one: still the best you have, kept")
    t:ok(not D.Outgrown(32, 552, quail), "less than a tier below: kept")
    t:ok(not D.Outgrown(25, 552, nil), "no better food carried: kept")
    local text = D.OutgrownFoodText("food", 25, quail, "Roasted Quail")
    t:ok(text:find("Roasted Quail", 1, true) and text:find("level 25", 1, true) and text:find("874", 1, true), "the reason names it: " .. text)
    local best = D.BestCarried({ { level = 25, count = 20 }, { level = 35, count = 9 }, { level = 30, count = 10 }, { level = 45, count = 30 } }, 35)
    t:eq(best and best.level, 30, "the best carried: 10 or more, at your level")
end)

ns:Register("test", "bags: the Ctrl view's Flow Seller block says what and why, deciding reason first", function(t)
    local KC = ns.keepCorner
    local sold = { action = "sell", reason = "outgrown: food for level 25; you carry 12 Roasted Quail (level 35)" }
    local all = { { rule = "outgrownConsumable", action = "sell", reason = sold.reason },
                  { rule = "consumablePurpose", action = "keep", reason = "food: eat it to heal between fights" } }
    local lines = KC.SellerLines(sold, all, KC.MadeText("Cooking", "Goblin Deviled Clams", "trivial", "sell"))
    t:eq(lines[1], "Flow Seller: sell at a vendor", "the heading says what it will do")
    t:ok(lines[2]:find("^  Sold: outgrown") ~= nil, "the deciding reason first: " .. tostring(lines[2]))
    t:ok(lines[3] and lines[3]:find("Would keep, overruled: food", 1, true) ~= nil, "what would have kept it, overruled")
    t:ok(lines[4] and lines[4]:find("no skill%-up") ~= nil and lines[4]:find("Cooking", 1, true) ~= nil, "made for Cooking: grey, no skill-up")
    local kept = { action = "keep", reasons = { "+5 Herbalism", "in your Restoration set" },
                   whys = { { rule = "professionGear", reason = "+5 Herbalism" }, { rule = "inSet", reason = "in your Restoration set" } } }
    lines = KC.SellerLines(kept, {}, nil)
    t:ok(lines[1] == "Flow Seller: keep" and lines[2] == "  Kept: +5 Herbalism" and lines[3] == "  Also: in your Restoration set", "kept: every reason, in order")
    t:ok(KC.MadeText("Cooking", "X", "medium", "keep"):find("still gives skill", 1, true) ~= nil, "a yellow recipe still gives skill")
    t:eq(KC.MadeText(nil), nil, "not made by you: no line")
    local p, r, d = KC.MadeBy(5527, { Cooking = { recipes = { ["Goblin Deviled Clams"] = { item = 5527, diff = "trivial" } } } })
    t:ok(p == "Cooking" and r == "Goblin Deviled Clams" and d == "trivial", "the recipe that makes it is found by its item")
    -- On a tooltip: the block's lines are added (a stand-in tooltip).
    local got = {}
    local tip = { AddLine = function(_, text) got[#got + 1] = text end }
    local out = ns.bagIcons.SellerTip(tip, sold)
    t:ok(out and got[1] == "Flow Seller: sell at a vendor" and #got >= 2, "the tooltip gets the block")
end)

ns:Register("test", "bags: a food sold with a Well Fed buff says the buff doesn't keep it", function(t)
    local D = ns.disposition
    t:eq(D.FedWords({ Stamina = 6, Spirit = 6 }), "+6 Spirit, +6 Stamina", "the buff in words")
    t:eq(D.FedWords({ mp5 = 3 }), "+3 mana every 5 sec", "mana every 5 seconds")
    t:eq(D.FedWords({}), nil, "nothing read: no words")
    t:eq(D.FedNote(false, { Stamina = 6 }), "", "no buff: nothing added")
    local note = D.FedNote(true, { Stamina = 4, Spirit = 4 })
    t:ok(note:find("Well Fed buff (+4 Spirit, +4 Stamina) doesn't keep it", 1, true) ~= nil, "with a buff: said, with its numbers: " .. note)
    t:ok(D.FedNote(true, {}):find("its Well Fed buff doesn't keep it", 1, true) ~= nil, "numbers not read: still said")
    local BI = ns.buffItems
    local lines = { "Use: Restores 552 health over 21 sec. If you spend at least 10 seconds eating you will become well fed and gain 6 Stamina and Spirit for 15 min." }
    t:eq(D.FedNote(BI.IsBuffFood(lines), BI.WellFedGain(lines)), "; its Well Fed buff (+6 Spirit, +6 Stamina) doesn't keep it on its own", "read from a tooltip's words")
    t:eq(D.FedNoteOf(nil), "", "no link: nothing")
end)
