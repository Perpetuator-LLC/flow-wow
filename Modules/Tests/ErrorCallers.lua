-- Self-tests for 0.35.955: would a Lua error really be kept with who called it? ("Modules/Nav/Nav.lua:32:
-- attempt to perform arithmetic on local 'bx'" x2, last on 0.35.935: 0.35.938 made error records keep
-- the callers' file and line, and the error hasn't come back to show it.) Checking found it would not
-- have, on a developer install: every OnUpdate, ticker and event there runs under a timed function
-- (Perf.lua P.Wrap), which caught the error and raised it again from its own line, so the stack the
-- record was read from began in Perf.lua. These provoke a nil through Flow's own functions and read
-- the record. Same harness as Modules/Tests.lua; the problems list is put aside meanwhile.

local _, ns = ...

local with = ns.tests.With

-- (Three of Flow's own functions, one calling the next: the last does arithmetic on a nil, as Nav.lua:32 did.)
-- (No "return f(x)": Lua drops a function that ends so from the stack, and it's the stack that is read.)
local function span(ax, bx) local d = ax - bx return d end
local function measure(a, b) local d = span(a.wx, b.wx) return d end
local function arrowWay() local d = measure({ wx = 1 }, {}) return d end

ns:Register("test", "problems: an error under a timed function is kept with who called it (0.35.955)", function(t)
    local PR, P = ns.problems, ns.perf
    t:ok(P.Guard and PR.ChainFor and PR.FromHandler, "the pieces are there")
    if not (P.Guard and PR.ChainFor and PR.FromHandler) then return end
    local keep = { PR.lastChain, PR.lastChainFor, PR.lastChainAt }
    with(ns.db.diag, "problems", {}, function()
        -- As an OnUpdate on a developer install runs it: timed, and timed again inside (the arrow's row
        -- inside an event's), each raising the error again from Perf.lua.
        local inner = P.Wrap("test: an error under a timed function (inner)", arrowWay)
        local outer = P.Wrap("test: an error under a timed function (outer)", function() local d = inner() return d end)
        local depth = P._depth()
        local ok, err = pcall(outer)
        t:ok(not ok and tostring(err):find("attempt to perform arithmetic", 1, true) ~= nil, "the error comes through as it was: " .. tostring(err))
        t:eq(P._depth(), depth, "and the timing is left as it found it")
        t:ok(tostring(err):find("ErrorCallers.lua:", 1, true) ~= nil, "it names its own line")
        if not (debugstack and P.XARGS) then
            t:ok(true, "(this client's xpcall hands no arguments on, or has no debugstack: callers can't be kept under a timed function)")
            return
        end
        -- What the game's error handler does with it (Diag.lua calls this with the error's words).
        local e = PR.FromHandler(tostring(err))
        t:ok(e ~= nil and e.kind == "lua error", "it's on the list")
        local chain = e and e.chain
        t:ok(type(chain) == "string", "with its callers: " .. tostring(chain))
        if type(chain) == "string" then
            local _, own = chain:gsub("ErrorCallers%.lua:%d+", "")
            t:ok(own >= 2, "the two functions it was called through, by file and line (" .. own .. " of this file's lines)")
            t:ok(chain:find("Perf.lua", 1, true) == nil, "and not the timing's own lines")
            t:ok(chain:find("Problems.lua", 1, true) == nil, "nor the recorder's")
        end
        local lines = table.concat(PR.LinesOf(ns.db.diag.problems), "\n")
        t:ok(lines:find("called through: ", 1, true) ~= nil, "the diagnostics say it")
        -- An error Flow catches itself (an event's handler: Core.lua) is recorded the same way.
        local ok2, err2 = P.Guard(arrowWay)
        t:ok(not ok2, "caught")
        local e2 = PR.Caught(err2)
        t:ok(e2 ~= nil and type(e2.chain) == "string" and e2.chain:find("ErrorCallers.lua:", 1, true) ~= nil, "a caught one too: " .. tostring(e2 and e2.chain))
        -- Arguments and results pass through the guard untouched.
        local ok3, a, b = P.Guard(function(x, y) return y, x end, 1, 2)
        t:ok(ok3 and a == 2 and b == 1, "a call that works gives its results as pcall would")
        -- A stale chain isn't lent to another error.
        t:ok(PR.ChainFor("Interface/AddOns/Flow/Modules/Other.lua:5: attempt to index a nil value") ~= chain, "another error doesn't take that chain")
    end)
    PR.lastChain, PR.lastChainFor, PR.lastChainAt = keep[1], keep[2], keep[3]
end)

ns:Register("test", "problems: numbered frames of one family blocked together are one row (26.53.29)", function(t)
    local PR = ns.problems
    local list = {}
    with(ns.db.diag, "problems", list, function()
        local why = "BLOCKED: Questie blamed (in combat)"
        PR.Note("lua error", "Modules/A.lua:1", "attempt to index a nil value", 50)
        for i = 1, 10 do PR.Note("blocked", "StanceButton" .. i .. ":SetShown()", why, 100 + i) end
        PR.Note("blocked", "StanceButton3:SetShown()", why, 120)
        t:eq(#list, 2, "ten stance buttons: one row, beside the error")
        t:ok(list[2].where == "StanceButton1 to 10:SetShown()" and list[2].count == 11, "the numbers seen and how often: " .. tostring(list[2].where) .. " x" .. tostring(list[2].count))
        t:ok(list[2].first == 101 and list[2].last == 120, "from the first to the last")
        PR.Note("blocked", "StanceButton1:Hide()", why, 130)
        PR.Note("blocked", "StanceButton1:SetShown()", "BLOCKED: Flow blamed (in combat)", 131)
        PR.Note("blocked", "UseContainerItem()", why, 132); PR.Note("blocked", "UseContainerItem()", why, 133)
        t:eq(#list, 5, "another call, another add-on blamed, or no number: rows of their own")
        t:ok(list[3].where == "StanceButton1:Hide()" and list[5].count == 2, "one alone keeps its own name")
        for i = 1, 2 do for k = 3, 5 do PR.Note("blocked", "MultiBar" .. i .. "Button" .. k .. ":SetAttribute()", why, 140) end end
        t:eq(list[6].where, "MultiBar1 to 2Button3 to 5:SetAttribute()", "two numbers in a name")
        PR.Note("lua error", "Modules/A2.lua:1", "x", 150); PR.Note("lua error", "Modules/A3.lua:1", "x", 150)
        t:eq(#list, 8, "only blocked frames: two files are two problems")
    end)
    -- Rows kept from before this.
    local old = {}
    for i = 1, 6 do old[i] = { kind = "blocked", where = "ActionButton" .. (i + 1) .. ":SetShown()", text = "a", count = i, first = 10 - i, last = 20 + i, version = "v" .. i } end
    table.insert(old, 3, { kind = "screen", where = "Frame1", text = "off", count = 1, first = 1, last = 1 })
    PR.Fold(old)
    t:ok(#old == 2 and old[2].kind == "screen", "folded into one, the rest left alone")
    local e = old[1]
    t:ok(e.where == "ActionButton2 to 7:SetShown()" and e.count == 21 and e.first == 4 and e.last == 26 and e.version == "v6", "all of them in it")
    PR.Fold(old)
    t:ok(#old == 2 and old[1].count == 21 and old[1].where == "ActionButton2 to 7:SetShown()", "a second load changes nothing")
end)
