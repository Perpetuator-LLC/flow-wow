# Trading on the auction house: what we know, and the experiments

Notes from working out how Flow should help a player make gold on WoW: Forever, and the
experiments running to test it. Keep this up to date as results come in: it's the memory
between sessions. (Started 2026-12-02.)

## Where the numbers come from

- **Flow's own reads** (best: your realm and faction). Every whole read of the auction house
  keeps the cheapest price per item (`ns.db.ah` prices: `h` every visit, `f` whole reads only)
  and, since 0.35.667, how many were listed and in how many auctions (`qty`, `auctions`, and the
  read before). In game: Flow Prices (Alt + click an item) and the Ctrl tooltip.
- **Public prices** (TradeSkillMaster's free data, all US Forever realms): `tools\save-prices.ps1`
  saves a day's files to `..\flow-market-data\<date>\`. The region file has `avgSalePrice`,
  `saleRate` and `soldPerDay` (real sales), the per-ruleset files `minBuyout` and `marketValue`.
  They differ from your realm's reads (a Hi-Explosive Bomb: 29.5s cheapest in the Normal file,
  12s on your realm), so use them for volume and history, Flow's reads for prices.
- **Vendors**: Wowhead's Forever pages list what each NPC sells, at what price and whether stock
  is limited (`/forever/npc=<id>`, the `sells` list; a zone's NPCs from `/forever/zone=<id>`, with
  their tags). Read through the in-app browser (plain downloads get a page without the data).
  Flow also notes every vendor price you see in game (`ns.db.prices`).
- **Your own trades**: the ledger (`Modules/Items/Ledger.lua`): Flow Trader's buys, every
  auction letter (sold, won, back unsold), every post. `/flow trades`, the Ctrl tooltip,
  Flow Prices' bottom section.

## What we've learned

- **Gathering pays, speculation lost.** By 2026-12-02: your own cloth, leather and herbs sold
  for +2.35g over vendoring them. Flow Trader's resale buys were behind (Eggscilloscope
  Prototype bought at 70s each when the market said 11g, then the market fell to 2g).
- **Vendor gear is a trap.** Rusted Chain Boots and Round Bucklers had listings walking down
  from 94s to 7s; Flow Trader read the tall ones as the usual price and bought to resell. A
  buyer walks to any armour vendor instead. Flow now caps plain (white/grey) vendor armour and
  weapons at 1.5x the vendor's price, in Flow Auctions and Flow Trader (0.35.665).
- **Vendor goods sell above vendor, by how rare they are.** Thunder Bluff's 35 vendors (354
  items) against 13 days of prices:
  - plentiful goods (dyes, spices, thread, flux): 0.9 to 1.5x the vendor price, steady volume;
  - recipes, patterns and limited stock: 2 to 5x (Strong Fishing Pole 9s, 44-65s; Formula:
    Enchant 2H Weapon - Lesser Intellect 5.26s, ~19s; Pattern: Mystic Medium Armor Kit 4.76s,
    ~9.9s);
  - many vendor goods sell for *less* than a vendor charges (vials, Mild Spices, Nightcrawlers,
    food and water): never buy those to resell.
- **Crowded markets don't move.** Thousands of Hi-Explosive Bombs listed: no room to play.
- **The house's cut is 5%** (from your sale letters); the deposit comes back when an item sells.
- **Limited stock means limited stock.** Sewa Mistrunner had no Strong Fishing Pole on
  2026-12-02 (sold out; it restocks on a timer nobody's measured).
- **Merchant's Favor and Craftsman's Writs** (Forever's own): Waylaid Crates pay Favor
  (Apprentice 5/10, Journeyman 10/20 white/green, sometimes doubled); writs pay reputation, not
  Favor. Favor buys recipes (30-45), bags, later a mount; it isn't tradeable. Blizzard said on
  2026-11-19 they're looking at changing it.

## The experiments (posted 2026-12-02, about 23:00, 48-hour auctions)

`/flow exp` in game shows each one's posts, sales, hours to sell and deposits.

| Experiment | Item | Bought | Posted | Hypothesis |
|---|---|---|---|---|
| `vendorflip` | Formula: Enchant 2H Weapon - Lesser Intellect | 1 at 5.26s (Nata Dawnstrider) | 1 at 18.7s | Limited vendor stock sells for 3-5x |
| `vendorflip` | Strong Fishing Pole | none (sold out) | - | (same; buy when Sewa restocks) |
| `wall` | Pattern: Mystic Medium Armor Kit | 3 at 4.76s (Mahu) | 1 at 9.8s, 2 at 29.9s | Listings at 3x make one just under the cheapest sell faster (8 were listed, cheapest 9.9s) |
| `heavykit` | Pattern: Mystic (or Forceful) Heavy Armor Kit | 1 at ~19s (by mistake) | 1 at 24.9s | With few listed, someone pays over the cheapest (20.4s); if unsold, repost just under it |

To read the results: `tools\read-diag.ps1` after a reload (the experiments, the trades and the
mailbox are in it), and the next day's public prices for how many sold across the region.

## Next

- **What actually sells.** Each whole read now keeps how many were listed. Next: compare reads
  listing by listing (seller kept only for the session, never saved): a listing gone well before
  it could expire was most likely bought; the same seller back at a new price was a cancel and
  repost. From that, sales a day per item, checked against the public `soldPerDay`.
- **Flow Market**: one window for the experiments (posts, sales, hours to sell, deposits, profit),
  the sales picture above, and your cost basis per item. Everything it needs is recorded already.
- **More candidates**: other cities' vendors (Orgrimmar, Undercity) the same way; recipes and
  patterns with few listed are the best bets so far.
- **Bags**: Trog Brew, Heavy Wool Bandages and Lesser Mana Potions in the bank may not be worth
  keeping (healing does the job of bandages so far); decide by levelling speed, not by habit.
