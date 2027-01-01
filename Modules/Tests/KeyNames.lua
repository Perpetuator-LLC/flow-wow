-- Flow - Tests/KeyNames.lua: a key has one name everywhere, short or in full (Modules/KeyNames.lua, 26.53.246).
local _, ns = ...
local K = ns.keyNames

ns:Register("test", "key names: short, with what's held, for the mouse and the keyboard", function(t)
    local say = function(k) return ({ ["`"] = "`", F = "F", BUTTON5 = "Mouse Button 5", F12 = "F12" })[k] end
    for n = 3, 10 do
        t:eq(K.Short("BUTTON" .. n, say), "MB" .. n, "mouse button " .. n)
        t:eq(K.Full("BUTTON" .. n), string.format("Mouse button %d (MB%d)", n, n), "in a tooltip: it says it's the mouse's")
        t:eq(K.Full("SHIFT-BUTTON" .. n), string.format("Shift + mouse button %d (S-MB%d)", n, n), "with Shift, in full")
    end
    for held, short in pairs({ SHIFT = "S-", CTRL = "C-", ALT = "A-", ["ALT-CTRL-SHIFT"] = "A-C-S-" }) do
        t:eq(K.Short(held .. "-BUTTON4", say), short .. "MB4", held .. " and the mouse")
        t:eq(K.Short(held .. "-F", say), short .. "F", held .. " and a key")
    end
    t:eq(K.Short("`", say), "`", "short keys stay")
    t:eq(K.Short("ALT-CTRL-NUMPAD3", say), "A-C-N3", "the num pad")
    t:eq(K.Short("SPACE", say), "Spc", "Spacebar -> Spc")
    t:eq(K.Short("F12", say), "F12", "F12 stays")
    t:eq(K.Short("CTRL--", say), "C--", "the minus key")
    t:eq(K.Full("CTRL-SHIFT-E"), "Ctrl + Shift + E", "a key in full")
    t:eq((K.Words("ALT-BUTTON5")), "Alt + mouse button 5", "within a sentence")
    t:eq(K.Full("MOUSEWHEELUP"), "Mouse wheel up (WhUp)", "the wheel")
    for _, none in ipairs({ false, "" }) do
        t:eq(K.Short(none) .. K.Full(none) .. K.Words(none), "", "no key: nothing")
    end
    t:eq(K.ShortOf({ "Q", "BUTTON5" }), "Q / MB5", "two keys")
    t:eq(K.FullOf({ "Q", "BUTTON5" }), "Q / Mouse button 5 (MB5)", "two in full")
    t:eq(K.ShortOf(nil), "", "none of them")
end)

ns:Register("test", "key names: Flow Look on Flow Top Bar says MB5, its tooltip the whole name", function(t)
    local L, def = ns.look, ns:Get("infoBarItem", "look")
    local v = { looking = true, who = { "Hatefury Shadowstalker" }, key = "BUTTON5" }
    t:eq(L.BarText(v), "Hatefury Shadowstalker · MB5", "on the bar")
    t:eq(def.extra(v)[1], "Key: Mouse button 5 (MB5)", "in its tooltip")
    t:eq(L.BarText({ looking = true, who = { "A", "B" }, key = "SHIFT-BUTTON4" }), "A +1 · S-MB4", "with Shift")
    t:eq(L.BarText({ looking = false, key = "BUTTON5" }), "Off", "looking for nothing")
end)

ns:Register("test", "key names: a button's tooltip says the whole name once, the presses under it the short one", function(t)
    local rows = ns.buttonTip.Rows(1, { key = "MB5", keyFull = "Mouse button 5 (MB5)", step = { spell = "Wrath", kind = "damage" },
        presses = { shift = { spell = "Rejuvenation", unit = "player" } } }, true)
    local all = {}
    for _, r in ipairs(rows) do all[#all + 1] = r[1] end
    all = table.concat(all, "\n")
    t:ok(all:find("Button 1 · Mouse button 5 (MB5)", 1, true), "its head: " .. all)
    t:ok(all:find("Shift + MB5: ", 1, true), "a press")
    t:eq(select(2, all:gsub("Mouse button 5", "")), 1, "the whole name once")
end)
