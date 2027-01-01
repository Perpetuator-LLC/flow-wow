# Publishing Flow on CurseForge

Status: **live** since 2026-11-08: [Flow (unfettered)](https://www.curseforge.com/wow/addons/flow-unfettered),
project ID **1790624** (`## X-Curse-Project-ID` in `Flow.toc`), game version 1.60.1 (Forever).
Every GitHub release uploads itself there (below). The first upload was done by hand.

## Before the first upload (decisions)
- [x] **Licence.** GPLv3 (`LICENSE`, the official gnu.org text; `## X-License: GPL-3.0` in the
  TOC). Pick "GNU General Public License version 3 (GPLv3)" on CurseForge. The package
  script puts `LICENSE` in the zip.
- [x] **Public name.** "Flow" is taken on CurseForge (an unlisted Forever project, checked
  2026-11-07), and names must be unique. Use **"Flow (unfettered)"**, the TOC title. Leave
  "Forever"/"WoW" out of the name: CurseForge's rules say no game names.
- [ ] **Author name** in `Flow.toc` and `FlowPrices.toc` (`## Author:`): a personal handle today, shown in
  the game's AddOns list. The maintainer's call: keep it, or put the organisation's name (as the GitHub
  repository does). The same goes for the copyright line in README.md's Licence.
- [x] **Forever on CurseForge.** It is a flavour there: tag uploads with game version
  **1.60.1 (Forever)**.
- [x] **Graphics.** Avatar `docs/flow-logo.png` (400x400, CurseForge's size) and description
  banner `docs/flow-banner.png` (1800x440). Edit the `.svg` sources, then re-render with
  `powershell -ExecutionPolicy Bypass -File tools\render-graphics.ps1` (uses Edge headless).

## First upload (manual)
1. Create a CurseForge author account and a new World of Warcraft addon project.
2. Run `powershell -ExecutionPolicy Bypass -File tools\package.ps1`; it builds
   `dist\Flow-<version>.zip`.
3. Upload the zip, choose the game version, and paste in the changelog section for that version
   (only the newest `## x.y.z` section of `CHANGELOG.md`; set the changelog type to Markdown).
   Versions are year.week.patch from 26.51.1 (2026-12-20; before it, 0.35.x), so a release is
   tagged `v26.51.4` and the like. The release scripts (`tools\curseforge-upload.ps1` and the
   Action) compare versions with PowerShell's `[version]`, number by number: 26.51.1 comes after
   every 0.35.x.
   The project **description** is [CURSEFORGE.md](CURSEFORGE.md): see "The project page" below.
4. Copy the project ID into `Flow.toc` as `## X-Curse-Project-ID: <id>`.

## The project page (the maintainer, on the site)
The upload API sends files and changelogs only; the page itself is set by hand at
authors.curseforge.com, in the project's settings.
- **Description:** paste [CURSEFORGE.md](CURSEFORGE.md), everything under its line of dashes,
  with the editor set to Markdown. It starts with the banner and the link to file an issue, then
  "New lately" (newest first), the features by group, how to install and the `/flow` basics.
  Paste it again at each release: a new feature goes at the top of its "New lately" in the same
  change that adds it ([FEATURES.md](FEATURES.md) is the full index it is cut from).
- [ ] **Issues link (to do, the maintainer):** the project's source links have an **Issues** field. Set it to
  `https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose` (the bug and idea forms), so the page and the
  CurseForge app show an Issues button that lands on them. Not set as of 2026-12-13 (the app showed no link to
  file a ticket), and nothing since says it was. Only the site can set it: the upload API can't.
- **Source link:** `https://github.com/Perpetuator-LLC/flow-wow` (below).
- **Every upload's changelog** starts with a line linking to the issues page
  (`tools\curseforge-upload.ps1`, `$issuesLine`), so the link is also the first thing on each
  file's page whatever the settings say. `-DryRun` shows it.
- **Before a release:** walk through [RELEASE-CHECK.md](RELEASE-CHECK.md) in game.

## Cutting a release (each time)
1. Walk through [RELEASE-CHECK.md](RELEASE-CHECK.md) in game; fix or note what fails.
   **The version is tested whole:** reloads run only a part of the self-tests each (1.5 s at most, 26.52.104), so type `/flow test`, wait
   for "is tested whole" (it says first how long it takes, some 15 s), then `/reload`, and `tools\read-diag.ps1`: its third line
   must say "self-tests: Flow <this version> was tested whole ... 0 failed".
2. The version is whatever `## Version:` in `Flow.toc` says now: YY.WW.patch (`26.51.4`), loosely, the
   year, the ISO week and a count within the week (CLAUDE.md, "Every change"). Don't renumber for a release.
3. **Release notes:** [RELEASE-NOTES.md](RELEASE-NOTES.md) gets a section `## Since <the last release>`
   (the last was 26.53.169, 31 December 2026: the next is `## Since 26.53.169`): a short summary for players, grouped by theme, saying what isn't
   checked in game yet. The CHANGELOG keeps every version; the notes are what a player reads.
4. `powershell -ExecutionPolicy Bypass -File tools\package.ps1` builds `dist\Flow-<version>.zip`.
5. On GitHub, publish a release tagged `v<version>` with that zip, its description the section from step 3:
   `gh release create v26.51.4 dist\Flow-26.51.4.zip --repo Perpetuator-LLC/flow-wow --title "Flow 26.51.4" --notes-file <the section, saved to a file>`.
6. The Action uploads it to CurseForge by itself (below), its changelog the same summary followed by every
   version's entry. Check the file's page on CurseForge, then paste [CURSEFORGE.md](CURSEFORGE.md) into the
   description if its "New lately" changed.

## Source code
Public on GitHub: https://github.com/Perpetuator-LLC/flow-wow (`main`, remote `github`). Put
this in the CurseForge project's Source link. Push with the GitHub CLI's credentials:
`git -c credential.helper= -c 'credential.helper=!"C:/Program Files/GitHub CLI/gh.exe" auth git-credential' push github flow-0.10:main`.
Commits use the GitHub no-reply address (repo-local `user.email`), never a personal email.

## Automatic releases (every GitHub release goes to CurseForge)
Each release published on GitHub (`v26.51.4`, with its `Flow-<version>.zip`) starts the
GitHub Action [`.github/workflows/curseforge.yml`](../.github/workflows/curseforge.yml). It
downloads that zip and runs `tools\curseforge-upload.ps1`, which uploads it to project 1790624:
- tagged with the game version from `## Interface` (16001 -> 1.60.1, the Forever flavour);
- with every `CHANGELOG.md` section since the release before it as the changelog (Markdown),
  newest first, under a first line that links to the GitHub issues page: a step of the Action finds
  that release on GitHub and passes `-Since`. When [RELEASE-NOTES.md](RELEASE-NOTES.md) has a
  `## Since <that release>` section, its summary goes first, then the versions (26.51.4). CurseForge
  players see only this text, and a release spans many versions (it was this version's section
  alone until 0.35.321). Past 30,000 characters the oldest are cut, with a link to the full history;
- the release before it, by hand: `-Since 0.35.294`, or the script reads your `v*` git tags;
- as a "release".

**One-time setup (the maintainer):**
1. On CurseForge, make an API token: authors.curseforge.com, your account, **API tokens**.
2. On GitHub, add it as a repository secret named **`CF_API_TOKEN`**:
   [Settings > Secrets and variables > Actions > New repository secret](https://github.com/Perpetuator-LLC/flow-wow/settings/secrets/actions/new).
   Never put the token in a file or a commit.

Done 2026-11-08: the CurseForge token is named **`GH_Publisher`** (CurseForge's API tokens
page), saved on GitHub as `CF_API_TOKEN`. To replace it, make a new token there, update the
secret, and delete `GH_Publisher`. The first upload with it: 0.35.97 (CurseForge file 9515510).

Without the secret, the Action only warns ("not uploaded to CurseForge"), and releases still work.

**An existing release** (one from before the secret, or one whose upload failed): on GitHub,
open **Actions > CurseForge > Run workflow** and enter its tag (for example `v0.35.96`). Or run
`gh workflow run curseforge.yml -f tag=v0.35.96`.

**By hand:** `$env:CF_API_TOKEN = "<token>"`, then
`powershell -ExecutionPolicy Bypass -File tools\curseforge-upload.ps1 -Zip dist\Flow-<version>.zip`.
`-DryRun` shows what it would upload without a token.

## Blizzard addon policy (already met)
- The addon is free, and its code isn't obfuscated.
- It doesn't automate gameplay: suggestions only. Casting needs a key press or click, and in
  combat the key stays on one spell for the whole fight.
