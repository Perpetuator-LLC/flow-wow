-------------------------------------------------------------------------------
-- Flow - Gear/UpgradeNotice.lua
-- Says so when an upgrade lands in your bags, while you play (0.35.629).
--
-- "Every time I reload, it's like got new items for me to equip, but while
-- I'm playing the game, it no longer ever pops up telling me that ... Nothing
-- changed. I didn't kill anything. Nothing changed in my bags."
--
-- What Flow did: an upgrade in your bags went onto the Flow Improvements list
-- (the "!" button), and the Flow key offered "Equip X" only when it had
-- nothing else to press. The only words in chat came at login (the top few
-- improvements), so after a /reload the upgrade seemed to appear from
-- nowhere, though it may have sat there all along. The "!" button only
-- pulsed when the new advice outranked everything already on it.
--
-- Now:
--   * a new upgrade in your bags (one not seen this session) is said once in
--     chat and the "!" button pulses;
--   * every half minute out of a fight, Flow decides your bags afresh (its
--     verdicts are kept between bag changes) and compares: an upgrade that the
--     kept verdicts hid is logged ("[gear] a kept verdict hid ...") and said,
--     so a stale verdict can never hide one until the next reload again;
--   * item details the game sends late, and your role changing (talents read
--     after login), make Flow decide again at once.
-- /flow upgrades: what Flow finds now and what it has said this session.
-------------------------------------------------------------------------------

local _, ns = ...
local U = {}
ns.upgradeNotice = U

U.FRESH_EVERY = 30   -- seconds between fresh looks, out of a fight
U.said = {}          -- [item ID] = the score gain said (this session)
U.history = {}       -- what happened, newest last (for the diagnostics)
U.stats = { looks = 0, fresh = 0, hidden = 0, said = 0, roleChanges = 0 }

local function note(text)
    U.history[#U.history + 1] = date("%H:%M:%S") .. " " .. text
    while #U.history > 12 do table.remove(U.history, 1) end
    ns:Log("gear", text)
end

-- Pure: the upgrades in `now` not in `before` (both lists of { id, ... }).
function U.New(before, now)
    local had, out = {}, {}
    for _, u in ipairs(before or {}) do if u.id then had[u.id] = true end end
    for _, u in ipairs(now or {}) do if u.id and not had[u.id] then out[#out + 1] = u end end
    return out
end

-- Pure: the words for an upgrade. role: the role's label ("DPS").
function U.Text(u, role)
    local link = u.link or u.name or "an item"
    if (u.diff or 0) >= ns.UPGRADE_STEP then
        return string.format("an upgrade in your bags: %s (+%d %s score). Your Flow key puts it on when you're out of a fight with nothing else to press.",
            link, math.floor(u.diff + 0.5), role or "")
    end
    return string.format("%s in your bags fills an empty slot. Your Flow key puts it on when you're out of a fight with nothing else to press.", link)
end

local X = function() return ns.actions end
local function find()
    local A = X()
    if not (A and A.FindUpgrades) then return {} end
    local ok, list = pcall(A.FindUpgrades)
    return ok and list or {}
end

-- Says each upgrade in `list` not said yet. -> how many were said.
function U.Say(list, why)
    local role = ns.ROLE_LABEL and ns.ROLE_LABEL[ns:LevelingRole()] or ""
    local n = 0
    for _, u in ipairs(list or {}) do
        if u.id and not U.said[u.id] then
            U.said[u.id] = u.diff or 0
            n = n + 1
            ns:Print(U.Text(u, role))
            note(string.format("said: %s (+%.1f %s)%s", tostring(u.name), u.diff or 0, role, why and (", " .. why) or ""))
        end
    end
    if n > 0 then
        U.stats.said = U.stats.said + n
        if ns.advisor and ns.advisor.Pulse then pcall(ns.advisor.Pulse) end
        if ns.advisor and ns.advisor.Refresh then pcall(ns.advisor.Refresh, ns.advisor) end
    end
    return n
end

-- Decides again from scratch (the kept verdicts and upgrade list forgotten).
local function forget()
    if ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate() end
    local A = X()
    if A and A.ForgetUpgrades then A.ForgetUpgrades() end
end
U.Forget = forget

local lastList = nil      -- the upgrades at the last look
local loginQuiet = true   -- the first look after login says nothing (the login words cover it)
-- (Tests: run a look as if after login, and put things back.) -> the old state
function U._State(quiet, list)
    local q, l = loginQuiet, lastList
    loginQuiet, lastList = quiet, list
    return q, l
end

-- A look at your bags: anything new is said.
function U.Look(why)
    if InCombatLockdown() or UnitIsDeadOrGhost("player") then return end
    U.stats.looks = U.stats.looks + 1
    local now = find()
    if loginQuiet then
        loginQuiet = false
        for _, u in ipairs(now) do U.said[u.id] = u.diff or 0 end
        if #now > 0 then note(string.format("at login: %d upgrade(s) in your bags (%s)", #now, now[1].name or "?")) end
        if ns.sellNotWear then pcall(ns.sellNotWear.SayNew, true) end
    else
        U.Say(U.New(lastList, now), why)
        -- (26.52.76) One worth real gold isn't put on: said apart, with the two choices.
        if ns.sellNotWear then pcall(ns.sellNotWear.SayNew) end
    end
    lastList = now
end

-- (26.53.68) A look once Flow has decided your bags again, a few things a frame (D.WhenWarm). It came a second and a half
-- after every change of your bags, gear or skills and had whatever wasn't decided yet decided in its own frame: up to 70 things,
-- 75 ms on 29 Dec. Several asked for meanwhile are one look. -> true when it looked there and then
local looking
function U.LookSoon(why)
    if looking then return false end
    looking = true
    return ns.disposition.WhenWarm(function()
        looking = false
        pcall(U.Look, why)
    end)
end
ns:Register("testAside", "upgrades: a look on its way", {
    take = function() local was = looking; looking = nil; return was end,
    back = function(was) looking = was end,
})

-- The fresh look: what the kept verdicts say, then every bag slot decided again.
-------------------------------------------------------------------------------
-- (0.35.831) One slot a frame. The fresh look forgot every verdict and decided the whole bag at
-- once, and the Flow key's upgrade check then decided it all again: a 60 to 78 ms hitch every half
-- minute out of a fight (OnUpdate UpgradeNotice.lua x6 in /flow perf), and in a session of nine
-- fresh looks none found a hidden upgrade. Now U.Fresh only lists your bag slots; U.Step, each
-- frame, decides U.PER_FRAME of them again (D:Redecide: that slot's verdict only), and the last
-- step compares, as the look always did. A fight or death on the way drops the look (the next
-- half minute starts another).
-------------------------------------------------------------------------------
U.PER_FRAME = 1
U.job = nil   -- the fresh look under way: { kept, slots = { { bag, slot, link } }, i, was }
function U.Fresh()
    if InCombatLockdown() or UnitIsDeadOrGhost("player") or loginQuiet or U.job then return end
    if ns.Paused() then return end   -- (26.53.32: a second look at every slot, which waits till you're out)
    local D = ns.disposition
    if not (D and D.EachBagItem and D.Redecide and D.Cached) then return end
    if D.Warmed and not D.Warmed() then return end   -- (26.53.68: they're being decided again as it is)
    U.stats.fresh = U.stats.fresh + 1
    local A = X()
    local job = { kept = (A and A.Upgrades) and A.Upgrades() or {}, slots = {}, i = 1, was = {} }
    D:EachBagItem(function(bag, slot, link) job.slots[#job.slots + 1] = { bag, slot, link } end)
    U.job = job
end

-- One frame of the fresh look. -> true when it finished this frame.
function U.Step()
    local job = U.job
    if not job then return false end
    if InCombatLockdown() or UnitIsDeadOrGhost("player") then U.job = nil return false end
    local D = ns.disposition
    -- (26.53.68) Your bags changed on the way: every verdict is new soon, and U.LookSoon says what's an upgrade then.
    if D.Warmed and not D.Warmed() then U.job = nil return false end
    for _ = 1, U.PER_FRAME do
        local s = job.slots[job.i]
        if not s then break end
        job.i = job.i + 1
        local bag, slot, link = s[1], s[2], s[3]
        -- What the kept verdict said, before it's decided again.
        local v = D:Cached(bag, slot, link)
        job.was[link] = v and (tostring(v.action) .. ": " .. tostring(v.reason)) or "not decided (item not loaded)"
        pcall(D.Redecide, D, bag, slot, link)
    end
    if job.slots[job.i] then return false end
    U.job = nil
    local A = X()
    if A and A.ForgetUpgrades then A.ForgetUpgrades() end
    local kept, was = job.kept, job.was
    local now = find()
    for _, u in ipairs(U.New(kept, now)) do
        U.stats.hidden = U.stats.hidden + 1
        note(string.format("a kept verdict hid an upgrade: %s (+%.1f); it had said %s", tostring(u.name), u.diff or 0, was[u.link] or "nothing"))
    end
    U.Say(U.New(lastList, now), "found on the half-minute look")
    lastList = now
    return true
end

-- Your role changed (talents read late after login, a spec chosen): everything is decided again.
local lastRole
function U.RoleCheck()
    local role = ns:LevelingRole()
    if lastRole and role ~= lastRole then
        U.stats.roleChanges = U.stats.roleChanges + 1
        note(string.format("role now %s (was %s): your bags are decided again", tostring(role), tostring(lastRole)))
        forget()
    end
    lastRole = role
end

local pending
local function soon(why, delay)
    if pending then return end
    pending = true
    ns.perf.Later(delay or 1.5, function()
        pending = false
        if InCombatLockdown() then return end   -- (PLAYER_REGEN_ENABLED looks again)
        pcall(U.RoleCheck)
        U.LookSoon(why)
    end)
end

for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED",
                      "SKILL_LINES_CHANGED", "LEARNED_SPELL_IN_TAB" }) do
    ns:On(ev, function() soon(ev) end)
end
-- Item details the game sends after the first look: decided again (a bit later, once they settle).
local itemWait
ns:On("GET_ITEM_INFO_RECEIVED", function()
    if itemWait then return end
    itemWait = true
    ns.perf.Later(2, function()
        itemWait = false
        -- (26.53.32) In a dungeon only what had no verdict for want of its details is decided again: others' links and
        -- loot bring them in all the time, and each forgot the whole bag.
        if ns.Paused() then ns.disposition.Again() else forget() end
        soon("item details arrived", 0.1)
    end)
end)
for _, ev in ipairs({ "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED" }) do
    ns:On(ev, function() ns.perf.Later(1, function() pcall(U.RoleCheck) end) end)
end
ns:On("PLAYER_LOGIN", function()
    -- (After the login words: Advisor.lua says the top improvements at 6 s.)
    -- (26.52.104: each in a frame of its own, and not in the one other jobs begin in, Repair.lua says which.)
    ns.perf.After(8.3, function() pcall(U.RoleCheck) end)
    ns.perf.After(8.8, function() U.LookSoon("login") end)
    local acc = 0
    local f = CreateFrame("Frame")
    ns.perf.SetOnUpdate(f, function(_, dt)
        if U.job and not ns.turns.Full(1) then pcall(U.Step) end   -- (26.53.68: never on top of a frame that's full)
        acc = acc + dt
        if acc < U.FRESH_EVERY then return end
        acc = 0
        pcall(U.RoleCheck)
        pcall(U.Fresh)
    end, function() return U.job and 0 or 0.5 end)
end)

function U.Lines()
    local out = { string.format("Flow: upgrades in your bags (looks %d, fresh looks %d, hidden by kept verdicts %d, said %d, role changes %d)",
        U.stats.looks, U.stats.fresh, U.stats.hidden, U.stats.said, U.stats.roleChanges) }
    local A = X()
    local kept = (A and A.Upgrades) and A.Upgrades() or {}
    local parts = {}
    for _, u in ipairs(kept) do parts[#parts + 1] = string.format("%s (+%.1f)", tostring(u.name), u.diff or 0) end
    out[#out + 1] = "  now (kept verdicts): " .. (#parts > 0 and table.concat(parts, ", ") or "none")
    local fresh = find()
    local hid = U.New(kept, fresh)
    parts = {}
    for _, u in ipairs(hid) do parts[#parts + 1] = tostring(u.name) end
    out[#out + 1] = "  decided afresh, also: " .. (#parts > 0 and table.concat(parts, ", ") or "nothing more")
    local shown = ns.rotation and ns.rotation.shown
    out[#out + 1] = "  your Flow key shows now: " .. (shown and tostring(shown.label or shown.spell or shown.key) or "nothing")
        .. "; role " .. tostring(ns:LevelingRole()) .. " (" .. tostring(ns:RoleSource()) .. ")"
    for _, l in ipairs(U.history) do out[#out + 1] = "  " .. l end
    return out
end
ns.commands.upgrades = function()
    for i, l in ipairs(U.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
