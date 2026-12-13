-- Self-tests for Flow's unit frames (Modules/UnitFrames.lua).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)). Only the pure parts are
-- tested: the frames themselves are secure buttons, made out of combat, and are not touched.
-- Saved settings they change are put back.

local _, ns = ...

local function withScreen(fn)
    local screen = ns.db.screen
    local keys = { "unitFrames", "unitFrameLocked", "unitFrameStock", "unitFrameText", "unitFrameScale" }
    local saved = {}
    for _, k in ipairs(keys) do saved[k] = screen[k] end
    local ok, err = pcall(fn, screen)
    for _, k in ipairs(keys) do screen[k] = saved[k] end
    if not ok then error(err, 0) end
end

ns:Register("test", "unitframes: numbers, fullness and the words on the bar", function(t)
    local UF = ns.unitFrames
    t:eq(UF.Short(999), "999", "a small number as it is")
    t:eq(UF.Short(1234), "1.2k", "thousands, one decimal")
    t:eq(UF.Short(25000), "25k", "ten thousand and more: no decimal")
    t:eq(UF.Short(1500000), "1.5m", "millions")
    t:eq(UF.Short(nil), nil, "nothing to say for a number the game hides")
    t:eq(UF.Short("x"), nil, "or one that isn't a number")
    t:near(UF.Frac(50, 200), 0.25, 0.0001, "a quarter full")
    t:eq(UF.Frac(300, 200), 1, "never more than full")
    t:eq(UF.Frac(-5, 200), 0, "never less than empty")
    t:eq(UF.Frac(5, 0), nil, "no maximum: no fullness")
    t:eq(UF.Frac(nil, 10), nil, "hidden: no fullness")
    t:eq(UF.HealthText(500, 2000, "both"), "500 / 2000", "both: current / maximum")
    t:eq(UF.HealthText(1500, 20000, "both"), "1.5k / 20k", "both, shortened")
    t:eq(UF.HealthText(500, 2000, "percent"), "25%", "percent")
    t:eq(UF.HealthText(1500, 2000, "current"), "1.5k", "current")
    t:eq(UF.HealthText(500, 2000, "none"), nil, "none: no text")
    t:eq(UF.HealthText(nil, nil, "both"), nil, "hidden numbers: no text")
    t:eq(UF.HealthText(500, 2000, "both", "Dead"), "Dead", "a state replaces the numbers")
    t:eq(UF.StateText(false, false, true), "Offline", "offline first")
    t:eq(UF.StateText(true, true, false), "Ghost", "then a ghost")
    t:eq(UF.StateText(true, false, false), "Dead", "then dead")
    t:eq(UF.StateText(false, false, false), nil, "alive: nothing")
    t:eq(UF.NameLine("Zen-Tao", 35), "35 Zen-Tao", "level, then name")
    t:eq(UF.NameLine("Boss", -1), "?? Boss", "a skull is ??")
    t:eq(UF.NameLine("Rat", nil), "Rat", "no level: the name")
    t:eq(UF.NameLine(nil, 5), "", "no name: nothing")
end)

ns:Register("test", "unitframes: colours by class, by reaction, by power", function(t)
    local UF = ns.unitFrames
    local r, g, b = UF.ReactionColor(1)
    t:ok(r > g and r > b, "hostile is red")
    r, g, b = UF.ReactionColor(4)
    t:ok(r > 0.8 and g > 0.8 and b < 0.5, "neutral is yellow")
    r, g, b = UF.ReactionColor(6)
    t:ok(g > r and g > b, "friendly is green")
    r, g, b = UF.ReactionColor(nil)
    t:ok(r == g and g == b, "a reaction the game hides: grey")
    r, g, b = UF.NameColor(false, "PALADIN", 6)
    local fr, fg, fb = UF.ReactionColor(6)
    t:ok(r == fr and g == fg and b == fb, "not a player: by reaction, whatever the class")
    if RAID_CLASS_COLORS and RAID_CLASS_COLORS.PALADIN then
        r, g, b = UF.NameColor(true, "PALADIN", 1)
        local c = RAID_CLASS_COLORS.PALADIN
        t:ok(r == c.r and g == c.g and b == c.b, "a player: the class's colour")
    end
    r, g, b = UF.PowerColor(0)
    t:ok(b > r and b > g, "mana is blue")
    r, g, b = UF.PowerColor(1)
    t:ok(r > g and r > b, "rage is red")
    r, g, b = UF.PowerColor(99)
    t:ok(r and g and b, "a power it doesn't know still has a colour")
    local mr, _, mb = UF.DebuffColor("Magic")
    t:ok(mb > mr, "magic is blue")
    local dr, dg = UF.DebuffColor(nil)
    t:ok(dr > dg, "a debuff with no kind: red")
end)

ns:Register("test", "unitframes: which auras are drawn, and where each frame stands", function(t)
    local UF = ns.unitFrames
    local list = {
        { icon = 1, mine = false }, { icon = 2, mine = true }, { icon = nil, mine = true },
        { icon = 4, mine = false }, { icon = 5, mine = true },
    }
    local picked = UF.PickAuras(list, 3)
    t:eq(#picked, 3, "at most the room there is")
    t:eq(picked[1].icon .. "," .. picked[2].icon .. "," .. picked[3].icon, "2,5,1", "yours first, then the game's order; none without an icon")
    t:eq(#UF.PickAuras(nil, 3), 0, "no list: none")
    t:eq(#UF.PickAuras({}, 3), 0, "an empty list: none")
    local p = UF.Place("player", nil)
    t:eq(p[1], "CENTER", "a frame with nothing saved: its first place")
    t:eq(p[3], UF.DEFAULTS.player[2], "its first x")
    p = UF.Place("player", { "TOPLEFT", "TOPLEFT", 10, -20 })
    t:eq(p[1] .. p[2] .. p[3] .. p[4], "TOPLEFTTOPLEFT10-20", "what was saved")
    p = UF.Place("player", { "TOPLEFT", "TOPLEFT", "x", -20 })
    t:eq(p[1], "CENTER", "a saved place that is damaged: the first place")
    t:eq(UF.Place("nobody", nil), nil, "a unit it has no frame for: no place")
    t:eq(UF.SizeKey("party3"), "party", "party members share a size")
    t:eq(UF.SizeKey("target"), "target", "the others each have their own")
    for _, unit in ipairs(UF.UNITS) do
        t:ok(UF.SIZE[UF.SizeKey(unit)] ~= nil, unit .. ": has a size")
        t:ok(UF.Place(unit, nil) ~= nil, unit .. ": has a first place")
    end
end)

ns:Register("test", "unitframes: off until switched on; the settings read back", function(t)
    local UF = ns.unitFrames
    withScreen(function(screen)
        screen.unitFrames = nil
        t:ok(not UF.Enabled(), "off until switched on")
        screen.unitFrames = true
        t:ok(UF.Enabled(), "on when switched on")
        screen.unitFrameLocked = nil
        t:ok(UF.Locked(), "locked unless unlocked")
        screen.unitFrameLocked = false
        t:ok(not UF.Locked(), "unlocked when asked")
        screen.unitFrameStock = nil
        t:ok(UF.StockHidden(), "the game's own frames hidden unless asked to stay")
        screen.unitFrameStock = false
        t:ok(not UF.StockHidden(), "they stay when asked")
        screen.unitFrameText = nil
        t:eq(UF.TextMode(), "both", "text: both by default")
        screen.unitFrameText = "percent"
        t:eq(UF.TextMode(), "percent", "text: what was chosen")
        screen.unitFrameText = "nonsense"
        t:eq(UF.TextMode(), "both", "text: a mode it doesn't know is both")
        screen.unitFrameScale = 5
        t:eq(UF.Scale(), 2, "the scale is kept in range")
        screen.unitFrameScale = nil
        t:eq(UF.Scale(), 1, "the scale is 1 unless chosen")
    end)
end)
