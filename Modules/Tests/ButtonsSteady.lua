-- Self-tests for the buttons the player can count on (0.35.875 on): every small icon casts its press on a
-- click (a heal on you), a heal button's key heals in a form, the buttons stay up after a fight while you
-- heal, the presses keep their spells, and each press can be given a spell in Flow Buttons.
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back. No game
-- function is stood in for (CLAUDE.md: it would taint the Flow key); no secure button is clicked (a click
-- from add-on code would be a blocked action): what a click would cast is read from its attributes.
--
-- The report (a level 33 feral druid, 2026-12-10): "after a fight the buttons disappear, even while I'm
-- healing myself"; "spells move between buttons"; "clicking one of the smaller buttons to heal didn't cast
-- on me"; "edit buttons shows all the options, but I can't assign what each button holds"; and R and F
-- showed a "?" in Cat Form fights.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end
local _ = with

-------------------------------------------------------------------------------
-- 0.35.875: a click on any small icon casts its press, a heal on a friendly target else you
-------------------------------------------------------------------------------
ns:Register("test", "click: a small icon's click unit is one the game knows (a heal: your friendly target, else you)", function(t)
    t:eq(ns.ClickUnit("auto", true), nil, "auto: the game's own choice (a friendly target, else you)")
    t:eq(ns.ClickUnit("auto", false), "player", "auto with the game not putting heals on you: you")
    t:eq(ns.ClickUnit("mouseover", true), nil, "hover: the mouse is on the icon, so the game's own choice")
    t:eq(ns.ClickUnit("mouseover", false), "player", "hover, the game not putting heals on you: you")
    t:eq(ns.ClickUnit("target", true), "target", "an attack stays on your target")
    t:eq(ns.ClickUnit("player", true), "player", "you stays you")
    local X = ns.extraButtons
    local a = X.PressAttrs({ spell = "Regrowth", kind = "heal", unit = "auto" }, true)
    t:ok(a.type == "spell" and a.spell == "Regrowth" and a.unit == false and a.item == false, "a heal's icon: casts it, no unit (the game picks)")
    a = X.PressAttrs({ spell = "Regrowth", kind = "heal", unit = "mouseover" }, true)
    t:ok(a.unit == false, "a hover heal's icon: never on whoever the mouse is over (that's the icon)")
    a = X.PressAttrs({ spell = "Rake", kind = "damage", unit = "target" }, true)
    t:ok(a.type == "spell" and a.unit == "target", "an attack's icon: on your target")
    a = X.PressAttrs({ item = "item:2290", kind = "buff" }, true)
    t:ok(a.type == "item" and a.item == "item:2290" and a.unit == false and a.spell == false, "an item's icon: uses the item")
    a = X.PressAttrs(nil, true)
    t:ok(a.type == false and a.spell == false and a.unit == false, "nothing on the press: every attribute cleared")
end)

ns:Register("test", "click: every button's small icons are secure buttons set to cast what their press casts", function(t)
    local X = ns.extraButtons
    local any = false
    for b, btn in pairs(X._Buttons()) do
        for i, p in ipairs(btn.presses or {}) do
            t:ok(p:GetObjectType() == "Button" and p.GetAttribute ~= nil, "button " .. b .. " icon " .. i .. ": a button, not a picture")
            t:eq(p:GetAttribute("*type2"), "macro", "button " .. b .. " icon " .. i .. ": a right-click casts nothing")
            local s = btn.flowSteps and btn.flowSteps[i + 1]
            if s and btn.flowText then
                any = true
                local want = X.PressAttrs(s)
                t:eq(p:GetAttribute("type"), want.type or nil, "button " .. b .. " icon " .. i .. ": its click casts its press's kind")
                t:eq(p:GetAttribute(s.spell and "spell" or "item"), s.spell or s.item, "button " .. b .. " icon " .. i .. ": the press's own spell or item")
            end
            local u = p:GetAttribute("unit")
            t:ok(u ~= "auto" and u ~= "mouseover", "button " .. b .. " icon " .. i .. ": never a unit a click can't mean (" .. tostring(u) .. ")")
        end
    end
    -- Button 1's (ClickSlots.lua) and button 2's (CareKeys.lua) small icons: the same rule.
    for slot, sb in pairs(ns.clickSlots and ns.clickSlots.buttons or {}) do
        local u = sb:GetAttribute("unit")
        t:ok(u ~= "auto" and u ~= "mouseover", "button 1's " .. slot .. " icon: a unit a click can mean (" .. tostring(u) .. ")")
    end
    for slot, ic in pairs(ns.careKeys and ns.careKeys._icons or {}) do
        local u = ic:GetAttribute("unit")
        t:ok(u ~= "auto" and u ~= "mouseover", "button 2's " .. slot .. " icon: a unit a click can mean (" .. tostring(u) .. ")")
    end
    if not any then t:ok(true, "(no press set on buttons 3 and 4 now: only the frames checked)") end
    -- The tooltip says a click casts it.
    local btn = X._Buttons()[3] or X._Buttons()[4]
    if btn and btn.presses and btn.presses[1] then
        local ok = pcall(X.PressTip, btn.presses[1], { spell = "Regrowth", kind = "heal" }, 1, 3)
        GameTooltip:Hide()
        local said = false
        for _, l in ipairs(X.lastTip or {}) do if l:find("Click: cast it", 1, true) then said = true end end
        t:ok(ok and said, "pointing at a small icon says a click casts it")
    end
end)
