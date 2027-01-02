# Working on Flow (for Claude and other AI assistants)

Flow is a World of Warcraft: Forever addon (Lua 5.1, interface 16001): a levelling companion
with a rotation helper, route planner and arrow, gear scoring, bag sorting and profession
plans. Read [README.md](README.md) for what it does and
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how it's built. Auction-house and gold-making
work (what's been learned, the experiments running, the data sources) is in
[docs/TRADING.md](docs/TRADING.md): read it before changing Flow Auctions, Flow Trader or the ledger,
and add what you learn.

## The one design rule

**Extend by registering, don't edit the core.** `Core.lua` has registries
(`ns:Register(kind, key, value)`, `ns:Get`, `ns:Each`). New classes, rotations, advisors,
route goals, profession guides, item sources, gear analyzers, setup rows and tests are new
registrations, usually in a new file listed in `Flow.toc`. The table of registry kinds is in
`docs/ARCHITECTURE.md`. If a change seems to need edits all over the core, look for the
registry first, or add one.

**An error of Flow's never leaves the player without what the game gives them** (26.53.171). Whatever hides, moves, switches off or
replaces something of the game's, or takes a key, comes with its way back: a `fallBack` registration, its work run through
`ns.fallBack` (`Modules/FallBack.lua`), and a test that breaks it on purpose and finds the game's part there
(`Modules/Tests/FallBack.lua`). How: docs/ARCHITECTURE.md, "Falling back to the game". Never a bare `pcall` round such work: it hides the error and gives nothing back.

## Map of the code

| Path | What |
|---|---|
| `Flow.toc` | Load order. Every new file must be listed here or WoW never loads it. |
| `Core.lua` | Event bus (`ns:On`), registries, saved data (`ns:OnLoad`), `/flow` commands (`ns.commands.x`). |
| `Classes/<Class>/` | Class data, trainer spells, rotation. Paladin and Druid so far, read from the game; the other seven have first guesses in `Classes/ClassData.lua`, `ClassSpells.lua` and `Others/Rotations.lua` (marked untested). A class folder of your own is a great first contribution. |
| `Modules/Rotation/` | Rotation engine, cast button/key, Flow Cast Bar (`CastBar.lua`), the Forever API shims (`Compat.lua`, `ns.api`). |
| `Modules/Nav/` | Route: goals (`Goals.lua`), planner, arrow and panels (`Nav.lua`), world map (`MapOverlay.lua`), tracker. |
| `Modules/Crafting/` | Profession guides, recorded recipes, skill plans that become route steps. |
| `Modules/Gear/`, `Modules/Items/` | Gear scores per role, bag icons, selling, keep reasons. |
| `Modules/Advisor/` | The advice list. |
| `Modules/Quests/` | Quest data read from Questie at runtime, auto accept and turn-in, Flow Quest Log, escorts, repeatables, quest items. |
| `Modules/Frames/` | Flow Unit Frames: what can be chosen, the full look, the areas of buffs and debuffs, the buffs you give, the raid's groups, the page (`Modules/UnitFrames.lua` makes the secure buttons). |
| `Modules/Fight/` | What each fight records: the profiler, your casts beside the advice, kill speed. |
| `Modules/*.lua` | The rest, one view or feature a file: Settings, Setup, Edit Mode, Windows, Theme, Meters, Deaths, Talents, Professions, Feedback, Share, Problems, Diag. |
| `Learned/` | Data shared by players or generated, never hand-edited: `Places.lua`, `Facts.lua`, `Recipes.lua`, `CombatLog.lua`. |
| `Modules/UI/` | Flow's own UI parts (`ns.ui`): the text box, rows you drag. Read [docs/UI.md](docs/UI.md) before making a window. |
| `Modules/Tests.lua`, `Modules/Tests/` | Self-tests: the first file and one file an area beside it. |
| `FlowPrices/` | A second add-on, loaded on demand: only its saved data, the auction price history (`FlowPricesDB`, 0.35.772). `Modules/Items/Auction.lua` loads it at the auction house and Flow's price views, never at a reload; Flow's own data keeps the latest price per item. Linked into the game by `tools\link-dev.ps1`, zipped beside `Flow/` by `package.ps1`. |
| `tools/` | PowerShell: read the in-game diagnostics, look at the game's window, analyse combat logs, package a release, link a developer install (`link-dev.ps1`), render the CurseForge graphics, save the day's public auction prices (`save-prices.ps1`), try ways of turning walked trails into paths offline (`path-lab.ps1`), see where trails cross without meeting, by Flow's own rule (`trail-levels.ps1`). |

## Testing: there is no Lua interpreter, tests run in the game

- Add a test for every behaviour you change: `ns:Register("test", "area: what it checks", function(t) ... end)`
  in `Modules/Tests.lua`, using `t:ok(cond, msg)`, `t:eq(a, b, msg)`, `t:near(a, b, tol, msg)`, `t:runs(msg, fn, ...)`
  (it says the error; `t:ok(pcall(fn))` throws it away).
  Restore any saved data you change inside a test: the verdicts on your bags from before a test are put
  back after it (0.35.947, `D.TestKeep` / `D.TestBack`), so a test that leaves a setting changed leaves them wrong.
  The route you're in the middle of (a trip, picks, a custom route, hidden steps, the crossings) is put aside for every test and back after it
  (26.53.12, `Modules/TestAside.lua`): register new state of that kind as a `testAside`. So is how they've folded the Flow Router, the dungeon runs they've ticked (26.53.77), and
  what a test notes with `ns.problems.Note` stays off their list (26.53.49).
  Compare a frame's size with `t:near`, never `==`: the game gives it back a hair off at most screens' scale.
  A test starts standing still in no form, on foot, not hidden or eating (26.53.43, `ns.buffCycle.stand`; nil there asks the game): the buffs' own rule only.
  The keys Flow has bound, and buttons 3 and 4 on the screen, are put back after every test, and the run names the test that changed them
  (26.53.48): bind only through `ns.binds` (`Modules/Rotation/Binds.lua`; lint refuses the game's own calls elsewhere).
  Mana, being dead, a group and their level are still the player's: stand in for Flow's own function (`E.ManaShare`, `DL.Ghost`, `FN.Level`).
  So are the size and place of a frame already made: lay it out again once their choices are aside (26.53.309, `CastPlay` in `Modules/Tests/CastBar.lua`), and a stand-in that something is anchored to is a real frame.
  A test also starts outside, wherever the player is (26.53.27): Flow asks "in a dungeon?" only through `ns.inside.Where()` / `ns.inside.Info()`
  (`Modules/Inside.lua`; lint refuses the game's own calls elsewhere), and a test that wants a dungeon stands in `ns.inside.stand`.
  And it starts with nothing held down (26.53.80): ask for Ctrl, Shift, Alt, a mouse button or a modified click only through `ns.hands` (`Modules/Hands.lua`; lint refuses the game's own calls elsewhere);
  a test that wants one held puts it in `ns.hands.stand`.
  And it starts standing still on the ground (26.53.149): ask for a flight, flying, a mount, swimming or your speed only through `ns.going` (`Modules/Going.lua`; lint refuses the game's own calls elsewhere);
  a test that wants one puts it in `ns.going.stand` (`{ flight = true, speed = 30 }`).
  Whether the game shows friends' nameplates (players, the people of a town) is asked and set only through `ns.friendPlates` (26.53.192, `Modules/FriendPlates.lua`; lint refuses the settings' names elsewhere);
  a test starts with a game that doesn't say, and puts what it wants in `ns.friendPlates.stand`.
  Whether enemies' nameplates push each other away is `ns.plateApart`'s in the same way (26.53.238, `Modules/PlateApart.lua`, `ns.plateApart.stand`).
  It starts with the three roles every class has (26.53.179, `Modules/Roles.lua`): a druid's Balance and a shaman's Elemental are put aside, and a test about them plays or ticks them itself.
  And with the usual "Keep set for" ticks in the usual order (26.53.181, `Modules/Gear/KeepSets.lua`), not the player's: every spec of the class but that fourth, so for most classes more than one counts. A test that needs to know which specs count says them (`{ "dps", "tank" }`, with `placed` and `main` for an order of your own; 26.53.184).
  None of the player's choices for the buttons is there either, nor their "Use Flow's choices" for a situation (26.53.218, `Modules/Rotation/Situations.lua`): a test puts its own in `ns.db.buttonPins` and `ns.db.buttonSit`.
  It goes by the usual choices for the professions, not the player's (26.53.115, `PC.SAVED` in `Modules/Crafting/ProfChoice.lua`): a test about an aim, a buying tick, the plan or professions mode sets its own.
  How near somebody is, is asked only through `ns.howNear.Within` (26.53.281, `Modules/HowNear.lua`; lint refuses the game's own call elsewhere): in a fight the game forbids it about anybody but an enemy, and blocks Flow.
  Nobody is typing in it either (26.53.114): a window that waits for a key, and "is the player typing?", go through `ns.ui.CatchKeys` / `ns.ui.Typing` (`Modules/UI/KeyCatch.lua`, docs/UI.md; lint refuses the game's own calls elsewhere). A made-up quest's number is one nobody has done (900001 and up, 26.53.146: quest 900 is a real one), and what's asked of it (`InLog`, `IsCompleted`) is stood in. A made-up spot that must be on no open map has a map number of its own and no world place: the map last opened may well have that place on it.
  Start a name with its area and a colon: the run's time is told by area ("by area" under "slowest tests").
- Tests run at a `/reload` until a version has been tested whole, and with `/flow test`. (26.52.104) A reload runs at most
  **1.5 s** of them (it was 8 s): what failed last time first, then all the quick ones, then as many of the slow ones as fit, the
  longest since run first. So the first reload of a version tests most of it, and rarely all: the third line of the
  diagnostics says "tested whole" or how far it is, what's left, and the last version that was whole. **For a whole run ask the
  player to type `/flow test`**, then `/reload`: it does what's left while they play and says first how long it takes; a release needs one
  (docs/PUBLISHING.md). To test what you changed, `/flow test <words of its test's name>`. What failed is tried again by
  itself at the next reload, and one that passes then is named. Only "tests: N passed, 0 failed" is a whole run. The results are saved with the
  diagnostics snapshot, which you can read without asking the player to copy anything:
  `powershell -ExecutionPolicy Bypass -File tools\read-diag.ps1`. It finds the WoW folder and
  account by itself (override with `FLOW_WOW_DIR` / `FLOW_WOW_ACCOUNT`).
- **Keep a reload short.** "--- reload" (the last section, `Modules/ReloadTime.lua`) has the last ten, part by part, with and without
  tests, and whose the long frames after were. A test over 20 ms or a diagnostics section over 20 ms is on it or in "slowest tests":
  make it cheaper when you're there. What Flow does after a login stands in one line, a job at a time (26.53.54, `ns.startUp.Queue`, or
  `ns.perf.After`, which joins it): never a timer of its own for real work. What must work in the first frame, in a fight too, is a `firstUp`
  registration (docs/ARCHITECTURE.md, "What starts when"). While you play, all of Flow's background work shares 8 ms of a frame (26.53.66, `Modules/Turns.lua`,
  docs/ARCHITECTURE.md "Route refresh"): use `ns.perf.Spread`, `Later`, `Soon`, `NewTicker` or `SetOnUpdate` with a time, never `C_Timer.After(0, ...)`. "--- turns" counts the frames that had more. "--- pauses" has every long frame of the session and whose it was: read it each time.
- The saved file is written when the game reloads or logs out, so it shows the **previous**
  session. Ask the player to `/reload` (twice if you need the run that includes your change).
- Useful in game: `/console scriptErrors 1`, `/flow api` (which APIs this client has),
  `/flow rot why`, `/flow nav why`.
- With the repo junctioned into `Interface\AddOns\Flow`, `/reload` picks up edits.
- **A `/reload` is always enough. Never ask the player to restart the game.** WoW: Forever
  reads everything again on `/reload`: changed files, **new files** and the changed `Flow.toc`
  (older WoW clients needed a restart for a new file; this one doesn't). Checked on 2026-11-10:
  `Modules/Nav/RouterDock.lua` was added while the game ran and loaded at the next `/reload`
  (the game client hadn't been restarted). The self-test "core: a file added while the game
  runs loads on /reload" fails if that ever stops being true; only then say "restart".

## Looking at the game while it runs

The saved data only changes on `/reload`, and an add-on can't be asked anything from outside
the game (no sockets, no files: WoW's Lua can't host a service). To see how something looks
right now, take a picture of the game's window and read it:

    powershell -ExecutionPolicy Bypass -File tools\look.ps1
    powershell -ExecutionPolicy Bypass -File tools\look.ps1 -Crop "0.40,0.00,0.20,0.15"

It prints `LOOK <path> <width>x<height>`; open that file with the Read tool. `-Crop` (left, top,
width, height as shares of the window) gives a close look at one part at full size: use it for
small things (the arrow, a menu), which a whole 4K window shrinks too far to judge. `-Scale 0.5`
halves a whole-window picture.

- Only when the player asks you to look, or asked for a visual fix you can check this way.
  It's their screen: a window lying over the game (this app included) is in the picture too.
  The picture stays in `%TEMP%\flow-look`; don't copy it into the repo.
- It shows what's on screen, nothing more. What Flow is thinking is still in the diagnostics
  (`tools\read-diag.ps1`, after a `/reload`).
- Checked on 2026-11-13: the game runs as a borderless window and the capture reads fine.

## Checking the route against a plan of your own

Every diagnostics snapshot carries an export (`Modules/Export.lua`, the `E^...` lines): the
player's quests and objectives, professions, every step Flow knows of (on the route, locked,
hidden) with its place, the route in order, flight paths, nearby flight masters, and Flow
Improvements. After the player reloads:

    powershell -ExecutionPolicy Bypass -File tools\route-check.ps1

It plans the shortest walk through Flow's own steps (keeping what must come first), prints
both orders side by side with their straight-line yards, says what one use of the hearthstone
would save, and lists what has no step at all (a quest in the log, a flight master on the way,
an improvement). Use it whenever the player asks whether the route is right, and before
changing the planner: where Flow is longer, find the rule that made it so (a class quest
first, the zone first, a hub's quests picked up before leaving) and decide whether the rule
or the route is wrong. It doesn't weigh XP or know terrain; say so when you report.
Its last section, "Steps Flow can't place", sorts every locked step into expected ones (a
dungeon, a battleground, waiting for another step) and `TO FIX` / `CHECK` ones: each time
you run it, fix those (a missing source, a reason that reads wrong, a new kind of step) in
the same change, without being asked.
`-From file.txt` runs it on a file of export lines; `-Dump` prints the lines.

## "Watch Flow's in-game chat" (/si in game)

When the player asks you to watch the in-game chat (docs/ASK-CLAUDE.md), or pastes the connect
prompt that `/si` shows in game:

1. Start `powershell -ExecutionPolicy Bypass -File tools\claude-bridge.ps1` with your **Monitor**
   tool (timeout at the maximum; start it again each time it expires). It reads messages from
   Flow's coded screenshots as they're sent (no reload; it deletes them after) and from Flow's
   saved data at a reload, and marks Claude as connected for `/si`. Each stdout line is an event:
   - `READY ...`: it's watching. Tell the player to press Reload in Flow Chat (`/si`), then type
     `/si hello`.
   - `ASK <id> | <who> | <message>`: a message typed in game. Do what it asks in this repo, the
     way this file says (a change gets a test, lint, and on the maintainer's branch a version bump,
     changelog and commit; never push). Then answer it:
     `powershell -ExecutionPolicy Bypass -File tools\claude-bridge.ps1 -Reply <id> -Text "<answer>"`
     The answer shows in WoW's chat window: at most 3 short sentences, plain text, no markdown,
     and say whether they need to `/reload` to see a change (a `/reload` loads new files too:
     never say "restart WoW").
   - `INFO ...`: news about the bridge itself (a Flow screenshot it couldn't read, kept for a
     look). Usually nothing to do.
   - `UPDATE ...`: Flow was updated from GitHub (or an update is waiting). Nothing to do; the
     player was told in game.
   - `DEATH <id> | <who> | <summary> || <findings>`: the player died. Do a **post-mortem**: how
     could the target button have prevented it? Read `tools\read-diag.ps1` (the `[death]` lines
     for that death, which list what Flow suggested and what was cast, plus the `[heal]` and
     `[cast]` lines of that fight). Look for a heal that came late or not at all, a pull the key
     was locked to badly, a missing warning (too many mobs, an elite, out of mana), or a spell
     Flow didn't suggest. Make the improvement the way this file says (a test, lint, and on the
     maintainer's branch a version bump, changelog and commit; never push). Then tell the
     player in 1 or 2 sentences:
     `powershell -ExecutionPolicy Bypass -File tools\claude-bridge.ps1 -Note "Your death at 23:10: ... Flow now ..."`.
     If nothing would have helped, say so in the note.
2. On a clone that follows `main` (not the maintainer's branch), change files but don't commit or
   bump the version; offer to open a pull request (CONTRIBUTING.md).
3. Every answer is shown only after the player's next reload: **Reload** in Flow Chat (`/si`)
   does one, when they choose. WoW can't read files any other way. So say "press Reload" when
   there's something to see.

## "Share my Flow places" (send learned NPC spots to every Flow player)

Flow learns every NPC the player talks to (vendors, repair, trainers, flight masters, innkeepers,
bankers, auctioneers, quest givers) and mailboxes. A player can share those with everyone
(docs/SHARE-PLACES.md). When they ask you to:

1. In game they type `/flow places share`, then `/reload` (the game saves the list on reload).
2. Run `powershell -ExecutionPolicy Bypass -File tools\share-places.ps1` (`-DryRun` first if you
   like). It merges their list into `Learned\Places.lua` and says how many spots it added.
   Then `tools\share-facts.ps1` the same way: it merges the game facts their Flow learned (what
   class trainers teach and don't, where unplaced quests were done: `Modules/Facts.lua`) into
   `Learned\Facts.lua`. "No game facts shared" just means they have none yet.
   Then `tools\share-recipes.ps1`: it merges their recipe book (recipes seen whole in any
   profession window, with their materials) into `Learned\Recipes.lua`, and names any recipe
   whose materials differ from what Flow had: look at those before committing.
3. On a clone that follows `main`: a branch, commit only `Learned\Places.lua`,
   `Learned\Facts.lua` and `Learned\Recipes.lua`, and open a pull
   request to Perpetuator-LLC/flow-wow (CONTRIBUTING.md). Data-only pull requests need **no version
   bump and no CHANGELOG entry**. On the maintainer's branch: commit it with the next version.
4. Never put anything about the player in it: the scripts only write NPC names, NPC IDs, where
   they stand, their roles and the faction that used them, and game facts (class, spell, rank,
   level, price, quest number, map spot, a recipe and its materials). Don't hand-edit the files.
5. **When a player's report shows Flow's built-in data is wrong** (a spell a trainer doesn't
   teach, an NPC with the wrong role, a quest with no place), don't only patch that one case:
   make the game's answer something Flow records (`Modules/Facts.lua`, `Quests/LearnedSpots.lua`,
   `Nav/Places.lua`) so it corrects itself for every player who shares.

## Problems Flow noticed by itself (check them every time you read the diagnostics)

The diagnostics carry a "--- problems" section (`Modules/Problems.lua`, `/flow problems`): every
Lua error in Flow's files (file and line), blocked action, Flow frame off the screen or kept by the
game's own position copy, and a screen that changed size since last time, each once with a count.
**Read it every time, and fix what's there without being asked** (as with blocked actions below).
The `--- screen` section above it says the window size, the UI scale and where each Flow frame is.
When a report shows a kind of trouble the list doesn't catch, add a check that feeds it
(`ns.problems.Note(kind, where, text)`) in the same change, so the next one is caught by itself.
Shared problem records (`E^problem`, Share.lua) are scrubbed by `ns.problems.Safe`: keep it that way
(no names, links, unit IDs, folders, or free text from Flow's own error messages).

## Broken promises: when the route doesn't stick with you (check them every time you read the diagnostics)

The route must be deterministic from the player's side: once it sends you toward a step and you go,
it stays with that step until it's done, unless something clearly better or urgent comes up. When it
doesn't ("it told me to go to Undercity, I got here, and now it says take the zeppelin to Orgrimmar"),
`Modules/Nav/RouteWatch.lua` records a **broken promise**: you got `RW.PROMISE_YARDS` nearer the step
(or spent `RW.PROMISE_SECS` heading there), it's still on the route, and another step went first that
isn't on the way to it and isn't one you picked. Each record keeps the yards and seconds you put in, the
yards left, what took over and a **theme**, the kind of rule that did it (`RW.Theme`: urgent, crossing,
hold, zone, came, cost, travel, waits, cut, login, countdown, other; `countdown` is a quicker way taken
by its 5-second countdown, a setting doing what it says: counted, not a problem). Themes are counted across sessions (`ns.db.nav.promises`).

**Every time you read the diagnostics, read "--- broken promises" and fix by theme, not by case:**
1. Find the rule behind the theme (the theme says which kind) and change the rule so every case of that
   kind keeps its promise, then add the case to a test. Examples of the generic fixes so far: a crossing
   home waits for the steps near you and in your picked zones, hearthstone or not (0.35.773, 26.52.39: `C.Holds`); a step you rode a
   zeppelin or boat for stays first when you land, as one a flight or the hearthstone was used for
   (`N.Commit`, 0.35.775); the zone you stand in counts for your own quests (0.35.774); a new first step
   must save 15% and 200 yd (`P.KeepFirst`, 0.35.763); a flight or zeppelin step keeps the step it leads to
   next, a costly first step needs 40% and 1000 yd, a new first step shows once it has settled, and the step
   is frozen at the flight master (`Modules/Nav/RouteSettle.lua`, 0.35.852); a hold counts only time in game
   (a logout doesn't use it up), and the step first at logout, with why it was held, is the one kept first at
   login by the same rules, its loss a broken promise of theme `login` (`Modules/Nav/LoginPromise.lua`, 0.35.927),
   unless you changed the route yourself since (a pick, the order, your custom route: 0.35.931); a flight or zeppelin step
   you've gone for goes on being made until it's taken, given up or clearly beaten (`Modules/Nav/TravelPromise.lua`, 26.53.72);
   what carries you to where a flight begins (the druids' flight, a flight to the first flight master) is on the way to it: that flight and its step stay (`FS.Leg`, 26.53.184);
   once the keep-first rule has answered, whoever leads keeps the place through the rest of the plan ("finish this area first" made the
   order anew after it), and every change of first step carries the rule's answer (`P.KeepWords`, 26.53.97).
   a step put into the plan after it's made (a bank for a quest's things, a shop) asks the same rule (`P.StaysFirst`), never a margin of its own, and what it remembers of where you were sent is saved over a reload; and
   the zone you brought yourself to (your own hearthstone, a portal) is the one you're in at once (`Modules/Nav/Carried.lua`, 26.53.291).
   a step done where you stand (a cast, `goal.anywhere`) is never arrived at (`RW.InPlace`), and a mode or an order switched on and off gives back the step that led before it (`Modules/Nav/ModeBack.lua`, 26.53.157).
   Theme `pass`: a later part of the plan put another step first (`P.led`, `P.PASSES`): that part's own "are you on your way to it?" is the rule to look at.
   Theme `gone`: the step wasn't there any more, and the record says why; its source has to keep it, not the planner.
   Theme `held` (26.53.299): a hold took the step you were at: a death there (said in chat, `EliteDeaths.lua`), its elites or its level. The record has its words; look at whether that rule asks "are you at it already?".
2. Theme `other` means the record can't tell the cause: add what would tell it (a field in
   `RW.CheckPromise`, a line in the log), the same change, so the next one is sorted.
3. A theme that keeps growing after a fix means the fix was too narrow: look at all its records together.
4. A promise kept on purpose (urgent bags, your own pick) isn't a bug; if the record shows those, check
   that the theme and the "on the way" test (`RW.OnTheWay`) read them right.

## Blocked actions ("Flow has been blocked from an action only available to the Blizzard UI")

These are taint bugs and always ours to fix. **Every time you read the diagnostics, check the
"Blocked actions" section** that `tools\read-diag.ps1` prints (and the `taint.log` lines under it).
If anything is there, fix it before other work, even if nobody mentioned it:

1. The log line names the blamed add-on, the protected function and what was open.
2. `taint.log` (developer installs turn it on: `## X-Flow-Dev: 1` in `Flow.toc`) says which
   Flow line first tainted the path.
3. Fix the cause, not the symptom. Usual causes: assigning a Blizzard global or table
   (`StaticPopupDialogs = ...`), calling Blizzard panel functions from add-on code
   (`ShowUIPanel`/`HideUIPanel` on their frames, `HandleUserActionToggleSidePanel`), or changing
   protected frames or settings in combat. Also tests that stand in for a game function
   (`with(_G, "UnitExists", ...)`): even a moment taints it for the whole session and blocks
   the Flow key (0.35.102). Stand in for Flow's own functions or pass values in; lint refuses it.
   **The game's own action buttons blocked** (`MultiBar...:SetAttribute()`): the log says who, not what. Read "action buttons" under
   "--- problems" (26.53.67, `Modules/BarTaint.lua`): when a button's field was touched, what ran just before, and all of it at the block.
   The "help tip" lines there come first (26.53.79, `Modules/HelpTips.lua`): one an add-on put up marks the bars at each change of form for as long as it's up (Questie's did, confirmed 30 December; cure: `/questie journey`, close it, `/reload`).
4. Add a test (see "taint:" tests in `Modules/Tests.lua`, which use `issecurevariable`).
   **"UNKNOWN()"** is a function Flow called through `pcall`: "asked for by" in the record under "action buttons" has the line (26.53.281).
5. If you can't tell the root cause from the log and taint.log, ask the player what they clicked.
   Don't guess-fix.

## WoW: Forever quirks (learned the hard way)

- **Secret values:** player health and some unit data are hidden from addons. Code must cope
  with `nil`/secret values; `ns.api.Safe(x)` unwraps what it can.
- **Auras** can error when read from tainted code: `Compat.lua` wraps them in `pcall` and falls
  back to remembering your own casts.
- **Combat lockdown:** a secure button can't change what it casts in combat, so the cast key is
  locked to one spell at the pull. Don't try to retarget, interrupt or heal others in combat.
- Macro-type secure buttons are ignored on Forever; use `type = "spell"`.
- `UnitPosition` height is always 0 (no elevation), and nameplate positions are restricted
  ("Can't measure restricted regions").
- Item IDs can differ from classic: match tools and materials by ID **or** name.
- Talents use `C_ClassTalents` / `C_Traits`, not the classic talent API.
- **What a trainer teaches, and for how much, is read from the trainer.** Flow reads the next
  profession tier's line whenever a profession trainer is open (`TR.ReadTier`, kept in
  `ns.db.prof.tierSeen`), and `SP.Tier(..., SP.TierSeen(prof, max))` and `SP.TierCost` go by
  that. Read on Forever (2026-11-13): Journeyman asks for skill 50, no level, 5 silver, as in
  classic. A step at a trainer must carry its price (`goal.cost`), or the route sends a
  player who can't pay.
- **Don't explain a player's report from memory of how the game works: get the game to say.**
  "Journeyman Skinning needs 50 and I don't have it, but it's taking me there" was blamed on
  the profession list (0.35.173), then on a level rule (0.35.174); it was the 5 silver
  (0.35.176). Each guess shipped as a fix and a paragraph of wrong documentation. When a
  report has more than one reading, add the line to the diagnostics that tells them apart
  and wait for it, and say in the reply that the cause isn't known yet.
- Read professions through `ns.api.Professions()` / `ns.api.Skill(name)`: they merge the
  profession slots, the trade skill lines and the profession's own spell (`/flow skills`
  shows each). `ns.api.Skill` returns `0, 0, true` for a profession you have whose skill the
  game doesn't report: treat that as "has it", and plan nothing from the 0. (On the one
  character checked, the slots alone already listed everything.)
- Some item globals are gone (`GetItemCount` lives in `C_Item`). Use `ns.api.Count(id)`,
  `ns.api.ItemInfo`, `ns.api.ItemIcon`, `ns.api.IsUsableItem` (Compat.lua), never the bare globals.
- Never move, resize, show or hide a secure frame (the cast button) in combat, and finish any
  drag of one in `PLAYER_REGEN_DISABLED` (see `ns.cast:EndMove`).

## Lua gotchas that have bitten us

- **Backslashes:** texture paths need doubled backslashes, `"Interface\\Icons\\X"`. In Lua 5.1
  `"\I"` silently becomes `"I"` and the texture is blank. Run `tools\check-paths.ps1` before
  committing: shell heredocs and sed tend to eat one of the two backslashes.
- A `local` must be declared before any function that uses it is defined.
- `ns:Register` errors on a duplicate key; tests that register helpers must do it once, at
  file level.
- **A function defined twice in one file** (`function N:InArea` twice) silently keeps only the
  later one. It broke the map twice (0.35.76, 0.35.123). Lint now refuses it; rename one.
  **The same across files** (`function N.WalkYards` in Nav.lua and TravelIcon.lua): the file loaded later
  wins, and it froze the arrow (0.35.785). Lint reads each file's locals back to their `ns` table and
  refuses that too, unless the later file keeps the earlier one first and calls it (`local plan = P.Plan`).
  Grep for a name before you add an `ns.x.Name`.
- **Never test a value the game may hide** (`if checked then`, `x > 0`): testing a secret
  errors. Unwrap it first with `ns.api.Safe(x)` (nil = unknown) or `ns.rotation.Yes(x, default)`.

## Data rules

- **Don't copy Questie (or other addons') data into this repo.** Flow reads Questie/QuestieDB
  at runtime when they're installed; that's the arrangement. One exception, the maintainer's
  choice on 2026-12-03: `Modules/Nav/BossLootData.lua`, ID numbers only (no names or text) generated
  from AllTheThings' MIT-licensed files by `tools/flow-boss-loot.ps1`, its notice in
  `THIRD_PARTY.md`. A second exception, the maintainer's choice of 2026-12-28: `Modules/Nav/BossSpotData.lua`, where bosses
  stand on the game's dungeon pictures, numbers only, made from EzWoW Dungeon Route Guide (GPL 3) by `tools/flow-boss-spots.ps1`,
  notice in the same file. Anything else like them is the maintainer's call first: ask, don't copy.
- Profession and item data in `Modules/Crafting/Guides.lua` is our own, approximate, and
  corrected by what the game shows.
- **Saved data is shared by every character on the account** (`FlowDB`) unless you declare it
  per character. Anything about one character (its fights, trainer, recipes, spells, bars,
  choices for this character) gets `ns:PerCharacter("section")` or
  `ns:PerCharacter("section.field")` next to its `ns:OnLoad` (see `charData` in
  docs/ARCHITECTURE.md). Settings, learned trails and NPC places stay shared.

## Style

- **Step, objective, waypoint** each mean one thing (docs/ARCHITECTURE.md, "Words"): a *step* is
  one thing the route has you do, usually at one place (Flow's word, for everything Flow plans
  or shows; it was "stop" until 0.35.251, and code names such as `StopKind` still say so); an *objective* is a line of a quest (the game's word, only for quests); a *waypoint*
  is a spot the player set themself. Never "objectives" for steps.
- Comments explain *why* and what the player sees, in plain English.
- Player-facing text is short, plain and specific ("Loot Stringy Wolf Meat 9/66"), never
  jargon.
- A key's name comes from `ns.keyNames` (26.53.246, `Modules/KeyNames.lua`): `Short` ("MB5") on a button, a bar and in a line, `Full` ("Mouse button 5 (MB5)") once in a tooltip.
  Never the saved "BUTTON5" nor the game's "Button 5": Flow's own buttons have numbers. Lint refuses `GetBindingText` elsewhere.
- An item's name comes from `ns.itemName` (26.53.128, `Modules/Items/ItemName.lua`: `Say`, `InStep` in a step, `Diag` in the
  diagnostics), never `"item " .. id`: the game loads names late. Lint refuses it.
- **Where to send a problem** is always GitHub's issue forms, https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose
  (`.github/ISSUE_TEMPLATE/`: a bug form, an idea form). In the game take it from `ns.report.ISSUES` (the link) or
  `ns.report.PLACE` (said shortly), never a second address; in the docs, link the forms. No email addresses and no
  person's or character's name in a doc or a player-facing line.
- Keep features optional and quiet: nothing should nag; the route should just be right.
- **Windows are built from Flow's own parts** ([docs/UI.md](docs/UI.md), 26.52.34): which part for which job, a window to copy,
  the house rules (Tab, Escape, Enter), what isn't shared yet. Never make a text box, button or tooltip by hand.
- Every Flow panel gets its title bar from `ns.theme:TitleBar(parent, title, icon)`
  (`Modules/Theme.lua`): the same dark bar, orange accent and gold title as the Flow Tracker,
  Router and Seller. Colours come from `ns.theme`, never hard-coded per panel.
- **Every Flow window stacks whole** (`Modules/Windows.lua`, 0.35.817): the title bar makes its
  panel a Flow window (one strata, toplevel, raised when shown, clicked or dragged, above the
  window it was opened from). A window without a title bar calls `ns.windows.Register(f)`. One meant to sit
  under the game's windows is named in `W.UNDER` or registered with `{ strata = "MEDIUM" }` (0.35.966). Don't
  give a window its own `SetFrameStrata`/`SetFrameLevel`, and set a child's level only relative to
  its parent (`parent:GetFrameLevel() + n`), never to a number: that's what shuffled Flow Quest
  Line's rows between Flow Quest Log's. A window shown or refilled by a click in another comes
  forward and closes with the one it came from (0.35.823): open and refill a window with `Show()`
  (or call `ns.windows.Refilled(f)`), never by only repainting it. Its title bar and close X are
  lifted above its own contents each time it comes up.
- **Every view is named "Flow <Name>"**: Flow Tracker, Flow Router, Flow Seller, Flow
  Improvements, Flow Chat, Flow Spells, Flow Talents, Flow Professions, Flow Settings, Flow
  Setup, Flow Key Bindings, Flow Banker, Flow Meters, Flow Auctions (Flow Trader is its Buy view), Flow Prices, Flow Deaths, Flow Batch, Flow Crafting Plan, Flow Dungeon Map, Flow Dungeon Quests (part of Flow Dungeon Map), Flow Quest Line, Flow Quest Log, Flow Quest Text (part of Flow Quest Log), Flow Whispers, Flow Edit Mode, Flow Look, Flow Feedback, Flow Boss Drops, Flow Dungeon Reminder, Flow Buttons, Flow Copy, Flow Top Bar, Flow Buffs, Flow Cooldowns, Flow Cast Bar, Flow Crafting Bar (a whole batch, where Flow Cast Bar doesn't show it), Flow HUD (the one window for what Flow puts on your screen: a tab each for Flow Buttons, Flow Cooldowns, Flow Buffs, Flow Cast Bar, Flow Unit Frames and Flow's nameplates), Flow Unit Frames (the frames), Flow Settings Import, Flow Price Experiments (developer mode), Flow Price Ladder, Flow Planner, Flow Arrow (the arrow, as Flow Edit Mode names it), Flow Click Casting, Flow Drop for Now. Use that name in its title and wherever text mentions it ("Buy it back in the Flow
  Seller"), and give any new view one the same way.

## Every change

1. Code + a test in `Modules/Tests.lua`, or in its area's file under `Modules/Tests/` (listed in `Flow.toc`). For anything the player clicks (a button, a menu, a
   dropdown), add a **click test**: call its OnClick script in a `pcall` the way a click would,
   and check what should appear did (see "click:" tests). Self-tests run at a `/reload` and
   logout on a developer install until the version is tested whole (with the diagnostics, 1.5 s of them at most each time, 26.52.104), never by themselves on a release, and
   not after login unless `/flow test login on` (0.35.373: they are about 3 s of work and made
   the first seconds after login stutter). So a broken button shows in the next diagnostics.
   Anything that builds a menu goes through `ns.menu:RouteItems()`-style safe builders: one
   failing entry must not stop the menu opening.
2. Before committing, run `powershell -ExecutionPolicy Bypass -File tools\lint.ps1` and get it
   to **0 warnings** (it runs luacheck with `.luacheckrc`, then `check-paths.ps1`). It catches
   a missing `local`, a `local` used before it's declared, typos in names and unused values.
   Fix the code rather than widening `.luacheckrc`; use `_` for values you don't need.
   It also refuses UI parts made by hand (docs/UI.md): use the part it names. `-LowerUiCounts` after moving some.
   Lint can't see game values that differ on Forever (vectors that are plain tables, globals
   moved into `C_*`): those need an in-game test.
3. Bump `## Version:` in `Flow.toc` and add a `CHANGELOG.md` entry at the top, written for players.
   **Versions are YY.WW.patch** (from 2026-12-20, after 0.35.1053): the year, the ISO week, and a
   count of changes within the week that starts again at 1 in a new week (`26.51.1`, `26.51.2`, then
   `26.52.1`). It's a target to steer toward, not a hard rule: take the next free number after the
   newest one on `flow-0.10`, and if that one is from an earlier week, start this week at 1. Never go
   back down, and never renumber history (old `0.35.x` headings and comments stay). Anything that
   compares versions goes through `ns.VersionAfter` (number by number, never as text). **Contributors sending a pull request** (anyone but the maintainer):
   don't bump the version; put the entry under `## Unreleased` at the top of `CHANGELOG.md`.
   The maintainer numbers it when merging. See CONTRIBUTING.md for the fork / branch / PR steps.
4. If you add a registry kind, a command, a setting, a view or a feature, update `docs/ARCHITECTURE.md`,
   the README feature list, and `docs/FEATURES.md` (one line at the top of its group, with where to
   click and the version). A feature a player would want to hear of also goes at the top of the
   README's "New lately" and of `docs/CURSEFORGE.md` (the CurseForge page, pasted by the maintainer).
   Something not yet tried in the game also gets a box in `docs/RELEASE-CHECK.md` (what to do, what to
   see), at the top; a new `/flow` command, a line in `Modules/Help.lua`, and the words
   that can follow it, registered beside it (`ns:Register("commandWords", "name", { { "on" }, { "off" } })`, `{}` for none; 26.53.163,
   `Modules/TabComplete.lua`), so Tab finishes them: a self-test fails without. A new word of an old command goes in its registration too. The release's summary for
   players, `docs/RELEASE-NOTES.md`, is written when a release is cut (`docs/PUBLISHING.md`).
5. One commit per change, message `Flow x.y.z: what changed`.
6. **A new option goes on the thing it changes** (26.53.210): in the menu of a right-click on it, or its window's (the cog),
   never on Flow's page in the game's Options. `ns.settings:AddCheck{ window = "tracker", under = "In a dungeon", group = "group",
   topic = "travel.map", ... }` does it: `window` is a home of `S.HOMES` (`Modules/SettingsHomes.lua`), `under` the named section of
   its menu (none: the first, for the few everyday ones). The page's search finds it there by itself. Only what is **global** goes on
   the page: it touches many parts of Flow, or has nothing on the screen to click. Say which: `general = "why"`; a self-test fails on a
   tick with neither. Whether a thing is shown at all may stand in both (`shows = true`, "Show"): what's off can't be clicked.
   On the page it stands in the group where a player would look for it while doing that thing (`S.GROUPS`), and by subject
   (`topic`, `S.TOPICS`, the other filing since 0.35.850, pull request 48). Give a tick both, wherever it lives: the search goes by them.
   One option, one place: a menu of your own that says it in shorter words says so with `same = "<the tick's label>"`.
   The game's own settings stay apart, under "Suggested WoW settings". Where every option went: `docs/proposals/SETTINGS-MAP.md`.
7. **A new Flow view that goes with one of the game's windows** gets a button on that window:
   one `ns:Register("gameButton", ...)` (`Modules/GameButtons.lua`). The view stays closed until
   it's clicked.

## Merging pull requests (the maintainer's branch only)

[docs/MERGING.md](docs/MERGING.md) is the checklist: fetch the heads, merge stacked pull
requests bottom up in a side worktree, settle the changelog with `tools/pr-changelog.sh`,
review against the list of things that keep coming up, fix on top as one more version, check
the heads again, fast-forward, push, confirm they closed. If a merge teaches you something that
isn't in it, change that file in the same commit.
