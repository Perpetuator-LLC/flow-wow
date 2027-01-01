-------------------------------------------------------------------------------
-- Flow - Rotation/Binds.lua
-- Every key Flow binds goes through here (26.53.48), so what's bound is known, and can be put back exactly.
--
-- On 28 Dec a self-test found button 3's key bound to nothing and button 4's Shift, Ctrl and Alt presses given to the empty
-- press. Another test had set Flow Buttons to one button for a moment: that lets go of the keys of the others. It put the
-- setting back, and nothing bound the keys again. At a reload that harms nobody, but with /flow test, which runs while
-- you play, keys R and F would have been dead until something else set the buttons up again.
--
-- Flow's keys are the game's override bindings: they lie over your own, and each belongs to an owner that lets go of all
-- of its own at once. An owner here is one of Flow's files:
--
--   local keys = ns.binds.Owner("button 2", {
--     state = fn() -> up to three values,   -- what the file remembers of what it bound
--     back = fn(those values),              -- (after a test: remembered again)
--     remake = fn(),                        -- (after a test that changed them: set up again from your settings)
--     feature = "button 2",                 -- (26.53.171) what of Flow's they belong to: when that has fallen back (FallBack.lua)
--                                           -- they're yours again (B.LetGo), and nothing binds them until a /reload
--   })
--   ns.binds.Clear(keys); ns.binds.Click(keys, true, "SHIFT-F", "FlowButton4", "careshift"); ns.binds.Command(...); ns.binds.Macro(...)
--
-- Out of a fight only, as ever: the callers ask. tools/lint.ps1 refuses the game's own calls in any other file.
-- The self-tests: a testAside (TestAside.lua) looks after each test whether the keys are the ones from before it, puts
-- them back in the same frame when they aren't, and says which they were; the run names the test (TestRun.lua R.KeysText).
-------------------------------------------------------------------------------

local _, ns = ...
local B = { owners = {}, changes = 0 }
ns.binds = B

function B.Owner(name, def)
    local o = def or {}
    o.name, o.list = name, {}   -- list: { [key] = { action, priority, what, click } }: never changed once B.Take has it
    o.frame = o.frame or CreateFrame("Frame")
    B.owners[#B.owners + 1] = o
    return o
end

function B.Clear(o)
    B.changes = B.changes + 1
    o.list, o.taken = {}, nil
    ClearOverrideBindings(o.frame)
end
-- One entry, as the game's calls want it. e: { action (as GetBindingAction says it), priority, kind, what, click }
local function bind(o, key, e)
    if e[3] == "click" then SetOverrideBindingClick(o.frame, e[2], key, e[4], e[5])
    elseif e[3] == "macro" then SetOverrideBindingMacro(o.frame, e[2], key, e[4])
    else SetOverrideBinding(o.frame, e[2], key, e[4]) end
end
local function add(o, key, e)
    if o.feature and ns.fallBack.IsDown(o.feature) then return end
    B.changes = B.changes + 1
    if o.taken then
        local list = {}
        for k, v in pairs(o.list) do list[k] = v end
        o.list, o.taken = list, nil
    end
    o.list[key] = e
    bind(o, key, e)
end
-- priority: over other add-ons' bindings on the same key.
function B.Click(o, priority, key, button, click) add(o, key, { "CLICK " .. button .. ":" .. click, priority, "click", button, click }) end
function B.Command(o, priority, key, command) add(o, key, { command, priority, "command", command }) end
function B.Macro(o, priority, key, name) add(o, key, { "MACRO " .. name, priority, "macro", name }) end

-- (26.53.171) Every key of this feature does what it did before Flow: your own binding, or the game's. Out of a fight only; a
-- `back` step without `fight` is.
function B.LetGo(feature)
    for _, o in ipairs(B.owners) do if o.feature == feature then B.Clear(o) end end
    ns.emptyPress.BindRest()   -- (nor is a modifier with one of them held back any more)
end

-------------------------------------------------------------------------------
-- As it was before a self-test
-------------------------------------------------------------------------------
local function state(o)
    if o.state then return o.state() end
end
-- -> what's bound now. (The same table again while nothing changed: 2,900 tests ask.)
function B.Take()
    local s = B.snap
    if s and s.at == B.changes then return s end
    s = { at = B.changes }
    for i, o in ipairs(B.owners) do
        s[i] = { o.list, state(o) }
        o.taken = true
    end
    B.snap = s
    return s
end
-- Pure: the keys of two lists that differ, into out.
function B.Differ(was, now, out)
    for k, e in pairs(was) do if not now[k] or now[k][1] ~= e[1] or now[k][2] ~= e[2] then out[k] = true end end
    for k in pairs(now) do if not was[k] then out[k] = true end end
    return out
end
local function remember(o, w) if o.back then o.back(w[2], w[3], w[4]) end end
-- Puts back what B.Take gave. -> the keys that weren't as they were ("R, SHIFT-R, ..."), or nil (they all were)
function B.Back(s)
    if s.at == B.changes or InCombatLockdown() then return nil end   -- (in a fight nothing could change them either)
    local keys, touched = {}, {}
    for i, o in ipairs(B.owners) do
        local w = s[i]
        if w then
            local a, b, c = state(o)
            local differ = next(B.Differ(w[1], o.list, {})) ~= nil
            B.Differ(w[1], o.list, keys)
            if differ or a ~= w[2] or b ~= w[3] or c ~= w[4] then touched[#touched + 1] = i end
        end
    end
    -- What goes with the keys (buttons 3 and 4 shown, a button's words), from your settings, which are back by now.
    for _, i in ipairs(touched) do
        local o = B.owners[i]
        remember(o, s[i])
        if o.remake then
            local ok, err = pcall(o.remake)
            if not ok then ns:Log("buttons", "keys after a self-test, " .. o.name .. ": " .. tostring(err)) end
        end
    end
    -- Then the keys themselves, exactly, whatever that made of them.
    for i, o in ipairs(B.owners) do
        local w = s[i]
        if w then
            if next(B.Differ(w[1], o.list, {})) ~= nil then
                B.Clear(o)
                for k, e in pairs(w[1]) do add(o, k, e) end
            end
            remember(o, w)
        end
    end
    local list = {}
    for k in pairs(keys) do list[#list + 1] = k end
    table.sort(list, function(a, b) if #a ~= #b then return #a < #b end return a < b end)
    return #list > 0 and table.concat(list, ", ") or nil
end

ns:Register("testAside", "your keys", { take = B.Take, back = B.Back })
