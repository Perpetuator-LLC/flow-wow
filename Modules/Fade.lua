local _, ns = ...

-------------------------------------------------------------------------------
-- Fade (0.35.1002): the one way Flow puts a game frame out of the way while a
-- Flow piece stands in for it (Flow Top Bar's strips for the XP and reputation
-- bars, its bag item for the bag buttons; Flow Unit Frames for the game's own).
-- A faded frame is see-through and not clickable; it is never hidden, moved or
-- reparented. Each is put back as it was once nothing asks.
-- (0.35.1009: the file had been committed empty, so nothing ever faded.)
--
-- (26.52.19) And it is KEPT away. "When I show the unit frames for flow, it doesn't seem to hide the wow
-- unit frames": a frame was made see-through once, and nothing looked again.
--   - The game giving a frame its alpha back (its Edit Mode's opacity, a fade of its own) is undone in the
--     same moment (hooksecurefunc on that frame's SetAlpha: it runs after the game's call and replaces
--     nothing), in a fight too; once a second every faded frame is looked at as well.
--   - deep: the frame's own parts go too. The game's party frames are buttons inside PartyFrame, and a
--     target's buffs are frames inside TargetFrame: with only the outer frame's mouse off they were
--     invisible and still took your clicks.
--   - keep: a part Flow has nothing for (combo points, totems) stays, though the frame it sits in goes.
-- Why alpha and mouse, and not Hide(), SetParent() or taking the frame's events off, which hold by
-- themselves: those are refused in a fight for a secure frame, and out of one they leave Flow's mark on
-- what the game reads next (its Edit Mode, its party layout), which is how "Flow has been blocked from an
-- action" starts. SetAlpha and SetIgnoreParentAlpha are not protected on this client and leave no mark in
-- Lua. The mouse switches are protected, so they change only out of a fight; a first fade and putting a
-- frame back wait for its end too.
--
-- (26.52.24) The seven bag buttons went on Flow Problems at every load, "put back again and again", and nothing
-- had put them back: an item button has a SetAlpha of its own (the game's ItemButtonMixin) that dims its picture,
-- border and count and leaves the button's own alpha at 1, so its frame was never see-through. Every call here
-- now goes to the widget's own method (native, below), whatever a frame's mixin named the same. And only what is
-- drawn is a problem: a frame at 1 inside one at 0 is one nobody sees.
--
-- (26.53.79) What one of the game's yellow help tips hangs from stays in sight till the tip is gone, whoever's tip it is, and
-- goes then (HelpTips.lua). A tip is a child of what it hangs from, so it went see-through with it: Questie's "Got it", on its
-- minimap button, couldn't be seen, and a tip like that left up blocks the game's bars in fights. Why not Hide() on the
-- button, so that Questie puts its hint on the world map instead: hiding it closes a tip that's there, in Flow's name, and that
-- lays Flow's own mark on the game's list of tips. Nor is a tip itself ever touched, its mouse included.
--
-- (26.53.301) AN ANIMATION OF THE FRAME'S OWN draws over its alpha and calls no SetAlpha: "when I break a cast by jumping, WoW's cast bar
-- appears, shakes and fades away". Its HoldFadeOutAnim holds the bar at 1 for a second and fades it for 0.3 s; while it ran GetAlpha still said 0, so
-- looking at it in every frame (26.53.272) had caught it 0 times in 4 casts. The XP bar's container fades itself in the same way. So while a frame is away
-- the two ends (from, to) of every such animation are 0. It plays as long as ever and ends as ever, and what the game does at its end (that is
-- what hides its cast bar) is done; only there's nothing to see, from its first frame on. Put back, the ends are what they were.
--   - Why it leaves no mark: the two ends are kept by the animation itself, as an alpha by its frame: not in a Lua field, and nothing of the game's
--     reads them of these frames. Not protected, so they come back in a fight too. Stopping it, or emptying the game's own playCastFX, would
--     leave its bar up for good or have its code run on Flow's value.
--   - The game's OnPlay and OnFinished are hooked (HookScript: after the game's own, in place of nothing) to count them for the diagnostics, and for the
--     alpha such an animation leaves the frame with, which is what it gets when it's put back.
--   - Only what an animation does to the frame itself: its parts' glows and shakes are see-through with it.
-------------------------------------------------------------------------------
local F = {}
ns.fade = F

F.EVERY = 1       -- seconds between looks at the faded frames
F.DEEP = 5        -- in this many looks (out of a fight) their parts are all gone through too, some at each (a new party member, a new buff)
F.FIGHT_MS = 3    -- a fight starts or ends: this much of that at most, those that came up since first (26.53.259: all of it was 23 ms, 1,700 frames)
F.SHOWS = 3       -- looks in a row a faded frame was found showing before it goes on the problems list
F.LEVELS = 12     -- how deep the parts are followed
F.SEEN = 0.01     -- an alpha above this can be seen
F.WHO = 5         -- how many times a frame's put-backs are traced to the file that did it (a stack each)

-- Pure: in which look of a round the i-th of them has its turn (the first look of a round is for what stands beside them).
function F.Share(i) return (i - 1) % (F.DEEP - 1) + 1 end
-- Pure: what to do with one frame. -> "fade", "restore" or nil (leave it).
function F.Step(wanted, faded)
    if wanted and not faded then return "fade" end
    if faded and not wanted then return "restore" end
    return nil
end

-- Pure: does any asker want this frame faded? field "keep": does any want it kept?
function F.Wanted(list, name, field)
    for _, a in pairs(list) do
        if a.on then
            for _, n in ipairs(a[field or "names"] or {}) do if n == name then return true end end
        end
    end
    return false
end

local function finite(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function safe(v)
    if ns.api and ns.api.Safe then return ns.api.Safe(v) end
    return v
end

-- The widget's own method, past one a mixin put on the frame under the same name (or a hook's wrapper).
local function native(fr, method)
    local mt = getmetatable(fr)
    local widget = type(mt) == "table" and mt.__index
    local fn = type(widget) == "table" and widget[method]
    if type(fn) == "function" then return fn end
    return fr[method]
end
-- Pure: from a call stack's text, the first file and line that is not Flow's fade ("Blizzard_X/Y.lua:12"), or nil.
function F.Caller(stack)
    for line in tostring(stack or ""):gmatch("[^\n]+") do
        local folder, file, at = line:match("([^/\\%[%]]+)[/\\]([^/\\%[%]]+%.lua)\"?%]?:(%d+)")
        if file and file ~= "Fade.lua" then return folder .. "/" .. file .. ":" .. at end
    end
    return nil
end

-- One keeper. world: how it reaches the game, so a test can hand it frames of its own:
--   get(name) -> frame; fight() -> bool; hook(frame, fn): fn(frame, alpha) after each SetAlpha;
--   plays(group, starts, ends): starts() when one of a frame's animation groups begins to play, ends() when it has played to its end;
--   note(name, why): a frame that should be away has been showing; who() -> what called (words), if it can tell;
--   held(stays, frames, how) -> the set of frames a help tip hangs from, or nil (stays: frames that stay in sight by
--   themselves; frames: those asked away; how: where to look for new tips, HelpTips.lua, F.Look; nil: nowhere now).
--   ms() -> a clock in milliseconds, or nil: no limit to the time
function F.New(world)
    local K = { askers = {}, changed = {}, kept = {}, spared = {}, waiting = false }
    local askers, changed, kept = K.askers, K.changed, K.kept
    local hooked, listened = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
    local own = false      -- Flow's own SetAlpha is running
    local looks = 0

    -- A call on one of the game's frames. It may refuse: counted, with its words, never dropped.
    local function call(rec, fr, method, ...)
        local there, fn = pcall(native, fr, method)
        if there and type(fn) ~= "function" then return false end
        local ok, a = there, fn
        if there then ok, a = pcall(fn, fr, ...) end
        if not ok then
            rec.failed = rec.failed or {}
            local e = rec.failed[method] or { n = 0 }
            e.n, e.err = e.n + 1, tostring(a)
            rec.failed[method] = e
            -- (One that can't even be asked for its method is an error, not a refusal: told of once, as it's looked at every second.)
            if not there and e.n == 1 and world.slip then world.slip(a) end
            return false
        end
        return true, a
    end
    local function read(rec, fr, method)
        local ok, v = call(rec, fr, method)
        if ok then return safe(v) end
        return nil
    end
    local function setAlpha(rec, a)
        own = true
        local ok = call(rec, rec.frame, "SetAlpha", a)
        own = false
        return ok
    end
    -- Out of sight, and did it take? (rec.deaf: its alpha still reads as before.)
    local function away(rec)
        setAlpha(rec, 0)
        local a = read(rec, rec.frame, "GetAlpha")
        rec.deaf = finite(a) and a > F.SEEN
    end
    -- It was put back: counted, with what did it as far as that can be told.
    local function putBack(rec, how)
        rec.back = rec.back + 1
        rec.how = how
    end
    local function frameOf(name)
        local fr = world.get(name)
        if type(fr) ~= "table" or type(fr.SetAlpha) ~= "function" then return nil end
        if fr.IsForbidden then
            local ok, no = pcall(fr.IsForbidden, fr)
            if not ok or no then return nil end
        end
        return fr
    end

    -- One frame's work. An error is told of (world.slip), and costs the others nothing.
    local function one(fn, ...)
        local ok, err = pcall(fn, ...)
        if not ok then
            if world.slip then world.slip(err) else error(err, 0) end
        end
    end

    -- (26.53.301) The animations of a frame's own that change its alpha, kept at nothing while it's away.
    -- All that a method gives, as a list; one that errors or isn't there: none.
    local function all(rec, obj, method)
        local ok, list = pcall(function()
            local fn = native(obj, method)
            return type(fn) == "function" and { fn(obj) } or {}
        end)
        if ok then return list end
        rec.failed = rec.failed or {}
        rec.failed[method] = { n = (rec.failed[method] and rec.failed[method].n or 0) + 1, err = tostring(list) }
        return {}
    end
    -- Those of one group: both ends at 0, what they were kept. Again each time it plays: the game may have set others. -> how many
    local function still(rec, g)
        local n = 0
        for _, anim in ipairs(all(rec, g, "GetAnimations")) do
            if anim.SetFromAlpha and anim.GetTarget and read(rec, anim, "GetTarget") == rec.frame then
                local from, to = read(rec, anim, "GetFromAlpha"), read(rec, anim, "GetToAlpha")
                if finite(from) and finite(to) then       -- (an end the game hides couldn't be put back: left alone)
                    n = n + 1
                    local was = rec.anims[anim]
                    if not was or from > 0 or to > 0 then
                        rec.anims[anim] = { (not was or from > 0) and from or was[1], (not was or to > 0) and to or was[2] }
                        call(rec, anim, "SetFromAlpha", 0)
                        call(rec, anim, "SetToAlpha", 0)
                        from, to = read(rec, anim, "GetFromAlpha"), read(rec, anim, "GetToAlpha")
                        rec.loud = rec.loud or not (from == 0 and to == 0)
                    end
                end
            end
        end
        return n
    end
    local function stirs(rec, g)
        if still(rec, g) == 0 then return end
        rec.tried = rec.tried + 1
        rec.by = g.GetParentKey and read(rec, g, "GetParentKey") or rec.by
    end
    -- It has played to its end. What it leaves its frame with (the last one's end) is what the frame has when it's put back.
    local function settles(rec, g)
        if still(rec, g) == 0 then return end
        rec.ended = rec.ended + 1
        if not g.IsSetToFinalAlpha or read(rec, g, "IsSetToFinalAlpha") ~= true then return end
        local last, a = -1, nil
        for _, anim in ipairs(all(rec, g, "GetAnimations")) do
            local order = rec.anims[anim] and read(rec, anim, "GetOrder")
            if finite(order) and order >= last then last, a = order, rec.anims[anim][2] end
        end
        if a then rec.alpha = a end
    end
    local function hush(name, rec)
        for _, g in ipairs(all(rec, rec.frame, "GetAnimationGroups")) do
            if still(rec, g) > 0 and world.plays and not listened[g] then
                listened[g] = true
                local function when(fn)
                    return function()
                        local now = changed[name]
                        if now and now.frame == rec.frame and not now.given then one(fn, now, g) end
                    end
                end
                local ok, err = pcall(world.plays, g, when(stirs), when(settles))
                if not ok then rec.failed = rec.failed or {}; rec.failed.HookScript = { n = 1, err = tostring(err) } end
            end
        end
    end
    -- As they were. (An end the game has set since is the game's.)
    local function loud(rec)
        for anim, was in pairs(rec.anims) do
            if read(rec, anim, "GetFromAlpha") == 0 then call(rec, anim, "SetFromAlpha", was[1]) end
            if read(rec, anim, "GetToAlpha") == 0 then call(rec, anim, "SetToAlpha", was[2]) end
        end
        rec.anims = {}
    end

    -- The mouse of one frame off, how it was kept (clicks and hovering apart: a buff on the game's target
    -- frame takes only hovering, and must not come back taking clicks).
    local function mouseOff(rec, fr)
        local click, motion
        if fr.IsMouseClickEnabled and fr.IsMouseMotionEnabled then
            click, motion = read(rec, fr, "IsMouseClickEnabled") == true, read(rec, fr, "IsMouseMotionEnabled") == true
        else
            click = read(rec, fr, "IsMouseEnabled") == true
            motion = click
        end
        if not (click or motion) then return end
        local was = rec.mouse[fr]
        if was then was[1], was[2] = was[1] or click, was[2] or motion else rec.mouse[fr] = { click, motion } end
        call(rec, fr, "EnableMouse", false)
    end
    local function mouseBack(rec)
        for fr, was in pairs(rec.mouse) do
            if fr.SetMouseClickEnabled and fr.SetMouseMotionEnabled then
                call(rec, fr, "SetMouseClickEnabled", was[1])
                call(rec, fr, "SetMouseMotionEnabled", was[2])
            else
                call(rec, fr, "EnableMouse", true)
            end
        end
        rec.mouse = {}
    end

    -- The parts of a faded frame: their mouse off, and one that takes no notice of its parent's alpha
    -- brought back in line. skip: frames with a say of their own (kept, or faded by name).
    local function kidsOf(fr) return { fr:GetChildren() } end
    local function parts(rec, fr, skip, level)
        if level > F.LEVELS or not fr.GetChildren then return end
        local ok, kids = pcall(kidsOf, fr)
        if not ok then return end
        for _, c in ipairs(kids) do
            local okF, no = true, false
            if type(c) == "table" and c.IsForbidden then okF, no = pcall(c.IsForbidden, c) end
            if type(c) == "table" and okF and not no and not skip[c] then
                mouseOff(rec, c)
                if c.IsIgnoringParentAlpha and read(rec, c, "IsIgnoringParentAlpha") == true then
                    rec.loose[c] = true
                    call(rec, c, "SetIgnoreParentAlpha", false)
                end
                parts(rec, c, skip, level + 1)
            end
        end
    end

    -- The game (or anyone) gave a faded frame an alpha: remembered, for when it is put back, and undone.
    local function given(name, fr, a)
        local rec = changed[name]
        if own or not rec or rec.frame ~= fr then return end
        if rec.given then                  -- (given back: what the game does with it counts)
            a = safe(a)
            if finite(a) and not rec.mixin then rec.alpha = a end
            return
        end
        if rec.mixin then
            -- A SetAlpha of the frame's own: what it was given is not the frame's alpha. Only what it did to that counts.
            a = read(rec, fr, "GetAlpha")
            if a == 0 then return end
        else
            a = safe(a)
        end
        if finite(a) then rec.alpha = a end
        if a ~= 0 then
            local who = rec.back < F.WHO and world.who and world.who() or nil
            putBack(rec, "by a SetAlpha call" .. (who and (" from " .. who) or ""))
            away(rec)
        end
    end

    local function fade(name, fr)
        local rec = { frame = fr, mouse = {}, loose = {}, anims = {}, back = 0, showing = 0, tried = 0, ended = 0 }
        local a = read(rec, fr, "GetAlpha")
        rec.alpha = finite(a) and a or 1
        changed[name] = rec
        -- (Asked once a frame, before the hook: its wrapper would read as a method of the frame's own.)
        if hooked[fr] == nil then hooked[fr] = native(fr, "SetAlpha") ~= fr.SetAlpha and "mixin" or "plain" end
        rec.mixin = hooked[fr] == "mixin"
        if world.hook and not listened[fr] then
            listened[fr] = true
            local ok, err = pcall(world.hook, fr, function(_, alpha) given(name, fr, alpha) end)
            if not ok then rec.failed = { hook = { n = 1, err = tostring(err) } } end
        end
        away(rec)
        hush(name, rec)
        mouseOff(rec, fr)
    end
    local function partsBack(rec) for c in pairs(rec.loose) do call(rec, c, "SetIgnoreParentAlpha", true) end end
    local function restore(name)
        local rec = changed[name]
        if not rec.given then             -- (else it has been since, and what the game did with it in the meantime counts)
            loud(rec)
            setAlpha(rec, rec.alpha)
        end
        mouseBack(rec)
        partsBack(rec)
        changed[name] = nil
    end

    -- Is one of the frames fr sits in faded?
    local function inside(fr, roots)
        for _ = 1, F.LEVELS do
            local ok, up = pcall(function() return fr:GetParent() end)
            if not ok or type(up) ~= "table" then return false end
            if roots[up] then return true end
            fr = up
        end
        return false
    end

    -- (26.53.259) Whose parts are gone through now, of those asked away with their parts. deep: true: all; "fight": those that came up since
    -- their last look, then the longest ago, while there's time, and one never looked at whatever the time; 1 and up: that share of them.
    local function up(rec) return read({}, rec.frame, "IsVisible") == true end
    local function theirParts(deep, skip)
        if not deep then return end
        local list = {}
        for n, rec in pairs(changed) do if F.Wanted(askers, n, "deep") then list[#list + 1] = { name = n, rec = rec } end end
        table.sort(list, function(a, b) return a.name < b.name end)
        local t0
        if deep == "fight" then
            for _, e in ipairs(list) do
                local at = e.rec.partsAt
                e.first = at == nil and 0 or up(e.rec) and not e.rec.wasUp and 1 or 2
                e.at = at or 0
            end
            table.sort(list, function(a, b)
                if a.first ~= b.first then return a.first < b.first end
                if a.at ~= b.at then return a.at < b.at end
                return a.name < b.name
            end)
            t0 = world.ms and world.ms()
        end
        for i, e in ipairs(list) do
            local now = deep == true or deep == "fight" and (e.first == 0 or not t0 or world.ms() - t0 < F.FIGHT_MS)
                or type(deep) == "number" and F.Share(i) == deep or e.rec.partsAt == nil
            if now then
                e.rec.partsAt, e.rec.wasUp = looks, up(e.rec)
                one(parts, e.rec, e.rec.frame, skip, 1)
            end
        end
    end
    -- The same way for what help tips hang from. -> the frames to go through, and how (HelpTips.lua, F.Look): nil: none now
    local function tipsIn(deep, frames)
        if deep == true then return frames, "all" end
        if deep == 0 then return frames, "beside" end
        if type(deep) ~= "number" then return frames, nil end
        local mine = {}
        for i, fr in ipairs(frames) do if F.Share(i) == deep then mine[#mine + 1] = fr end end
        return mine, "inside"
    end

    -- Everything as asked now. Out of a fight only (else it waits). deep: the parts too: true: all; "fight": what there's time for;
    -- 0 to F.DEEP - 1: that share of them (0: what stands beside them, for help tips). nil: none.
    function K.Apply(deep)
        if world.fight() then K.waiting = true; return false end
        K.waiting = false
        local names, keeps = {}, {}
        for _, a in pairs(askers) do
            for _, n in ipairs(a.names or {}) do names[n] = true end
            for _, n in ipairs(a.keep or {}) do keeps[n] = true end
        end
        for n in pairs(changed) do names[n] = true end
        for n in pairs(kept) do keeps[n] = true end
        local held
        if world.held and next(names) then
            local stays = {}
            for n in pairs(keeps) do
                local fr = F.Wanted(askers, n, "keep") and not F.Wanted(askers, n) and frameOf(n)
                if fr then stays[fr] = true end
            end
            local frames = {}
            local order = {}
            for n in pairs(names) do order[#order + 1] = n end
            table.sort(order)
            for _, n in ipairs(order) do frames[#frames + 1] = changed[n] and changed[n].frame or frameOf(n) end
            one(function() held = world.held(stays, tipsIn(deep, frames)) end)   -- (an error there: no tip is known of, and the frames go on)
        end
        K.spared = {}
        for n in pairs(names) do
            local fr = frameOf(n)
            local want = F.Wanted(askers, n)
            local stands = changed[n] and changed[n].frame or fr
            if want and held and stands and held[stands] then want, K.spared[n] = false, true end
            local step = F.Step(want, changed[n] ~= nil)
            -- (26.53.171) Each by itself: one that errors doesn't leave the frames after it out of sight.
            if step == "restore" then one(restore, n) elseif step == "fade" and fr then one(fade, n, fr)
            elseif want and changed[n] and changed[n].given then changed[n].given = nil; away(changed[n]); hush(n, changed[n]) end
        end
        local roots, skip = {}, {}
        for _, rec in pairs(changed) do roots[rec.frame] = true; skip[rec.frame] = true end
        for n in pairs(keeps) do one(function()
            local fr = kept[n] and kept[n].frame or frameOf(n)
            local want = fr ~= nil and fr.SetIgnoreParentAlpha ~= nil and F.Wanted(askers, n, "keep") and not changed[n] and inside(fr, roots)
            if want and not kept[n] then
                local rec = { frame = fr }
                rec.was = read(rec, fr, "IsIgnoringParentAlpha") == true
                kept[n] = rec
                call(rec, fr, "SetIgnoreParentAlpha", true)
            elseif kept[n] and not want then
                call(kept[n], fr, "SetIgnoreParentAlpha", kept[n].was)
                kept[n] = nil
            end
        end) end
        for _, rec in pairs(kept) do skip[rec.frame] = true end
        if deep then for _, rec in pairs(changed) do one(mouseOff, rec, rec.frame) end end
        theirParts(deep, skip)
        -- An asker that wants nothing faded any more is forgotten.
        for k, a in pairs(askers) do if not a.on then askers[k] = nil end end
        return true
    end

    -- key: who asks (one per feature); names: the game frames' global names; on: fade them or not;
    -- opts.deep: their parts too; opts.keep: names of parts that stay. -> true when done, false: after the fight.
    -- (26.53.259) Asked the same again, with nothing waiting: nothing to do. Flow's unit frames ask each time anything about them changes.
    local function same(a, b)
        if a == b then return true end
        if not a or not b or #a ~= #b then return false end
        for i, n in ipairs(a) do if b[i] ~= n then return false end end
        return true
    end
    function K.Set(key, names, on, opts)
        names = names or {}
        local was = askers[key]
        if was and was.on and on and not K.waiting and not world.fight() and same(was.names, names) and (was.deep ~= nil) == (opts ~= nil and opts.deep and true or false)
            and same(was.keep or {}, opts and opts.keep or {}) then return true end
        askers[key] = { names = names, on = on and true or false, deep = opts and opts.deep and names or nil,
            keep = opts and opts.keep or nil }
        return K.Apply(true)
    end

    -- In sight now, whatever nobody asks away any more, with its parts. One that sits in a frame that stays away (your pet's in
    -- yours) is let show by itself: its own alpha alone would leave it as unseen as the frame round it.
    local function sight()
        local roots = {}
        for n, rec in pairs(changed) do if F.Wanted(askers, n) then roots[rec.frame] = true end end
        for n, rec in pairs(changed) do
            if not F.Wanted(askers, n) then
                rec.given = true
                loud(rec)
                setAlpha(rec, rec.alpha)
                one(partsBack, rec)
                if not kept[n] and inside(rec.frame, roots) then
                    kept[n] = { frame = rec.frame, was = read(rec, rec.frame, "IsIgnoringParentAlpha") == true }
                    call(kept[n], rec.frame, "SetIgnoreParentAlpha", true)
                end
            end
        end
    end
    -- (26.53.171) Given back, whatever went wrong with what stood in for them: back in sight at once, in a fight too (an alpha
    -- may change in one), and the mouse with them, which waits for the end of a fight. key: who asked (nil: everyone).
    -- only: just these names of its (one frame of several broke); the asker leaves them out the next time it asks.
    function K.Give(key, only)
        local a = key and askers[key]
        if a and only then
            local gone, names, keep = {}, {}, {}
            for _, n in ipairs(only) do gone[n] = true end
            for _, n in ipairs(a.keep or {}) do keep[#keep + 1] = n end
            -- (Kept from now on, for one that sits in a frame that stays away.)
            for _, n in ipairs(a.names) do local list = gone[n] and keep or names; list[#list + 1] = n end
            a.names, a.deep, a.keep = names, a.deep and names, keep
        elseif key then askers[key] = nil else wipe(askers) end
        sight()
        return K.Apply(true)
    end

    -- One look at every faded frame (the timer): one that shows again is put away again, in a fight too, and
    -- one that keeps showing goes on the problems list, once. Showing is by what is drawn (26.52.24): up, and not
    -- inside a frame that is itself away; the game not saying how it is drawn counts as seen. Out of a fight also:
    -- a frame the game made since (its raid-style party frame), and now and then the parts.
    function K.Look()
        looks = looks + 1
        for n, rec in pairs(changed) do
            local a = read(rec, rec.frame, "GetAlpha")
            if rec.given then
                rec.showing = 0
            elseif finite(a) and a > F.SEEN then
                local drawn = read(rec, rec.frame, "GetEffectiveAlpha")
                local seen = read(rec, rec.frame, "IsVisible") == true and not (finite(drawn) and drawn <= F.SEEN)
                rec.showing = seen and rec.showing + 1 or 0
                -- (Not through SetAlpha, or the hook would have had it: an animation that's over, made since the last look for them. One whose
                -- alpha never followed Flow's call wasn't put back by anything.)
                if not rec.deaf then putBack(rec, "with no SetAlpha call seen") end
                away(rec)
            else
                rec.showing = 0
                if a == nil then setAlpha(rec, 0) end   -- (a value the game hides)
            end
            if looks % F.DEEP == 0 and not rec.given then hush(n, rec) end   -- (one made since)
            if rec.showing >= F.SHOWS and not rec.noted then
                rec.noted = true
                if world.note then
                    world.note(n, rec.failed and rec.failed.SetAlpha and "SetAlpha was refused"
                        or rec.deaf and "its alpha doesn't follow SetAlpha" or "it was put back again and again")
                end
            end
        end
        if not world.fight() then K.Apply(looks % F.DEEP) end
    end

    function K.Busy() return next(askers) ~= nil or next(changed) ~= nil end

    -- The frames Flow has faded now (for the tests and the diagnostics).
    function K.Changed()
        local out = {}
        for n in pairs(changed) do out[#out + 1] = n end
        table.sort(out)
        return out
    end

    -- The frames asked away that are left in sight, a help tip hanging from them.
    function K.Spared()
        local out = {}
        for n in pairs(K.spared) do out[#out + 1] = n end
        table.sort(out)
        return out
    end

    -- How one frame stands, in words: for the diagnostics. "PlayerFrame: alpha 0.00, mouse off, hidden by Flow
    -- (9 parts), put back by the game 2 times".
    function K.Say(name)
        local fr = frameOf(name)
        if not fr then return name .. ": not on this client" end
        local quiet = {}
        local a, e = read(quiet, fr, "GetAlpha"), read(quiet, fr, "GetEffectiveAlpha")
        local rec, keep = changed[name], kept[name]
        local out = { string.format("alpha %s (drawn at %s)", finite(a) and string.format("%.2f", a) or "can't tell",
            finite(e) and string.format("%.2f", e) or "can't tell"),
            "mouse " .. (read(quiet, fr, "IsMouseEnabled") == true and "on" or "off"),
            read(quiet, fr, "IsVisible") == true and "up" or "not up" }
        if rec then
            local n = 0
            for _ in pairs(rec.mouse) do n = n + 1 end
            local ends = 0
            for _ in pairs(rec.anims) do ends = ends + 1 end
            out[#out + 1] = string.format("%s (mouse off on %d), put back by the game %d time(s)%s%s%s%s",
                rec.given and "given back, its clicks when the fight is over" or "hidden by Flow", n, rec.back,
                rec.how and (", last " .. rec.how) or "", rec.mixin and ", has a SetAlpha of its own" or "",
                rec.deaf and ", its alpha doesn't follow SetAlpha" or "", rec.noted and ", KEEPS SHOWING" or "")
            if ends > 0 or rec.tried > 0 then
                out[#out + 1] = string.format("%d animation(s) of its own %s, tried to show it %d time(s)%s, played to the end %d", ends,
                    rec.loud and "NOT KEPT AT 0" or "kept at 0", rec.tried, rec.by and (", last " .. tostring(rec.by)) or "", rec.ended)
            end
        elseif keep then
            out[#out + 1] = "kept by Flow, though the frame it sits in is hidden"
        elseif K.spared[name] then
            out[#out + 1] = "left in sight: a help tip hangs from it"
        else
            out[#out + 1] = "left alone"
        end
        for method, f in pairs((rec or keep or {}).failed or {}) do
            out[#out + 1] = string.format("%s failed %d time(s): %s", method, f.n, f.err)
        end
        return name .. ": " .. table.concat(out, ", ")
    end
    return K
end

-------------------------------------------------------------------------------
-- The one the game's frames go through
-------------------------------------------------------------------------------
function F.Plays(group, starts, ends) group:HookScript("OnPlay", starts); group:HookScript("OnFinished", ends) end
local real = F.New({
    get = function(name) return _G[name] end,
    fight = function() return InCombatLockdown() and true or false end,
    hook = function(frame, fn) hooksecurefunc(frame, "SetAlpha", fn) end,
    plays = F.Plays,
    who = function() return debugstack and F.Caller(debugstack(2)) or nil end,
    ms = debugprofilestop,
    held = function(stays, frames, how)
        if how then ns.helpTips.finder.Look(frames, how) end
        local tips = ns.helpTips.Now()
        return tips and #tips > 0 and ns.helpTips.Held(tips, stays) or nil
    end,
    slip = function(err) ns.fallBack.Slip("game frames", err) end,
    note = function(name, why)
        if ns.problems then ns.problems.Note("game frame", name, "should be out of sight while Flow stands in for it, and kept showing: " .. why) end
    end,
})
F.Changed, F.Say, F.Spared = real.Changed, real.Say, real.Spared

-- The timer runs only while something is faded.
local ticker
local function timer()
    if real.Busy() and not ticker then
        ticker = ns.perf and ns.perf.Every and ns.perf.Every(F.EVERY, "game frames kept away", function()
            ns.fallBack.Run("game frames", real.Look)
            timer()
        end) or nil
    elseif ticker and not real.Busy() then
        ticker:Cancel()
        ticker = nil
    end
end
-- (26.53.171) When the keeping away itself goes wrong, every frame of the game's is back, beside Flow's own.
ns:Register("fallBack", "game frames", {
    words = "Flow had an error keeping the game's own frames out of sight, so they're all back. /reload tries Flow's again.",
    back = { { "every frame in sight", function() F.Give() end, fight = true } },
})
function F.Set(key, names, on, opts)
    local done = real.Set(key, names, on and not ns.fallBack.IsDown("game frames"), opts)
    timer()
    return done
end
-- What a feature calls as it falls back (a `back` step with fight = true). key: its own (nil: all); only: just these
-- names of its. -> done, or waits for the fight's end
function F.Give(key, only)
    local done = real.Give(key, only)
    timer()
    return done
end

ns:On("PLAYER_REGEN_ENABLED", function() if real.Busy() then real.Apply("fight"); timer() end end)
-- The last moment the mouse of a secure frame may change: whoever joined, or was targeted, since the last look.
ns:On("PLAYER_REGEN_DISABLED", function() if real.Busy() then real.Apply("fight") end end)
