# Building a Flow window

For anyone (a person or an AI assistant) adding or changing something the player sees and clicks. Flow has its own
parts: use them, so every window looks and answers the same, and a rule is changed in one place. What each is called in
the code, and why, is in [ARCHITECTURE.md](ARCHITECTURE.md) ("UI helpers").

**Before you make a part by hand, look here.** `tools\lint.ps1` refuses a hand-made text box, and refuses more hand-made
buttons, tooltips, close buttons, ticks and scroll frames than a file already has.

**Not for these parts:** secure buttons (anything that casts, uses or targets), the game's own frames and anything
protected. They have their own rules: "Blocked actions" and "WoW: Forever quirks" in [CLAUDE.md](../CLAUDE.md).

## Which part for which job

| You need | Use | Where |
|---|---|---|
| A title bar | `ns.theme:TitleBar(f, "Flow <Name>", icon)`: it also makes `f` a Flow window | `Modules/Theme.lua` |
| A background | `ns.theme:PaintGround(texture, alpha)` | `Modules/Theme.lua` |
| Windows in the right order | nothing: the title bar does it. Without one: `ns.windows.Register(f)` | `Modules/Windows.lua` |
| Moving, and its place kept | `ns:MakeMovable(f, save, true)` | `Core.lua` |
| A button with words | `ns.theme.PanelButton(parent, words, width, height)` | `Modules/Theme.lua` |
| A box to type in | `ns.ui.TextBox(parent, opts)` | `Modules/UI/TextBox.lua` |
| Many lines, to write or to copy | `ns.ui.TextArea(scroll, opts)` | `Modules/UI/TextBox.lua` |
| "Press a key": a window that waits for one | `ns.ui.CatchKeys(frame, opts)`: see [below](#waiting-for-a-key) | `Modules/UI/KeyCatch.lua` |
| "Is the player typing?" | `ns.ui.Typing()`: the text box that has the keyboard, Flow's or the game's, or nil | `Modules/UI/KeyCatch.lua` |
| A menu, or a pick from a list | `ns.menu:Open(items)` | `Modules/Menu.lua` |
| A tooltip with fixed lines | `ns.TipOnHover(region, lines)`; a line that is `{ left, right }` has its second part at the right edge (26.53.173) | `Core.lua` |
| A tooltip you fill yourself | `ns.Tip(region, anchor)`, then `GameTooltip` | `Core.lua` |
| A tooltip beside a button in one of the game's windows, whatever "Tooltips where WoW shows them" says | `button.flowTipBeside = true`, then `ns.Tip` or `ns.TipOnHover` (26.53.305) | `Core.lua` |
| How wide a tooltip is | nothing: `ns.Tip` and `ns.TipOnHover` do it, wider with Ctrl (26.53.257). One that calls `SetOwner` itself: `ns.TipOwn(tip, owner)` right after it, before the lines. Let long lines wrap, and never set a width by hand | `Modules/UI/TipWidth.lua` |
| A tooltip that follows a click | `ns.TipAgain(rows, cells, button)` as the last line of the function that fills a list or grid: the tooltip on screen, if it's one of theirs, is written again for what's under the mouse now | `Core.lua` |
| A route step's tooltip | `ns.nav:FillTooltip(tip, goal, footer)`, and `ns.stepTip.Keep(owner)` so Ctrl changes it at once | `Modules/Nav/StepTip.lua` |
| A tooltip that writes a line for each thing of a list | `ns.tipRows.Short`, `.Blocks`, `.Cut` (they keep it to 3 lines, 15 with Ctrl, "and N more") | `Modules/TipRows.lua` |
| Rows that light something when pointed at | `ns.hoverList` | `Modules/HoverList.lua` |
| A row, line or button that shows an item | `ns.priceChart.AltClick(region, itemOf)`: Alt + click opens its price chart | `Modules/Items/PriceChart.lua` |
| Rows, or things side by side (`across`), to drag into another order | `ns.ui.DragRows(list, opts)` | `Modules/UI/DragRows.lua` |
| A setting, on the thing it changes | `ns.settings:AddCheck{ window = "...", under = "...", ... }` | `Modules/Settings.lua`, `SettingsHomes.lua` |
| A button on one of the game's windows | `ns:Register("gameButton", ...)` | `Modules/GameButtons.lua` |
| A tick, or one of a few choices, with its words | `ns.ui.Check(parent, opts)`; a setting: `ns.settings:AddCheck` | `Modules/UI/Check.lua` |
| A dropdown: many to pick from by eye, each row with a picture of itself | `ns.ui.Drop(parent)`, `d:Put({ words, swatch, tip, items }, width, up)`; on a page, a row with `drop = def` in the lines of choices | `Modules/UI/Drop.lua` |
| Lines of choices: a name and what to choose from beside it, or a row of ticks | `ns.ui.ChoiceLines(page, { width, label, again })`: see [below](#lines-of-choices) | `Modules/UI/ChoiceLines.lua` |
| A bar (health, a cast, time left) | `ns.ui.Bar(parent, { name, area })`: a status bar in the style the player picked. A plain texture whose length Flow sets: `ns.bars.Fill(texture, r, g, b, a)`. Never give either a picture of its own | `Modules/UI/Bar.lua` |
| A bar for one cast, with its icon, name, seconds and a thin line for the whole of something longer | `ns.castFace.New(frame)`, then `Lay`, `Say`, `Secs`, `Whole` (26.53.290); moved by `ns.castLine` | `Modules/UI/CastFace.lua` |
| Letters on a bar, in the font the player picked | `ns.style.Letters(text, size)`; colours by class or green: `ns.style.Colour()` | `Modules/UI/Style.lua` |
| A row of tabs with icons, one line tall, that always fits | `ns.ui.Tabs(parent, opts)` | `Modules/UI/Tabs.lua` |
| The + or - of a heading that folds | `ns.ui.FoldSign(texture, folded)`: a picture, never a typed "+" or "-" before the words | `Modules/UI/Drawer.lua` |
| A heading that opens like a drawer: a bar, and a light panel round what belongs to it | `ns.ui.Drawer(parent, { left, right, edge, faint })`, `d:Put(top, lid, bottom)`: see [below](#a-drawer-under-a-heading) | `Modules/UI/Drawer.lua` |
| Words, a place or a look written again and again | `ns.ui.Say(fs, words)`, `ns.ui.Across(f, y, x)`, `ns.ui.New(f, key, ...)`: only what's new is written | `Modules/UI/Same.lua` |
| An icon whose click waits for something (a fight's end) | `ns.ui.WaitMark(button, true)`: a pulsing gold glow and a small clock; `false` takes it off | `Modules/UI/WaitMark.lua` |
| A close button, a scroll area, a list | not shared yet: see [below](#not-shared-yet) | |

## A whole window

Everything here works today. Copy it, and drop what you don't need.

```lua
local frame
local function build()
    local f = CreateFrame("Frame", "FlowExample", UIParent)
    f:SetSize(300, 200)
    f:SetPoint("CENTER")
    f:EnableMouse(true)                                  -- clicks don't go through to the world
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Example", "Interface\\Icons\\INV_Misc_Note_01")

    -- Where the player left it, then Ctrl-drag to move it.
    local p = ns.db.example.point
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, ns.PointIn(function() return ns.db.example end, "point"), true)

    tinsert(UISpecialFrames, "FlowExample")              -- Escape closes it
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)  -- our own: the game's can't close it in a fight

    f.count = ns.ui.TextBox(f, { width = 60, numeric = true, max = 3, tip = "How many to make.",
        onCommit = function(_, text) ns.db.example.count = tonumber(text) end })
    f.count:SetPoint("TOPLEFT", 12, -(ns.theme.TITLE_H + 10))

    f.go = ns.theme.PanelButton(f, "Start", 100, 22)
    f.go:SetPoint("BOTTOMLEFT", 12, 12)
    f.go:SetScript("OnClick", function() ns.example.Start() end)
    ns.TipOnHover(f.go, { "Start", "Makes as many as the box says." })   -- the first line is gold
    f:Hide()
    return f
end

function ns.example.Show()
    frame = frame or build()
    ns.ui.Put(frame.count, ns.db.example.count or 1)     -- Escape in the box goes back to this
    frame:Show()
end
```

(`ns.db.example` comes from an `ns:OnLoad`; one character's own data also needs `ns:PerCharacter`.)

A new window is named "Flow <Name>" everywhere, joins the list of names in CLAUDE.md, and gets its line in the Flow
menu's Windows.

## Text boxes

```lua
local name = ns.ui.TextBox(f, { width = 160, onCommit = function(box, text) save(text) end })
local find = ns.ui.TextBox(f, { width = 160, search = true, onChange = function(box, text) filter(text) end })
```

- `onChange(box, text, user)`: at every letter. `user` is false when Flow put the text there.
- `onCommit(box, text)`: Enter, Tab or a click elsewhere, whether the text changed or not.
- `onLeave(box, kept)`: the cursor has left. `onEnter(box)`, `onEscape(box)`: instead of the house rule. Say why beside it.
- `search = true`: Escape empties the box, and leaves it when it's empty.
- `tip`: a sentence, a list of lines, or a function giving one. `justify`, `max`, `numeric`, `height` as you'd expect.
- **Always fill a box with `ns.ui.Put(box, text)`**, never `SetText`: that's what Escape goes back to.
- Tab goes round the boxes of one window in the order they were made. Boxes on a row of their own pass `form = row`;
  another order is `ns.ui.TabOrder(form, { a, b, c })`.
- Never `box:SetScript("OnTabPressed", ...)` (or Enter, Escape, focus, text): it takes the house rule away. Lint refuses it.

Many lines go in a scroll frame:

```lua
f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
f.scroll:SetPoint("TOPLEFT", 12, -(ns.theme.TITLE_H + 8))
f.scroll:SetPoint("BOTTOMRIGHT", -32, 40)
f.edit = ns.ui.TextArea(f.scroll, { max = 2000 })        -- readOnly = true: a text to select and copy
```

`onFocus(box, has)` hears the keyboard come and go; `onPutBack(box)` that something typed in a read-only text was undone (26.53.120).

**A text to copy out of the game goes in Flow Copy** (`ns.copyBox:Show(title, lines)`), never in a box of your own: it selects the text, takes the
keyboard and says how copying stands (`C.Say`). `ns.copyBox:View` opens it to read. An add-on can't write the clipboard (`CopyToClipboard` is for the game's own
code, and calling it only raises the "blocked" message), so never say "copied" for anything but a Ctrl+C that was seen.

## Waiting for a key

```lua
ns.ui.CatchKeys(cover, { whileShown = true, onKey = function(key) if key == "ESCAPE" then cover:Hide() else take(key) end end })
cover:Show()                                             -- it waits; Hide() ends it
```

**A text box always comes first** (26.53.114). While one has the keyboard, Flow's own or the game's, the catcher lets go of it whole and
hears nothing, not even Escape; it has it again when the box is left. Flow Key Bindings took Ctrl+C from Flow Copy before that. Flow Buttons,
Flow Look, Flow Spells, Flow Settings and Flow Key Bindings all wait this way, and lint refuses `EnableKeyboard`, `SetPropagateKeyboardInput`
and `GetCurrentKeyBoardFocus` anywhere else.

- Without `whileShown`, `ns.ui.Catch(frame, true)` starts it and `false` ends it (Flow Spells: the window itself waits, for one row).
- Starting it leaves a box of Flow's that has the cursor, for the player just asked for a key. A box of the game's is never touched.
- `onAside(aside)`: say it when the window stays on the screen meanwhile, as Flow Key Bindings does.
- A test has nobody typing, whatever the player does; it puts a box in `ns.ui.typing` and calls `ns.ui.LookKeys()`.

## Menus

```lua
ns.menu:Open({
    { text = "Sort by", title = true },
    { text = "Name", radio = true, checked = by == "name", func = function() sortBy("name") end },
    { text = "Price", radio = true, checked = by == "price", func = function() sortBy("price") end },
    { sep = true },
    { text = "Hide what you can't use", checked = hide, stay = true, func = toggle, tip = "Shown again when you can." },
})
```

`checked` alone is a tick, with `radio` one of a few choices; `disabled` greys a line; `right` is a right-click; `stay`
keeps the menu open. `swatch = fn(texture)` paints a strip at the line's right and `try = fn(on)` shows what it would do while it's pointed at (26.53.252). A line that can be ticked and opens a menu of its own takes `opens = true`, `func` (its menu) and
`tick` (on or off): it's drawn with a box to click, and Ctrl + click on the line ticks too (26.52.81). A menu built from several places goes through a safe builder like `ns.menu:RouteItems()`: one failing
line mustn't stop it opening.
One entry with a few ways to do it is `{ section = true, entry = true, text = "Skip this step", sub = { ... } }`: one row that pulls out its `sub`, in plain
words like the lines beside it (26.53.112). A list built elsewhere finds such an entry by a field of its own (`skip`), never by its words.

**Every option stands in the menu of what it changes** (26.53.210): right-click what you see and change it. A few everyday choices
first, the rest under named sections, which a menu opened with `ns.menu.Fold` shows as one row each. A window of Flow's gets its menu with its title bar
(`ns.theme:TitleBar`): the cog and a right-click on the bar open it, filled by the ticks whose `window` is its home
(`S:WindowItems(window)`). Rows of your own go first (`S.HOMES[window].rows`); one that stands for a tick in shorter words says
`same = "<the tick's label>"`, and `find = { "words" }` helps the search. Flow's page in the game's Options is for globals only
(docs/ARCHITECTURE.md, "Where a setting lives").

A bar's right-click menu (Flow Buffs, Flow Cooldowns) is one list, `X.MenuRows()`, which its `editPane` (its tab of Flow HUD) draws too, and which the search of Flow's page looks through (`S.HOMES`, `hud`). Its choices of a few are `ns.menu.Radio(kind, choice, text, isOn, set, tip)`, the way it grows
`ns.menu.GrowParts(kind, choice, get, set, auto)`, a size in one row with - and + `step = fn(1 or -1), says = fn` (26.53.227), the way to Flow Edit Mode `ns.editPanes.MoveRow(key)`. Where things stand in room they don't fill is `ns.AlignShift(where, free)`, and after
a change `ns.editPanes.Again(key)` repaints its open pane (26.52.111). An icon that opens a menu and
lets every other click through to the world takes `ns.RightOnly(frame)`, after its scripts are set (26.52.75).

## Rows you point along

```lua
local hover = ns.hoverList.New("example", function() light(nil) end)     -- what shows when none is pointed at
-- for each row, `pitch` apart:
ns.hoverList.Cover(row, pitch, row:GetHeight())                          -- no gap between rows, so no flicker
row:SetScript("OnEnter", function(self) hover:Enter(self); light(self.id) end)
row:SetScript("OnLeave", function(self) hover:Leave(self) end)
```

## Rows that show an item

Alt + click on an item opens its price chart (Flow Prices), in the bags and in every list of Flow's. Any new list that shows one:

```lua
row:SetScript("OnClick", function(self) pick(self.item) end)              -- its own click first, if it has one
ns.priceChart.AltClick(row, function(self) return self.item and self.item.id end)   -- the item's number or link now, or nil
```

- With Alt alone held the chart opens **instead of** the row's own click, so that click can't also post, buy or sell. Give it the
  row's buttons that do such a thing too. With no item, another key held, or the player's setting off, the row's own click runs.
- A click handler set again later (`SetScript` in a refill) takes it away: set the handler once and change what it calls.
- An item's own tooltip then says so by itself, under Ctrl. A tooltip of your own words adds `ns.priceChart.ClickHint(row)` (nil when
  it wouldn't work). A click test: `ns.tests.AltClicks(t, "a row", row, id, own)` (`Modules/Tests/ItemAltClick.lua`).
- Never on a secure button. Where Alt + click already means something (some of Flow Banker's cells), `itemOf` gives nil.

## Rows you drag

```lua
ns.ui.DragRows(list, {                                -- list: the frame the rows stand in; rows made once and filled again
    rows = rows,
    item = function(row) return row.line and row.line.at end,   -- which thing it shows, 1 to n (several rows may be one thing); nil: stays put
    name = function(i) return stops[i].name end,                 -- the words that go with the mouse
    onMove = function(from, to) move(from, to) end,              -- let go somewhere else in the list
    onScroll = function(way) scrollBy(way) end,                  -- -1 or 1, near the list's top or bottom
})
```

`across = true` (26.52.83) for things beside each other, left to right: the line is upright (the gear set icons on your bags). `still = true`:
the key that moves windows moves nothing here (the list stands on one of the game's windows). A thing made later: `ns.ui.DragRow(list, row)`.

A click stays the row's own `OnClick`. Let go outside the list, or a right-click, moves nothing. **Always give buttons that do
the same** (an arrow up and down): not everybody can drag. The key that moves windows still moves the window.

## House rules

1. **Tab and Shift+Tab** go through every box of a form, and round. The text is selected on the way in.
2. **Enter** keeps what you typed and leaves the box. **A click elsewhere** keeps it too.
3. **Escape** in a box puts back what was there and leaves it. With no box in use, it closes the window.
4. **The keyboard is the player's.** Nothing takes it by itself, unless the player just asked for that box. A window that
   waits for a key lets a text box go first ([Waiting for a key](#waiting-for-a-key)).
   A box left with the cursor in it stops their character from moving.
5. **Every window stacks whole.** No `SetFrameStrata`, `SetFrameLevel` or `SetToplevel` of your own; a child's level is its
   parent's plus something.
6. **Colours come from `ns.theme`**, so both palettes and both looks work. Never colour alone: say it in words or a shape.
7. **Words must fit**, also a long item or zone name. A `PanelButton` shrinks or cuts its own and shows the whole on
   hover. For a label, give it two sides (left and right) and `SetWordWrap(false)`, or room for two lines.
8. **It works in a fight.** Windows open, close and move in one; the close button hides with our own click. Never touch a
   secure frame then.
9. **A tooltip says what a click does**, in a sentence, on anything whose words don't.
10. **Everything you can click has a click test.** Tab is tested for you: one self-test goes round every form of every Flow
    window (`Modules/Tests/TextBox.lua`). A window with boxes that is made when it's first opened goes on that test's list.

Leaving a house rule needs a reason the player would agree with (Enter sends in Flow Chat), written beside it.

## A tick and its words

```lua
local c = ns.ui.Check(parent, { onClick = function() ... end })            -- radio = true: a round one, for one of a few
c:SetPoint("TOPLEFT", 12, y)
c:Put("Swing timer on every press", 260, on, { "Swing timer", "What it does." }, enabled)
```

`Put` says everything at once and can be called again on the same one: its words, the width of the row (box and words; longer words
are cut with "..." and stand whole in the tooltip), ticked or not, its tooltip, and `false` when it can't be changed now (grey, box
and words; let the tooltip say why). A click on the words is a click on the box. Flow HUD is made of
them; the ticks other windows still make by hand move here with the stage below.

## Lines of choices

```lua
local lines = ns.ui.ChoiceLines(page, { width = 850, label = 90, again = fill })   -- again: after a click, to draw the page anew
lines:Begin()
local y = lines:Draw({
    { key = "look", label = "Look", options = { { "flat", "Flat", "its tooltip" }, { "shaded", "Shaded" } }, get = fn, set = fn },
    { ticks = { { key = "on", label = "Show it", tip = "...", get = fn, set = fn } }, cols = 2 },                   -- cols: in columns
    { key = "fill", label = "Bars", drop = def, up = true },     -- a dropdown (ns.ui.Drop); up: its list opens upward, off the samples under it
    { head = "In a group" },
}, 40)                                  -- from 40 under the page's top; -> where the next thing goes
lines:End()
```

Many lines go in **cards** (26.53.239), a small heading over each, in two columns:

```lua
local CARDS = { { key = "size", title = "Size and place", col = 1 }, { key = "bars", title = "Bars", col = 2 } }   -- a row says card = "size"
lines:Cards(rows, CARDS, 40)            -- -> where the next thing goes; lines:CardsHigh(rows, CARDS): how high, beforehand
```

A row can take **a number of your own** (26.53.317): `own = { id, least, most, now = fn, tip }` puts "Own" after its options, and a box beside it while that's the one. It's lit by
itself while `get()` is none of the options, so a number that came from elsewhere (dragged, or saved when other sizes were offered) is seen for what it is.
Past its bounds it's put right as the box is left, and words say so. Whole numbers; 139.2 counts as an option of 139. A few sizes and Own, never a long row of
numbers. In a menu's rows (`PaneRows`) each round one of the choice carries the same `own` (with `get` and `set`) and its `value`: Flow Cast Bar's Width and Height.
`lines:Box(key)` is the box, for tests; `lines:Forget()` as the page is hidden.

A card without a row isn't there, and each keeps its column, so nothing jumps to the other side when a choice brings more lines. `said = true` on
a row: the heading says its label already. The unit frames' and the nameplates' page are made so; any other page of Flow HUD can be.

Every page of Flow HUD but the buttons' own rows is made of them (26.53.219). What doesn't fit on a line goes on the next. A click test
finds one with `lines:Find("look", "shaded")`. A right-click menu's rows are turned into them by `ns.editPanes.PaneRows(rows, name)`.

## A row of tabs

```lua
local row = ns.ui.Tabs(parent, { height = 16, below = 2, right = 18,        -- below: how far down what's under it starts; right: room kept free
    onClick = function(tab, button) ... end, onEnter = ..., onLeave = ... }) -- tab.key says which
row:SetPoint("TOPLEFT", 8, y); row:SetPoint("TOPRIGHT", -8, y)
row:Put({ { key = "Fishing", icon = texture, name = "Fishing", number = 123, dim = nothingHere } }, width)
row:Choose("Fishing", hovered)          -- the one that's kept, and the one whose contents show now when that's another
```

They always fit: the names go first, then the numbers, the icons stay (`U.TabFit`, pure). `stretch = true` gives one tab's name the room the
others leave, `mark` puts a letter in gold after its icon. The chosen one has a gold line under it and gold words. `Put` can be called as
often as you like: a key keeps its frame (`row.tabs[key]`), so nothing flickers under the mouse. The Flow Router's professions are one
(`Modules/Nav/ProfDrawer.lua`, 26.52.125). The tabs of Flow Buttons, Flow Banker, Flow Auctions and Flow Quest Log are still their own.

## A drawer under a heading

```lua
local d = ns.ui.Drawer(f, { left = 4, right = 4, edge = true })   -- edge: a thin line where it ends; faint = 0.6: only that much of the tint
d:Put(top, lid, bottom)                                           -- from f's top, down is minus: where the bar starts, its height, where the panel ends
d:Put(top, lid, nil)                                              -- folded: the bar alone
```

Two flat tints of one colour (`ns.theme.DRAWER`) and no border. They are pictures on `f` itself: the heading you click (a button of its own, the
whole bar), the rows and what lights up under the mouse stand over them. Leave a few pixels between `bottom` and what comes next, and give what's
inside 3 over and under it. It only decorates: draw it in a `pcall` and let the rows stand without it. The Flow Router's "On your way" is one
(`M.PaintWay`), and the Flow Tracker's, fainter because the world shows through (`RT.PaintWay`), 26.53.167. Folding itself stays the window's.

## Not shared yet

Make these by hand for now, exactly as below, so the stage that moves them finds them all alike. Lint will say the count
went up: write the new number in `tools/ui-counts.txt` in the same commit. That's fine for these; it's there so nobody
does it without knowing.

| Part | By hand, for now |
|---|---|
| The window itself, the close button | the example above |
| A scroll area | `CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")` |
| A list with the mouse wheel | rows made once and filled again (`Modules/Items/Banker.lua`), `ns.hoverList` for pointing |

## Adding or changing a part

1. **Two windows need it, or will.** One window's own thing stays in that window.
2. **Look for it first**: grep the table above and `Modules/UI/`. A part that exists gets an option, not a sister.
3. A new part is one file in `Modules/UI/`, on `ns.ui`, called `ns.ui.Part(parent, opts)`, listed in `Flow.toc` after
   `Modules\UI\TextBox.lua`. It returns the game's frame, so `SetPoint` and `Show` work as usual. It has its house rules
   inside and its options are plain words.
4. **Keep the deciding apart from the drawing**: a function that takes values and gives an answer (`ns.ui.NextBox`) can be
   tested without a window.
5. Its tests go in `Modules/Tests/<Part>.lua`: the pure part, and a click test that calls its handlers.
6. Move at least one window onto it in the same change. A part nobody uses is a guess.
7. Add it to the table here and to ARCHITECTURE.md, give its line in `tools/lint.ps1` (`$uiKinds`) the words to say, and
   lower the counts: `powershell -ExecutionPolicy Bypass -File tools\lint.ps1 -LowerUiCounts`.
8. Say in the changelog what a player will notice, window by window.

## Next stages

Planned, not started. Stage 1 (text boxes, this page, the lint check) landed in 26.52.32 to 26.52.34. The counts are what
lint finds today; the rest is in [the DRY audit](proposals/DRY-AUDIT.md) (M17, M18, M25).

| Part | Suggested | Today | Risk |
|---|---|---|---|
| Window with close button, Escape and kept place (M17) | `ns.windows.New(name, { title, icon, w, h, point, alpha, save, key, esc })` in `Modules/Windows.lua`; the X alone as `ns.ui.Close(f, onClose)` for windows that aren't moved whole | 26 close buttons in 25 files | **Medium.** A window's place after a reload and after a screen change. Flow Price Ladder, Flow Batch and Flow Look have no Escape today, Flow Look no X: decide each, and say so |
| Button | `ns.ui.Button(parent, words, { width, height, onClick, tip })`; `ns.theme.PanelButton` stays as its older name | 71 in 32 files | **Low.** Never a secure one |
| Tick (M25) | `ns.ui.Check(parent, opts)` (there since 26.52.57) | the rest, in 14 files | **Low to medium.** Flow Settings' rows also feed its search and its subjects: move those last, or not |
| Tooltip (M18) | `ns.TipOnHover(region, lines, anchor)`: one more argument on what exists | 14 raw `SetOwner` in 12 files, and about 150 filled by hand | **Low** for fixed lines. **Medium** for the loops: their colours differ today, and which one is the standard is the maintainer's choice, before the work starts |
| Scroll area | `ns.ui.Scroll(parent, { ... })`: the wheel, and the bar hidden when all fits | 12 in 10 files | **Low** |
| List | `ns.ui.List(parent, { rowHeight, make, fill, onHover })` on `ns.hoverList` | about 10 files with a wheel of their own | **Medium.** Clicks on rows that move under the mouse; rows with a secure button stay out |

**How to split it** so that sessions working at the same time never share a file:

1. **One session makes all the parts**, each with one window moved onto it, and lands. Nobody else starts before that.
2. **Then by area, not by part**: a file has buttons, ticks and a close button, so splitting by part puts three sessions in
   it. Each area moves everything in its files, in one or two versions:

   | Area | Files with something to move |
   |---|---|
   | A. `Modules/*.lua`, `Modules/Advisor/` | 22 |
   | B. `Modules/Items/`, `Modules/Gear/` | 11 |
   | C. `Modules/Crafting/`, `Modules/Quests/` | 6 |
   | D. `Modules/Nav/` | 13 |

   Tests go in a new file per area (`Modules/Tests/Ui<Area>.lua`). Only `Flow.toc`, `CHANGELOG.md`, `docs/RELEASE-CHECK.md` and
   `tools/ui-counts.txt` are shared: settle them when rebasing (the counts are one line a file; or run `-LowerUiCounts` again).
3. **Lists last**, one window at a time, each tried in the game before the next.
4. When a part's count is 0, lint refuses it outright, as it does a text box.
