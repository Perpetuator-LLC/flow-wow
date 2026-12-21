-- Self-tests for Flow edit mode (Modules/EditMode.lua).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.

local _, ns = ...

local with = ns.tests.With

-- Three made-up features, each a plain on/off, for the steps below.
local function fakes(state)
    local list = {}
    for _, id in ipairs({ "a", "b", "c" }) do
        list[#list + 1] = { id = "Test: " .. id, label = id, place = "On your screen",
            get = function() return state[id] end,
            set = function(on) state[id] = on end }
    end
    return list
end

-- Run fn with edit mode's saved state, Print, Draw, the timer and the fight check stubbed; all put back after.
local function sandbox(fight, fn)
    -- (0.35.716) Not while you have edit mode open: its list and boxes are yours then.
    if ns.editMode.active then return end
    local E = ns.editMode
    local wasSaved, wasActive = ns.db.editMode, E.active
    ns.db.editMode = nil
    E.active = false
    local ok, err = pcall(function()
        with(ns.editMode, "InFight", function() return fight.on end, function()
            with(ns, "Print", function() end, function()
                with(E, "Draw", nil, function() with(E, "Later", function() end, fn) end)
            end)
        end)
    end)
    ns.db.editMode, E.active = wasSaved, wasActive
    if not ok then error(err, 0) end
end

-- "an option to turn everything on temporarily, see what's available to you and say leave this on or turn off
-- these things that are on, instead of having to go through checkbox by checkbox"
ns:Register("test", "edit mode: what counts as something you see, and where it's listed", function(t)
    local E = ns.editMode
    local get, set = function() return true end, function() end
    t:eq(E.Place({ group = "screen", label = "x", get = get, set = set, editMode = true }), "On your screen", "opted in: on your screen")
    t:eq(E.Place({ group = "key", window = "buttons", label = "x", get = get, set = set, editMode = true }), "Flow buttons", "a buttons tick that opts in: Flow buttons")
    t:eq(E.Place({ window = { "tracker", "arrow" }, label = "x", get = get, set = set, editMode = true }), "Flow Tracker", "a list of windows: the first known one")
    t:eq(E.Place({ group = "key", frame = "FlowX", label = "x", get = get, set = set }), "On your screen", "a frame named: on your screen")
    t:eq(E.Place({ group = "screen", label = "x", get = get, set = set }), nil, "a screen tick that doesn't opt in: not here")
    t:eq(E.Place({ group = "key", window = "buttons", label = "x", get = get, set = set }), nil, "a behaviour tick on the buttons: not here")
    t:eq(E.Place({ group = "route", label = "x", get = get, set = set }), nil, "a route choice: not here")
    t:eq(E.Place({ group = "screen", label = "x", editMode = true }), nil, "no get and set: nothing to turn")

    local hid = false
    local windows = { { key = "tracker", name = "Flow Tracker", order = 2,
        hidden = function() return hid end, show = function() hid = false end, hide = function() hid = true end } }
    local defs = {
        { group = "route", label = "Skip dungeons", get = get, set = set },
        { group = "screen", label = "Zone notice", get = get, set = set, editMode = true },
        { group = "key", window = "buttons", label = "Cooldowns", frame = "FlowCooldowns", get = get, set = set },
        { group = "screen", label = "Zone notice", get = get, set = set, editMode = true },
    }
    local list = E.Entries(windows, defs, { { label = "Minimap frame", place = "Minimap", get = get, set = set } })
    local labels = {}
    for _, e in ipairs(list) do labels[#labels + 1] = e.place .. "/" .. e.label end
    t:eq(table.concat(labels, ", "), "Windows/Show the Flow Tracker, Flow buttons/Cooldowns, On your screen/Zone notice, Minimap/Minimap frame",
        "windows first, then by place; route choices left out; a label met twice listed once")
    t:eq(list[1].frame, "FlowTracker", "a window's box goes over its frame")
    t:eq(list[2].frame, "FlowCooldowns", "a tick's box over the frame it names")
    t:ok(list[1].get(), "the tracker shown: on")
    list[1].set(false)
    t:ok(hid and not list[1].get(), "off hides the window")
    list[1].set(true)
    t:ok(not hid, "on shows it again")

    -- Flow's own list, as it is now: the arrow, the tracker and the cooldowns are in it; no route choices.
    local real, places = E.Build(), {}
    for _, e in ipairs(real) do places[e.label] = e.place end
    t:eq(places["Show the Flow Arrow"], "Windows", "the arrow is listed")
    t:eq(places["Cooldowns"], "Flow buttons", "the cooldowns row is listed")
    t:eq(places["Minimap frame"], "Minimap", "the minimap ring is listed")
    t:eq(places["Best first"], nil, "a behaviour tick on the buttons is not listed")
    -- "Did you just remove the option to show the profession arrow or the secondary arrow from the edit mode?
    -- That is exactly the opposite of what I'm asking for."
    t:eq(places["Faint profession arrow"], "Arrow", "the second (profession) arrow is listed, under Arrow")
    local profEntry
    for _, e in ipairs(real) do if e.label == "Faint profession arrow" then profEntry = e end end
    t:eq(type(profEntry and profEntry.frame), "function", "it gets a box over its own part of the arrow")
    local part = {}
    t:eq(E.FrameOf({ frame = function() return part end }), part, "a frame given by a function: that frame")
    t:eq(E.FrameOf({ frame = function() error("not built yet") end }), nil, "a function that fails: no box")
    t:eq(E.Place({ editPlace = "Arrow", editMode = true, get = get, set = set }), "Arrow", "editPlace puts a tick under a place")
end)

ns:Register("test", "edit mode: everything on, pick what stays, Done keeps it and Put back undoes it", function(t)
    local E = ns.editMode
    local fight = { on = false }
    local state = { a = true, b = false, c = false }
    sandbox(fight, function()
        with(E, "Build", function() return fakes(state) end, function()
            t:ok(E.Begin(), "edit mode opens out of a fight")
            t:ok(E.active, "and is on")
            t:ok(state.a and state.b and state.c, "everything is on")
            t:eq(ns.db.editMode.undo["Test: b"], false, "what was off is remembered (saved, for a /reload)")
            local list = fakes(state)
            E.Choose(list[1], false)
            t:ok(not state.a, "Hide turns one off")
            E.PutBack()
            t:ok(not E.active, "Put back closes it")
            t:ok(state.a and not state.b and not state.c, "and everything is as it was")
            t:eq(ns.db.editMode.undo, nil, "nothing left to undo")

            t:ok(E.Begin(), "again")
            E.Choose(fakes(state)[1], false)
            E.Done()
            t:ok(not E.active, "Done closes it")
            t:ok(not state.a and state.b and state.c, "and keeps what you picked")
            t:eq(ns.db.editMode.undo, nil, "nothing to undo after Done")
        end)
    end)
end)

ns:Register("test", "edit mode: opens in a fight (26.51.47); Flow's buttons turn as the fight ends, the rest at once", function(t)
    local E, AC = ns.editMode, ns.afterCombat
    local fight = { on = true }
    local state = { a = true, b = false, c = false, btn = false }
    local function list()
        local l = fakes(state)
        l[#l + 1] = { id = "Test: btn", label = "btn", place = "Flow buttons",
            get = function() return state.btn end, set = function(on) state.btn = on end }
        return l
    end
    sandbox(fight, function()
        with(E, "Build", list, function()
            t:ok(E.Secure(list()[4]) and not E.Secure(list()[1]), "a Flow buttons feature is secure; a plain one isn't")
            t:ok(E.Begin() and E.active, "in a fight it opens")
            t:ok(state.b and state.c, "the plain features are on at once")
            t:ok(not state.btn and AC.Waiting("editMode:Test: btn"), "Flow's buttons wait for the fight's end")
            local ok2, later = E.Choose(list()[2], false)
            t:ok(ok2 and later == nil and not state.b, "Hide on a plain one works in the fight")
            fight.on = false
            AC.RunOne("editMode:Test: btn")   -- (PLAYER_REGEN_ENABLED)
            t:ok(state.btn, "the fight over: the buttons are on too")
            fight.on = true
            E.PutBack()
            t:ok(not E.active, "Put back closes it, in a fight too")
            t:ok(state.a and not state.b and not state.c, "the plain ones are back at once")
            t:ok(state.btn and AC.Waiting("editMode:Test: btn"), "the buttons go back as the fight ends")
            fight.on = false
            AC.RunOne("editMode:Test: btn")
            t:ok(not state.btn, "and then they are")
            t:eq(ns.db.editMode.undo, nil, "nothing left to undo")
            -- A /reload in edit mode: the saved list puts things back.
            E.Begin()
            E.active = false   -- (as after a reload)
            t:eq(E.Restore(), 3, "after a reload, the three it turned on go back")
            t:ok(not state.b and not state.c and not state.btn, "as they were")
        end)
    end)
    AC.Drop("editMode:Test: btn")
end)

-- "We can attach this to the arrow for when you right click it ... The visibility options should show up in the
-- right click menu from the arrow"
ns:Register("test", "click: the arrow's right-click menu has What Flow shows, and its edit mode row opens edit mode", function(t)
    local E, M, N = ns.editMode, ns.menu, ns.nav
    local state = { a = true, b = false, c = false }
    with(E, "Build", function() return fakes(state) end, function()
        local items = E.MenuItems()
        t:ok(items[1] and items[1].title and items[1].text == "What Flow shows", "its own section, What Flow shows")
        t:ok(items[2] and items[2].text:find("^Edit mode"), "edit mode first in it")
        t:eq(#items, 5, "then a tick for each feature")
        t:ok(items[3].checked and not items[4].checked, "ticked as they are")
        items[4].func()
        t:ok(state.b, "a click on a tick turns it on")
        items[4].refresh(items[4])
        t:ok(items[4].checked, "and the tick shows it")
        items[4].func()
        t:ok(not state.b, "and off again")
        local began = 0
        with(E, "Begin", function() began = began + 1 end, function() items[2].func() end)
        t:eq(began, 1, "the edit mode row opens edit mode")
        local skipped = E.MenuItems("On your screen")
        t:eq(#skipped, 2, "a place left out is left out")
    end)
    local f = N and N.arrowFrame
    if f and f:GetScript("OnClick") and not InCombatLockdown() then
        local got
        with(M, "Open", function(_, list) got = list end, function()
            pcall(f:GetScript("OnClick"), f, "RightButton")
        end)
        local title, row
        for _, it in ipairs(got or {}) do
            if it.title and it.text == "What Flow shows" then title = true end
            if it.text == "Edit mode: show everything, pick what stays" then row = it end
        end
        t:ok(title, "a right-click on the arrow: What Flow shows is in its menu")
        t:ok(row, "with the edit mode row")
        local began = 0
        with(E, "Begin", function() began = began + 1 end, function() if row then row.func() end end)
        t:eq(began, 1, "clicking it opens edit mode")
    end
end)

-- (0.35.716, review of pull request 46) The panel's buttons and /flow edit, clicked as a player would.
ns:Register("test", "click: edit mode: Done, Put back, a row's Show/Hide and /flow edit", function(t)
    local E = ns.editMode
    if E.active then t:ok(true, "(edit mode is open: not tested now)") return end
    local state = { a = false, b = true, c = false }
    local wasSaved = ns.db.editMode
    ns.db.editMode = {}
    local ok, err = pcall(function()
        with(E, "InFight", function() return false end, function()
        with(ns, "Print", function() end, function()
        with(E, "Later", function() end, function()
        with(E, "Build", function() return fakes(state) end, function()
            t:ok(E.Begin(), "edit mode opens")
            t:ok(state.a and state.b and state.c, "everything on")
            local p = E.overlay and E.overlay.panel
            t:ok(p ~= nil and p.bar ~= nil, "its panel, with Flow's title bar")
            if not p then return end
            -- A row's Show/Hide: the first button found in the list turns its feature off.
            local clicked
            for _, r in ipairs({ p.list:GetChildren() }) do
                if not clicked and r.button and r.button:IsShown() and r.button.entry then
                    local id = r.button.entry.label
                    local okC = pcall(r.button:GetScript("OnClick"), r.button)
                    t:ok(okC and state[id] == false, "a row's Hide turns its feature off (" .. tostring(id) .. ")")
                    clicked = true
                end
            end
            t:ok(clicked, "a row has a Show/Hide button")
            local okD = pcall(p.done:GetScript("OnClick"), p.done)
            t:ok(okD and not E.active and state.b, "Done: closed, and what you kept stays")
            -- Put back: everything as it was before.
            state.a, state.b, state.c = false, true, false
            E.Begin()
            local okB = pcall(p.back:GetScript("OnClick"), p.back)
            t:ok(okB and not E.active and state.a == false and state.b == true and state.c == false, "Put back: as before")
            -- /flow edit opens it, /flow edit done closes it.
            local okE = pcall(ns.commands.edit, "")
            t:ok(okE and E.active, "/flow edit opens it")
            pcall(ns.commands.edit, "done")
            t:ok(not E.active, "/flow edit done closes it")
        end) end) end) end)
    end)
    if E.active then E.active = false end
    if E.overlay then E.overlay:Hide() end
    ns.db.editMode = wasSaved
    if not ok then error(err, 0) end
end)
