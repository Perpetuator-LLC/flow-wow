# Merging a contributor's pull requests (maintainer, and the maintainer's AI)

How pull requests get from GitHub into `flow-0.10` and back out to `main`. Written down after
doing it by hand for pull requests 5 to 22, so the next merge is a checklist and not a
rediscovery. Contributors: your side is [CONTRIBUTING.md](../CONTRIBUTING.md).

## Landing a session's own work: one command

Every session that changes Flow lands this way, and no other (`tools/land.ps1`; its head has the details). Commit, rebase on
`flow-0.10`, take the next free version (`tools\land.ps1 -Next` says it), then:
```
powershell -ExecutionPolicy Bypass -File tools\land.ps1
```
It lints, fast-forwards `flow-0.10` in the folder the game reads and pushes it to GitHub's `main`, one session at a time.
It refuses, and changes nothing, when `flow-0.10` has moved, when the version isn't the next free one by
today's date, when a file goes that the commit message
doesn't name, and when lines that somebody else brought in lately go with nothing new in their place. It waits while the game loads.
A week that turns while you work (Monday, ISO 8601) makes your number last week's: it names the right one and where to change it.
Several versions in one landing run on from the next free one. `-SelfTest` tries the rule on samples, the turns of the years among them.
`-Check` only looks, in a few seconds. `-Means "README.md,Nav.lua"` says you meant it: read its list first. Lines you never touched
mean your tree is older than `flow-0.10` (26.53.232 took out another session's work that way): rebase, never copy a tree over.

## The shape of it

- The maintainer works on `flow-0.10`. GitHub's `main` is `flow-0.10`, pushed. The GitHub remote
  is called `github` (`origin` is private).
- A pull request is **merged locally, fixed on top, then pushed**. GitHub marks it "merged" by
  itself when its head commit arrives on `main`; nobody clicks Merge on the website.
- Every merge gets its own version number and a thanks line in the changelog. Fixes found in
  review go in **one more commit and version on top**, not into the contributor's commits.
  Numbers are **YY.WW.patch** (year, ISO week, a count within the week; 26.51.1 came after
  0.35.1053): the next free one after the newest on `flow-0.10` (`tools\land.ps1 -Next`), starting at 1 in a new week. A
  guide to converge to, not a hard rule (CLAUDE.md, "Every change").
- **Contributors send one pull request for all their work** (the maintainer's call, 13 Dec 2026:
  one large pull request beats several small ones; CONTRIBUTING.md says so). Steps 3 and 5's
  stacked-merge notes are for pull requests already open from before; new ones come as one.

## One large pull request

Steps 1, 2 and 4 as usual, then **one merge** (`Merge PR #N (Name) as x.y.z: what it adds`): its
`## Unreleased` block, a line per change, numbered as that one version with **one thanks line
naming the changes** ("Thanks, Name: pull request N: the X, the Y and the Z."). Review (step 6)
may be split across sub-agents by area of the diff rather than by pull request. Fixes from the
review go on top as **one version per batch of fixes** (step 7), not one per feature. Commits the
contributor pushes while you work (step 8) are merged in as the same pull request. A comment
asking them to split it by size or by feature is never the answer (the one part to ask out is a change to a
[settled decision](../CONTRIBUTING.md#decisions-that-are-settled-and-why) nobody has agreed to).

## Steps

1. **What's open, and where each one's head is.**
   ```
   gh pr list --repo Perpetuator-LLC/flow-wow --state open --json number,title,headRefOid
   ```
   Note every `headRefOid`. You check them again in step 8: a contributor may push while you
   work.
2. **Fetch the heads** (never check out a contributor's branch in the main folder):
   ```
   git fetch github pull/18/head:refs/pr/18
   ```
3. **Stacked pull requests** (only ones opened before 13 Dec 2026; new ones come as one). A
   contributor sometimes built one on another. Find out which
   contains which, and merge from the bottom up, so each merge brings only its own commits:
   ```
   git merge-base --is-ancestor refs/pr/18 refs/pr/19 && echo "19 builds on 18"
   ```
4. **Merge in a side worktree**, not in the folder the game reads. The game folder is a
   junction to the main checkout, so a half-merged tree would load at the player's next
   `/reload` (it happened: five tests failed on a reload that landed mid-edit).
   ```
   git worktree add <scratch>/merge -b merge-prs flow-0.10
   git merge --no-ff refs/pr/18 -m "Merge PR #18 (Name) as 26.51.3: what it adds"
   ```
5. **The usual conflicts**, each merge:
   - `CHANGELOG.md`: their `## Unreleased` block against our numbered entries.
     `tools/pr-changelog.sh CHANGELOG.md 26.51.3 18 Name` settles it: their block goes on top,
     numbered, with "(Thanks, Name: pull request 18.)".
   - `Flow.toc`: keep both sides' new files; set `## Version:` to this merge's number. `Version.lua` and `AtEnd.lua` say it too:
     `tools\lint.ps1` writes them (take either side in a conflict), and they're committed with it.
   - `Modules/Tests.lua`: both sides append tests at the end; keep both.
   Then `tools\lint.ps1`, and commit the merge.
   - **A changelog that merges without a conflict is still wrong.** When our top of the file has
     moved far from the contributor's base, git puts their `## Unreleased` block where the top
     used to be, hundreds of lines down, and says nothing. After the merges,
     `grep -n "^## Unreleased" CHANGELOG.md` must find none: move each block to the top,
     numbered, with its thanks line. A pull request with no changelog entry gets one written
     here (0.35.360, 0.35.361).
   - **A stacked pull request's changelog lines merge into the lower one's section.** When 32
     builds on 33 and both wrote into one `## Unreleased` block, merging 33 numbers the block and
     merging 32 then adds its bullet inside that numbered section, with no conflict. Diff the two
     heads' changelogs (`git diff refs/pr/33 refs/pr/32 -- CHANGELOG.md`) and move the upper one's
     lines into a section of its own (0.35.406).
   - **A pull request that changes a choice the maintainer made** (pull request 48 re-filed every
     setting by subject, in one-line `group = "..."` changes across 67 files): don't pick one. Take
     our side of each file, keep theirs beside it as a second field (`topic = "..."`, added by a
     script from their diff, never by hand), and make the two ways a setting with ours the default
     (0.35.850).
   - **A pull request based far back meets lint rules added since** (pull request 48: two untimed
     OnUpdates). Lint the merged tree, not their branch, and fix it in the merge.
   - **`flow-0.10` moves while you merge** (pull requests 62 to 77: it went from 0.35.945 to
     0.35.958 under sixteen merges). Don't chase it merge by merge. Merge the pull requests, then
     `git merge flow-0.10` into the side branch (never rebase: the pull requests' head commits must
     stay as they are for GitHub to close them), and only then number: write the top of the
     changelog once, each section the next number after the tip (YY.WW.patch: 26.51.4, 26.51.5, and from a new
     week 26.52.1), just before landing. The merge commits'
     messages keep the numbers they were given; the changelog is what counts. Set uncommitted fixes
     aside with a named stash (`git stash push -u -m <tag>`, applied by its hash) while you merge.
   - **A pull request opened after you started may be based on a newer `main`** (77 was): merging
     it brings `flow-0.10` with it and mixes the two sets of conflicts. Merge `flow-0.10` first, as
     its own commit, then the pull request.
   - **A contributor's entry says how their version behaved** ("On by default"). After the fixes it
     is wrong. Rewrite each section to say how it ships, keep the thanks line, and let the fixes'
     own entry say what the review changed.
   - **The same section number twice**: a second run of merges started from the wrong number and two
     sections were both 0.35.956 (and 0.35.953 was headed 0.35.957 until 26.51.4). After the merges,
     `grep "^## [0-9]" CHANGELOG.md | sort | uniq -d`
     must print nothing.
6. **Review what came in** (the list below), as its own pass after everything is merged: a
   later pull request often fixes or changes an earlier one. Reviewing can be handed to
   sub-agents, one per pull request, each given the diff and this list; they report, the
   maintainer's session fixes.
   Fixing can be handed out too (62 to 77: nine at once, in the one side worktree), if each is
   given the files that are its own, the files it shares (small edits only there) and the ones
   nobody but the maintainer's session touches: `CHANGELOG.md`, `Flow.toc`, `README.md`, `docs/`.
   Each reports its new files, settings, commands and changelog sentences; the session lists the
   files in `Flow.toc`, lints the whole tree and checks that every new default reads `== true`.
7. **Fix on top**: one commit, the next version, a changelog entry "Fixes from the review of
   pull requests 18 to 22" that says what a player would notice. Add a test per fix. Lint.
8. **Check the heads again** (step 1's command). New commits: fetch and merge them first.
9. **Move it over and push:** in the side worktree, `tools\land.ps1` ("Landing a session's own work", above). Name a file that goes, or
   whose lines go, in `-Means`.
   **Why it waits while the game is loading.** Git writes file by file, and a `/reload` in that second gets half of each version
   (26.53.222 and .223 on 1 January: 89 failed tests). The game writes `SavedVariables\Flow.lua` as a reload begins. Flow notices when
   it happened all the same, and says "/reload once more" (`Modules/HalfLoad.lua`, 26.53.233).
   The push also publishes whatever else was waiting on
   `flow-0.10`: say so in the report if any of it hasn't been seen in the game yet.
10. **Confirm and clean up.** `gh pr list --state open` should no longer show them (GitHub
    needs a few seconds). Remove the worktree and the `merge-prs` branch. Keep `refs/pr/N`: they
    cost nothing and show what was merged.
11. **Ask for a `/reload`** (two, with some play in between) and read `tools\read-diag.ps1`:
    lint can't run the tests, only the game can.

Never run a contributor's scripts (`tools/*.py` and the like) while reviewing. Read them.

**Branches with no pull request.** A contributor may cut branches for us on their fork without
opening pull requests (YourBIMpossible's `muse-pr-*`, 0.35.671 to 0.35.677, cut from their own
fork, which had grown into a separate add-on). Add the fork as a remote (`git remote add z
https://github.com/YourBIMpossible/flow-wow.git`), list its branches newest first
(`git branch -r --list 'z/*' --sort=-committerdate`), and merge only the ones based on our
recent `main` (`git merge-base flow-0.10 z/<branch>`), never the fork's own main line. Steps 4
to 11 are the same; the thanks line names the branch. Note each head (`git rev-parse`) before
you start: they get pushed to mid-merge too.

## What review keeps finding

The same things, pull request after pull request. Checking for them first saves most of the
time. Each line: what to look for, and why it bites on WoW: Forever.

| Look for | Why |
|---|---|
| A change to something under [Decisions that are settled, and why](../CONTRIBUTING.md#decisions-that-are-settled-and-why) (first of all: a click that reorders Auto or Shortest and leaves the name) | Each has a reason, and players count on them. With no idea issue agreed first, ask for that part to be split out, kindly and with the link; the rest is merged as usual. |
| A bare game function for items: `GetItemCount`, `GetItemInfo` | Gone or moved on Forever. `ns.api.Count`, `ns.api.ItemInfo` (0.35.169: a test called one and failed at every login). |
| A distance or range question asked in a fight (`CheckInteractDistance`) | Forbidden in combat on anything but an enemy: a "blocked action" popup. Go through `ns.howNear.Within` (0.35.159, again in 0.35.169 and 26.53.263; lint refuses it elsewhere since 26.53.281). |
| Work on a tick (the 10-a-second display, every refresh of an open window) that reads buffs, bags or the whole plan | The slowdown. Once a second, out of a fight, or kept until its inputs change (0.35.169: buffs read ten times a second). |
| A setting about one character saved account-wide | `ns:PerCharacter("section.field")` next to its `ns:OnLoad` (0.35.169: "Only the dungeon run"). Not when the whole section is declared already (26.53.155: `crafting` and `crafting.aim`). |
| A new option that doesn't follow the group it joins (a radio button among ticks) | The route's "includes" are ticks since 0.35.157; settings are grouped by use since 0.35.170, and name their subject too (`topic`, 0.35.850). |
| An item matched by its ID only | Forever's IDs differ from classic's. By ID or by name (0.35.169: the enchanting rods). |
| A test that depends on the player (in a fight, dead, their route ticks, their language) or leaves something behind | It fails for the next player, or at the next run. Pass values in; put back what you change (0.35.170: the press audit test counted its own leftover). |
| A test that stands in for a game global or a game frame's method (`with(_G, ...)`, `with(WorldMapFrame, "IsShown", ...)`) | Taints it for the session and blocks the Flow key or the map. Stand in for a Flow function that asks instead (`M.MapOpen`, 0.35.716). Lint refuses both. |
| Saved data a feature puts back later (edit mode's list) kept account-wide | A logout mid-way and a login on another character puts one's back on the other: `ns:PerCharacter` (0.35.716). |
| A gesture that turns something off as a side effect (dropping button 2 on button 1) | It must refuse when it would take more with it (buttons 3 and 4), and a fight starting mid-drag is not a drop (0.35.716). |
| Hard-coded colours, a title bar built by hand | `ns.theme`, `ns.theme:TitleBar`. |
| A text box, button, menu or tooltip made by hand, a box Tab or Escape doesn't work in, `tools/ui-counts.txt` raised | [UI.md](UI.md) has the shared part for each and the house rules (26.52.32: Tab did nothing in Flow Price Ladder). A raised count is fine only for a kind UI.md says isn't shared yet. |
| A click test whose stand-in returns fewer values than the real function | It passes while the real click fails: `B.MakeNext(B.CurrentRows())` handed on three values and every press of Make errored (0.35.408). Stand-ins return what the real one returns. |
| Something clickable with no click test | CLAUDE.md, "Every change": call its OnClick in a `pcall`. |
| Skill numbers and item facts taken from memory | Check them (0.35.169: Thorium at 245, not 230). Wrong data sends the route to the wrong place. |
| A view not named "Flow <Name>", or text that says "restart the game" | CLAUDE.md, "Style"; a `/reload` is always enough. |
| Something new that is on by itself, or does work while off (a hook installed at load, events registered for everyone, the game's frames touched "to put them back") | Nobody has run it in the game. Off until ticked, "(not checked in game yet)" on the tick, and with it off nothing is made, hooked or timed (62 to 77: eight features arrived on by default). |
| A default or a look the maintainer chose, changed or removed (advice off with a one-time switch of everyone's save; the needle and the small profession arrow replaced; a job no longer allowed on two buttons) | Both ways stay: theirs becomes a tick or one more choice, off, and nobody's saved choice is rewritten (0.35.981). |
| A second copy of something Flow already works out (boss kills, what a recipe is short of, which gossip line is which, durability, a tab on a game window built by hand) | One of each: feed theirs from the existing one (`DungeonVisit`, `SP.Stock`, `VT.IsOther`, `R.Worst`, the `gameButton` registry) and delete the copy. Grep the feature's words before reading their code. |
| The game's own windows opened from a click (`ToggleAllBags`, `ToggleCalendar`), or the game's frames moved, hidden or given new methods (`rawset` on a game table) | The usual taint. A Flow menu instead of the game's window; moving or hiding the game's frames is its own tick, out of a fight, and put back exactly; hand a game widget a list through its own call, never by replacing its methods. |
| A bare `|` before c, r, h, t or n in printed text (`on|off|reset`, `dps|heal|tank`) | Chat reads it as a colour or link code and eats letters. Commas and "or" (`ns.HelpGarbled`, 0.35.981). |
| Parallel tables keyed by the same ids (`METRICS`, `EVENTS`, `VALUE`, `DETAIL`...) | That is a registry: `ns:Register(kind, id, {...})`, so another file can add one (the info bar's `infoBarItem`). |
| Something only hidden that still acts (small icons hidden while their presses still cast) | The player loses sight of what a key does. Stop it at the source (a button whose only job is Flow Look's key takes nothing of the plan's, 0.35.1048). |
| What the game does by itself on a click or an event, taken from memory of another client | Read the game's own UI source for this one (GitHub `Gethe/wow-ui-source`, branch `forever`). Pull request 80 left "the tracking menu" to a plain right-click on the minimap; on Forever any click there pings, so its hook would have pinged the group (26.52.28). |
| A list worked out for everything when one entry is wanted, in a fight | Read the one: `DB.Build(dungeon, role, want)` (26.52.28: the first pull of a run read every boss's drops). |
| A pull request built on a design main has since changed (settings sub-pages cut before 0.35.1019 put settings on their windows) | Merge both: theirs follows ours (the window settings got a sub-page of their own, not a copy on every one, 0.35.1048). |

None of this is special to contributors: the maintainer's own changes get the same pass.

## When this changes

If a merge goes differently (a new kind of conflict, a step that turned out unnecessary, a new
thing review found twice), change this file in the same commit. The table above also lives,
shorter, in CONTRIBUTING.md ("Before you send it") so pull requests arrive needing fewer fixes:
keep the two in step.
