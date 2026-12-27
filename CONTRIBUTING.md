# Contributing to Flow

Thanks for helping! Found a problem, or have an idea, and don't want to change code? [Open an issue](https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose)
(see "Reporting a bug or an idea" below). Flow is built to be extended without touching its core, so most
contributions are a new file or a new registration.

**One pull request for all your work.** Don't split it by feature: the maintainer prefers one
large pull request to several small ones. Whatever you change in a session (a person's evening
or an AI agent's run) goes on one branch, as many commits as you like, into one pull request.
While it is open, push more commits to it instead of opening another; open a new one only after
the last was merged or closed. Never stack one pull request on another.

## Quick start (about 5 minutes)

1. Install World of Warcraft: Forever, and ideally **Questie** + **QuestieDB** (Flow reads their
   quest data at runtime).
2. Clone this repo, then link it into the game so `/reload` picks up your edits
   (Command Prompt; adjust the WoW path):
   ```
   mklink /J "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\Flow" "C:\path\to\flow-wow"
   ```
   Or let `powershell -ExecutionPolicy Bypass -File tools\link-dev.ps1` make it. It also links
   `Interface\AddOns\FlowPrices` to the repo's `FlowPrices\` folder (0.35.772: the price history's own
   add-on, loaded on demand). Without that second link Flow keeps the price history in its own saved data.
3. In game: `/console scriptErrors 1`, `/reload`, then `/flow test`. Everything should pass.
4. After a `/reload`, read what Flow saw (tests, logs, diagnostics) from outside the game:
   ```
   powershell -ExecutionPolicy Bypass -File tools\read-diag.ps1
   ```

## Using Claude (or another AI assistant)

Point it at this folder and ask for what you want ("add a Warrior rotation", "Flow should
plan Tailoring"). [CLAUDE.md](CLAUDE.md) gives it the design rule, the code map, how to test
in game and the Forever quirks. Ask it to run `tools\read-diag.ps1` after you `/reload` so it
can check its own work.

## Good first contributions

- **A new class:** `Classes/<Class>/Data.lua`, `Spells.lua`, `Rotation.lua`, listed in
  `Flow.toc`. See "Adding a class" in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
- **Profession data:** guides and item sources in `Modules/Crafting/Guides.lua` (Tailoring,
  Leatherworking, Alchemy, Engineering, Enchanting, Skinning have none yet).
- **Drop rates and Forever-specific item IDs** you've seen in game.
- **Tests** for anything that isn't covered.

## Pull requests

The repo is public: https://github.com/Perpetuator-LLC/flow-wow. With the
[GitHub CLI](https://cli.github.com/) (`gh auth login` once):

```
gh repo fork Perpetuator-LLC/flow-wow --clone      # your copy, with "upstream" set
git checkout -b my-work                            # one branch for all your work
# ...edit, test, lint, commit, as many times as you like...
git push -u origin my-work
gh pr create --repo Perpetuator-LLC/flow-wow --base main
# more work while it's open: commit on the same branch and git push; no new PR
```

Once your pull request is merged or closed, before starting new work, bring your copy up to date: `git checkout main`,
`git pull upstream main`, then branch from there. If `main` moved while your PR was open,
`git fetch upstream` and `git rebase upstream/main` (fix any conflicts, lint again, then
`git push --force-with-lease`).

- One PR for everything, however big; every change in it has a test in `Modules/Tests.lua` (or a file of its area in `Modules/Tests/`).
- `powershell -ExecutionPolicy Bypass -File tools\lint.ps1` must say "lint OK" (needs
  [luacheck.exe](https://github.com/lunarmodules/luacheck/releases); the script says where to
  put it).
- **Don't bump the version** in `Flow.toc`. Add a player-facing line under `## Unreleased` at
  the top of `CHANGELOG.md` (add that heading if it isn't there), one line for each change in
  the pull request. The maintainer gives it a version number when merging, so PRs don't collide
  over the version line. (Flow's versions are the year, the week and a count within the week:
  26.51.1 is the first change of 2026's 51st week.)
- **Don't stack pull requests.** If you have one open, add new work to it as more commits.
- Say how you tested it in game (class, level, zone) and paste the `/flow test` result.
- Don't commit `Learned/CombatLog.lua` changes (it's generated from your own combat logs),
  anything from your `WTF` folder, or data copied from other addons or sites.
- Flow is licensed under the [GPLv3](LICENSE). By sending a PR you agree your contribution is
  licensed the same way.

### Before you send it: what review keeps finding

The same handful of things come up in most pull requests. A minute on each saves a round of
fixes after the merge (the full list, with the version each one bit in, is in
[docs/MERGING.md](docs/MERGING.md)). Changing how something already works? See
[Decisions that are settled, and why](#decisions-that-are-settled-and-why) first.

- **Items through `ns.api`**: `ns.api.Count(id)`, `ns.api.ItemInfo(id)`, never the bare
  `GetItemCount` / `GetItemInfo` (gone or moved on Forever). Match an item by ID **or** name.
- **Nothing asked about distance in a fight** except through `ns.rotation.Near`: the game
  forbids `CheckInteractDistance` in combat on anything but an enemy, and the player gets a
  "blocked action" popup.
- **Nothing heavy on a tick**: code that runs 10 times a second, or on every refresh of an open
  window, mustn't read all your buffs, bags or the whole plan each time. Once a second, out of
  a fight, or kept until its inputs change. `/flow perf` shows what it costs.
- **Check what the game itself does on that click or event** in its own UI source for this client (GitHub
  `Gethe/wow-ui-source`, branch `forever`), not from memory of classic or retail: they differ.
- **One character's choice is saved per character**: `ns:PerCharacter("section.field")`.
- **A new option joins the group it belongs to** and looks like its neighbours: a tick among
  ticks, in the settings group where a player would look for it while doing that thing
  (`S:AddCheck{ group = "route", topic = "travel.map", ... }`: the topic is where it stands when
  the page is filed by subject; see `Modules/Settings.lua`).
- **New things start off**: a feature nobody has run in the game is off until ticked, says
  "(not checked in game yet)" on its tick, and does nothing at all while off (no hooks, events or
  frames at load).
- **Don't replace what's there; add a choice**: a default, a look or a rule that exists was
  chosen. Yours comes as a tick or one more way, off, and nobody's saved choice is rewritten.
- **Look for what Flow already works out** before writing it again (grep the feature's words):
  one stock count, one record of boss kills, one gossip picker, the `gameButton` registry for a
  tab on one of the game's windows.
- **Don't hide what still acts**: if something shouldn't be there, stop it at the source; hiding
  its icon while its key still casts leaves the player guessing.
- **No bare `|` in printed text** (`on|off|reset`): chat eats the letters. Commas and "or".
- **Tests don't depend on you**: not on being out of a fight, alive, on an English client, or
  on your own route ticks. Pass values in, and put back everything the test changes, including
  anything a module remembers between calls.
- **Tests stand in for Flow's functions, never the game's**: not a global (`with(_G, ...)`) and not a
  method on one of the game's frames (`with(WorldMapFrame, "IsShown", ...)`): either taints it for the
  session. Give Flow a small function that asks the game, and stand in for that. Lint refuses both.
- **Windows are made of Flow's own parts**: text boxes, buttons, menus, tooltips. Which one for
  which job, with an example to copy, and the house rules (Tab, Escape, Enter) are in
  [docs/UI.md](docs/UI.md). Lint refuses a text box made by hand.
- **Anything clickable has a click test**, colours come from `ns.theme`, and a new view is
  named "Flow <Name>".
- **Skill numbers and item facts are checked**, not remembered: wrong data sends the route to
  the wrong place.

## Decisions that are settled, and why

Some things look like loose ends and are choices. Here they are with their reasons, so you can build on them.

- **The route's name is always true.** Shortest and Most XP are Flow's own answers: the same steps, place and settings give the
  same route. Any change of order by hand makes it a Custom route. A click adds and keeps the rest, Ctrl+click clears first, and once
  the player's change is done the usual order comes back. If the name can be wrong, the player can't trust the route at all.
  ([What the route's name promises](docs/ARCHITECTURE.md#what-the-routes-name-promises))
- **The route stays with the step you went for** until it's done, unless something clearly better or urgent comes up. Being turned
  round halfway costs the player the walk and their trust. ([CLAUDE.md, "Broken promises"](CLAUDE.md))
- **A behaviour people disagree on becomes a setting.** What's there was chosen, so it stays the default; yours comes beside it, and
  nobody's saved choice is rewritten. ([MERGING.md, the review list](docs/MERGING.md#what-review-keeps-finding))
- **New and untested things start off**, and say "(not checked in game yet)". Nobody should find a bug in something they never
  turned on. ([the same list](docs/MERGING.md#what-review-keeps-finding))
- **Flow is quiet.** Features are optional and nothing nags: the route should just be right. ([CLAUDE.md, "Style"](CLAUDE.md#style))
- **Extend by registering, don't edit the core.** A new class, step or advisor is a file of its own, so two people's work doesn't
  collide. ([CLAUDE.md, "The one design rule"](CLAUDE.md#the-one-design-rule))
- **No data copied from other add-ons.** Flow reads Questie while the game runs; that's the arrangement. The one exception is
  listed with its licence, and another would be asked about first. ([CLAUDE.md, "Data rules"](CLAUDE.md#data-rules))
- **Windows are built from Flow's own parts**, so Tab, Escape and Enter do the same in every one. ([docs/UI.md](docs/UI.md#house-rules))

**Think one of these is wrong?** It may be. Open an idea with [the issue form](https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose)
and say what it gets wrong for you, before you build the change. A pull request that changes one without that will be asked to split
that part out until it's settled; the rest of your work stays in the one pull request.

## Reporting a bug or an idea

Open an issue from [the issue forms](https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose): "Something
is wrong" for a bug, "I have an idea" for a feature. That's where reports are read. In game, `/flow feedback`
makes the text to paste and `/flow report` adds Flow's version and its own checks (your name and realm are
taken out). The bug form asks for the version, what happened, what you expected and what you were doing.
On a developer install, add the part of `tools\read-diag.ps1` (after a `/reload`) that shows the problem: it
has the error log, the problems list and the test results.
