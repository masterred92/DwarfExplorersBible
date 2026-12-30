<p align="center"><img src="media/logo.png" alt="Dwarf Explorer's Bible logo" width="200"></p>

# Dwarf Explorer's Bible (WoW: Forever) v2.3.0

Click the minimap icon to toggle the guide, Shift-click for budget levelling or right-click for settings. Drag to move it. Use **Settings** in the guide or **Options > AddOns > Dwarf Explorer's Bible** to adjust alerts, tooltips, sharing, upgrade range and budget. Changes save immediately.

- `/deb options` opens settings.
- `/deb minimap on|off|reset` controls the launcher.
- `/deb resetui` restores the guide, tracker and minimap positions without clearing data.

## Dungeon & Twink Planner

Open **Dungeons** with `/deb dungeons` or use `/deb twink 29` for an exact target from 1 to 60. Click the character, dungeon or slot button to choose from a list. Right-click to go backwards. Each character and class preview remembers its build. **Auto** uses the character level, or the top of the current bracket in PvP. Select Auto again to clear a custom level.

- **PvP** adds survival weight. **PvE** focuses on role performance. **Levelling** gives extra credit to upgrades with a known gap before the next meaningful replacement.
- Click a dungeon heading to focus it. Click again to return. Click items to pin them for that character. **My pins** shows your list without disturbing the crafting tracker. **Owned** uses equipped items and recorded bag and bank counts. Log into alts and open their banks to refresh them.
- **Upgrades** omits owned items and uncertain swaps. **Top slots** picks one unowned upgrade per slot across the catalogue. **All** also shows sidegrades, items with effects to inspect and changes that need a manual weapon comparison. Hover for source, stat changes, possible enchants and the next known candidate. **Retry** refreshes client item data.
- Points are estimates from reported stats and readable weapon DPS. The weighting tables in Dungeons.lua are editable design assumptions. Class previews start without gear. A gear snapshot from a higher level may already outperform the target bracket, so use the class preview when planning a new character. The planner does not simulate rotations, procs, caps, random suffixes, simultaneous gear sets or travel time. Check training, quests, faction, difficulty and enchant eligibility in game. Some tooltip checks require English.
- The planner compares items in the same slot, separating two-handed weapons. It looks for at least 10% more weighted points. A replacement already eligible gives zero levels. An unknown replacement gives no longevity bonus. A known gap with a complete item cache adds 5% of the gain per level, capped at 12 levels. Each dungeon scores only its best positive unowned gain per slot, including that bonus in Levelling. A missing item or source can change the estimate. Entry levels are lower bounds, not recommended group levels.

### Balling on a Budget

Type `/deb budget` for the current character or click **Balling on a Budget** for the selected character. This resets the target to your recorded level and uses levelling weights. Choose a different build if needed. Check bags and bank first, then see one dungeon with the most remaining upgrade slots. If nothing worthwhile turns up, keep levelling. Use **Clear filters** for the full list.

The shortcut skips dungeon gains under 10%, gear with a known better option in fewer than four levels, and drops seen in fewer than five openings total or under 10% of the sample. The included quest is exempt from the sample rule. Rare drops do not cut short the estimated lifetime of an accessible item in this view. These filters are heuristics. They do not check the route, group availability or completion of quests.

- `/deb budget 25` sets the saved cap to 25 silver per enchant (the default). `/deb budget 0` only suggests materials or scrolls already recorded on that character. Tips and the resale value of owned stock are excluded.
- Hover to see the estimated cheapest supported option. Open your own Enchanting window to record learned direct enchants. Refresh bags and open the bank after upgrading DEB. On your current character, Shift-click a priced budget pick to add one enchant's requirements to Shopping. It never buys or enchants. Existing quantities are topped up, not duplicated.
- Budget.lua pairs direct enchant spell IDs with possible scroll IDs. Check [Forever spells](https://www.wowhead.com/forever/spell=7863) and [items](https://www.wowhead.com/forever/item=273478) by ID. A scroll ID does not establish availability. The planner needs a recorded scroll or a dated AH quote no more than three days old. Missing, undated, baseline, legacy-market and stale AH prices never count as free. Material estimates also accept vendor prices. Confirm actual listings and enchant restrictions before spending.

### Where dungeon gear comes from

DungeonData.lua adapts [Forever Drop Tables contributors](https://github.com/valcheffnet/DropTables) snapshot 2026.12.22.14 under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). See LICENSE-DROPS for full credits. The sample covers 23 dungeons and includes non-equipment IDs filtered by the client. The bundled extraction filters sparse observations, common cloth and holiday hats. An optional installed DropTablesData can supply further observations. Counts are per opened corpse, not guaranteed boss rates. DEB displays one representative source per item per dungeon and never adds overlapping samples.

[Forever Twinking](https://forevertwinking.com/database/dungeons) informed dungeon entry estimates and NPC labels (look up /npcs/ followed by the creature ID). [Wowhead Forever](https://www.wowhead.com/forever/item=7001) provides the additional Blackfathom quest example and item references for the suggested enchant scroll IDs. This is a sampled dungeon list. World rewards, PvP vendors, crafts and most quests are outside its coverage.

New, unambiguous party-instance equipment sightings are remembered privately by item ID, NPC and zone. Open Dungeons again to see them. Nothing is sent to other players. Unseen patch additions need new observations or an updated dataset. To rebuild, review tools/dungeon-bosses.txt, tools/dungeon-names.json and the upstream data licence, then run `python3 tools/dungeon_data.py /path/to/DropTables_Data/Data.lua > DungeonData.lua` and `sh tests/run.sh`.


## Plan a craft across characters

Open **Alt Needs** with `/deb needs`. Click the crafter button to choose an alt and profession. Choose the character who will wear the gear. The level button previews up to ten more levels for that character. Gold entries may still need training. A pattern's skill requirement is separate from the level needed to wear the item.

For example, skin leather on your hunter while your rogue levels. At 150 Leatherworking the rogue can still use learned patterns. [Expert Leatherworking](https://www.wow-professions.com/forever/leatherworking-trainers) requires level 20 and 125 skill to raise the cap to 225. Click **Gear** to switch to **Skill-ups** for a list of learned recipes ranked by estimated buy-all cost per skill point. These are estimates for the recorded skill, subject to the profession cap.

Click a plan, click **Track** in Upgrades, or right-click a Materials recipe to track one craft. A new choice replaces the old one. The draggable checklist follows your same-faction characters on that realm and updates out of combat. Scroll for long lists. Hover for stock, gathering or drop locations, and vendor or auction estimates. Click a reagent to inspect it or Shift-click with the Auction House open to search.

- **Tracker off** hides the checklist while keeping the plan. Use `/deb track` to restore or `/deb track stop` to clear it.
- Counts use recorded bags and banks. Open each character's professions and bank to refresh them. A plan never reserves, moves or buys items. Unknown binding counts only the crafter's stock. Missing prices stay unpriced.

### Sound controls

- `/deb recipesound off` mutes the first personal loot discovery of an unknown recipe for an eligible character. Multiple copies and corpses share a discovery. DEB checks the loot window, your loot receipt, recorded skills, known recipes and transfer restrictions.
- `/deb tiesound off` mutes tied group loot. Only a tie for the highest winning Need or Greed roll plays a sound, once per drop. Manual rolls are excluded.
- Replace `off` with `on` to enable either sound. Both use the SFX channel.

## Find a crafted upgrade

Open **Upgrades** or type `/deb upgrades`. Log in on each character, open unfiltered profession windows and visit the bank to update your records. Use the character button to cycle through your same-realm, same-faction roster. Each character needs a gear snapshot from this version.

- **Known** shows possible upgrades you or an alt can craft. Green **Ready in bags** means the crafter had the materials in their bags when last scanned. Blue **Transfer materials** means you need a bank withdrawal or a transfer from another character. Red **Missing** shows how many more units you need, with names when space allows.
- Choose **All slots** to filter by an equipment slot. Stat changes appear alongside item level when available. Hover to see the full comparison.
- Right-click an item to hide it for the selected character, including alerts for that item. Open **Hidden** and right-click it again to restore it. The slot filter also applies to hidden items.
- **Other players** lists tradable outputs from the catalogue when no eligible crafter is recorded. It cannot see who on the server knows the recipe.
- **Upcoming** previews five levels by default. Set the range with `/deb upgrades 0` through `/deb upgrades 10`.
- Hover for stat changes, material locations and estimated shortfall costs. Click to inspect the recipe. Shift-click adds one craft to Shopping, which recalculates what you need as you collect materials.
- Use `/deb upgrades off` or `/deb upgrades on` to control chat alerts. Alerts wait for combat to end. Retry refreshes missing item data.

Candidates fill empty slots or raise item level. Compare actual stats, training, unique effects and requirements before spending gold. Class and skill text checks use English tooltips. Some restrictions, alternate reagents and specializations may be unavailable. Equipment combinations that would displace both hands are omitted. Offline data can go stale. Equipment stays local.

Integrations can call `DEB_API.GetCraftableUpgrades(characterKey, levelsAhead)` to get copied rows and a scan status. Omit the key for the current character. Check status and query again once item data loads.

New in 1.9.1: `/deb alts` tracks crafting Legacy milestones at 150, 225 and 300; shopping and craft tooltips show craft cost vs buy price; `/deb chef` applies Master Chef's cooking yield.

In 1.9.0: an alt roster (`/deb alts`) with gold, professions and last seen; recipe tooltips name alts who know or can learn a recipe; click an alt to filter Materials by their professions.

In 1.8.0: gathering routes for herbs and ore: `/deb gather`, node skills and the best zones for your skill, on tooltips.

In 1.7.0: a Treasure tab and "Found in" tooltip lines for the chests, crates, lockboxes and trunks you open.

In 1.6.0: where each recipe is learned ("Learn from:"), a passive fishing log with catch rates, and an "Open in Forever Fishing" link when that addon is installed.

[![MasterRed](https://img.shields.io/badge/MasterRed-Play%20smarter%20%7C%20Know%20more-DB353A?labelColor=141416)](https://github.com/masterred92) ![Independent developer](https://img.shields.io/badge/Independent-Developer-E7E7EA?labelColor=141416)

**Turn any material into a plan.** Discover recipes, compare estimated crafting returns, find vendors and farming spots, and build a shopping list across your characters. Designed for WoW: Forever.

[Explore the MasterRed addon collection](https://github.com/masterred92)


[![Tests](https://github.com/masterred92/DwarfExplorersBible/actions/workflows/tests.yml/badge.svg)](https://github.com/masterred92/DwarfExplorersBible/actions/workflows/tests.yml) [![WoW: Forever](https://img.shields.io/badge/WoW%3A%20Forever-Interface%2016001-c8a165)](https://github.com/masterred92/DwarfExplorersBible/blob/main/DwarfExplorersBible.toc) [![Release](https://img.shields.io/github/v/release/masterred92/DwarfExplorersBible?label=release)](https://github.com/masterred92/DwarfExplorersBible/releases) [![License: MIT](https://img.shields.io/github/license/masterred92/DwarfExplorersBible)](https://github.com/masterred92/DwarfExplorersBible/blob/main/LICENSE)

**What can I make with this?** Pick any material and Dwarf Explorer's Bible shows every recipe that uses it, estimated auction value from your available price sources, and where the result goes next.

- **Pick a material:** Alt-click any item (bags, chat links, loot, the AH), type `/deb linen cloth`, paste a link, or use the search box. Results show as you type and match the start of words: "copp" finds Copper Bar and Handful of Copper Bolts.
- **Every recipe that uses it:** profession, skill level (orange when it's above yours), the other reagents, and whether you know the recipe. "Show only" boxes (Known, My professions, Has a price) are remembered; only My professions is ticked at first.
- **Prices and profit:** the latest auction price for the material, every reagent and every crafted result, the reagent cost, and the estimated profit after the 5% AH cut. Each price says which addon it came from.
- **Follow the chain:** the chain strip (from recipe data, not your page history) shows this material, the recipe you point at and that result's most profitable next step; before you point at one, it shows this material's own most profitable chain. It stays on the last row you pointed at. Click a row (or a step in the strip) to open that item. Back and the breadcrumb walk the chain back. "Made from" flips to the recipes that create the item.
- **Drops from:** Look up a material to see community observations and sample sizes. Scroll the expanded list to compare mobs and see your own drops alongside the reference.
- **Tooltip line:** "Used in N recipes (Dwarf Explorer's Bible)", with its price and source. Herb seeds show their camp uses (plant at a Greenhouse, hybridize at a Seed Hybridizer, which can fail since the Nov 19 hotfix; Scarce Herb Seeds can only be planted), Black Lotus says a vendor sells it, and the potion copies that can't go into recipes say so.
- **Five tabs:** Materials, Shopping, Seeds, Alts and Treasure (`/deb`, `/deb shop`, `/deb seeds`, `/deb alts`, `/deb treasure`).
- **Bags and bank:** counts per character (the bank is read while it's open and remembered). Tooltips say "You have 6 (2 bags, 4 bank)"; hold Shift for your alts' counts and the price's age.
- **Shopping list:** add a recipe's missing mats or single items. Each line is sorted into Vendor (grouped by remembered merchant, with a copper subtotal), Grab from Alt or AH. With the Auction House open, clicking a line types its name into the AH search and runs it; nothing is ever bought for you. A line with no known price says so instead of counting as 0g. Hover a crafted item to see craft cost vs buy price when every price is known.
- **Alts:** a roster of your characters on this realm (level, professions, gold, rested, last seen), who can craft a recipe, and who has the mats. Crafting professions show Legacy marks at 150, 225 and 300, plus the closest next mark across your characters. Recipe tooltips add one line such as `Alts: Thoric (Known), Brann (Alchemy 225)`. Click a roster row, or `/deb alts filter <name>`, to see that alt's professions in Materials without relogging. `/deb alts tooltip` hides the recipe line; `/deb alts remove <name>` forgets a deleted alt.
- **Make now and Best skill-up:** show only what your bags and bank can craft now (optionally with your alts' mats), or sort by orange, yellow, green and cheapest per expected skill point. Best skill-up also shows a leveling route to 300 in the lower pane for Tailoring, Leatherworking, Blacksmithing, Engineering, Alchemy, Cooking and First Aid. Pick Cheapest or Fewest materials, add the short mats to Shopping, and train at 75, 150 and 225. Enchanting, Mining, Herbalism, Skinning and Fishing are not covered yet. Trainer learn skills start as estimates and are replaced when you open a trainer. Camp stations such as a Loom stay off unless you include them. Totals are expected skill-ups, not a guarantee.
- **Seeds:** herb seeds, the Greenhouse and the Seed Hybridizer in your bags, what each seed is reported to grow into, and whether you're ready to plant. The seed tooltip lists exact bag and slot locations ("In your bags: bag N slot M"); nothing is planted or used for you.
- **Buy all vs mats in bags:** profit if you buy every reagent, and out-of-pocket profit using what you already hold.
- **Remembered vendors:** every merchant you open is remembered (name, zone, subzone, crafting goods, price, limited stock). Merchants in your zone come first.
- **Farm here / nearest spot:** "Farm here: <zone> (<mob>, <rate seen>%)", "Mine here: <zone>" or "Nearest: <zone> (mine)", built only from what you (and Bible users you share with) have seen: counted mob drops and their zones, your gathering, and merchants.
- **Treasure:** every world chest, crate or barrel you open, and every lockbox, junkbox, trunk, crate or clam you open from your bags (fished-up treasure included), is remembered with its zone and subzone and what was inside. A material's or recipe's tooltip says "Found in: Battered Chest, Westfall (3 of 12 opened)"; a lockbox or trunk's says what it opens into and the Lockpicking skill its lock needs (from the client's own tables), and where it dropped or was fished up. The Treasure tab lists containers by zone (yours first), then the ones you open from your bags, then other zones nearest first, with the top contents ("Copper Bar 4/10": seen in 4 of 10 openings). Contents are only what players saw, not full loot tables. Chests are named from their tooltip, so point at one before you open it; until then it's "Unnamed container". Coordinates aren't recorded. Pick Pocket loot isn't counted yet. Shared with your group like other sightings.
- **Learn from:** recipe, pattern, plan, formula and schematic tooltips (and recipe rows in the Materials list) say what they teach and at what skill, then where to get them: merchants you or your group have seen selling them (with limited stock), mobs that dropped them (with counts), and containers they came out of. A recipe no item teaches is "Learned with the profession" or "Trainer or quest". Anything nobody has seen yet in Forever says "Source not confirmed yet", followed by the WoW Classic source as a hint ("In Classic: sold by ...").
- **Fishing log:** every catch is recorded with its zone and the pool's name (or "Open water"). Fish tooltips show "Pool, Zone: N% of M catches" once a spot has 20 catches ("learning" before that), and catches are shared like other sightings. Nothing is cast or automated. Hovering a fishing pool lists its top 5 catches the same way ("No catches logged yet" until you've fished it). The client doesn't say which pool a catch came from, so point at the pool once and DEB files your catches there; with no pool known they are "Open water". `/deb fishlog` shows what the fishing log last saw.
- **Forever Fishing link:** if [Forever Fishing](https://www.curseforge.com/wow/addons/forever-fishing) (by Hamish336) is installed, fish you've caught get a Fishing button in the guide and a tooltip line that open its Fishing Journal with its own `/fish journal` command. Without it, no link is shown. DEB doesn't bundle or read Forever Fishing.
- **LDB launcher** for Titan Panel, ChocolateBar and other broker displays.

<p align="center"><img src="media/screenshots/banner.png" alt="Dwarf Explorer's Bible banner" width="560"></p>
<p align="center"><img src="media/screenshots/mockup-guide.png" alt="Dwarf Explorer's Bible preview" width="560"></p>

## Gallery guide

Recommended order for genuine in-game captures: Materials (search and recipe list), crafting chain, farming/vendor callout, Shopping, Seeds, and Alts. Show current source and age labels when demonstrating estimated prices. The existing mockup-guide image above is an illustrative design preview, not a current in-game screenshot.

## Price sources
Dwarf Explorer's Bible reads prices from whichever price addon you already use. The first valid source in your order wins. Stale and undated estimates are explicitly labelled; future-dated provider observations are ignored:

| Source | API used | Forever (16001) build |
| --- | --- | --- |
| [PriceLog](https://github.com/masterred92/PriceLog) (mine) | `KennyPriceLog.GetLatest(itemID)` | Yes |
| [Auctionator](https://www.curseforge.com/wow/addons/auctionator) | `Auctionator.API.v1.GetAuctionPriceByItemID` | Yes (341, Oct 13 2026) |
| [TradeSkillMaster](https://tradeskillmaster.com) | `TSM_API.GetCustomPriceValue("DBMarket")`, then `DBMinBuyout` | Not yet; works when it ships one |
| [Auctioneer (Forever)](https://www.curseforge.com/wow/addons/auctioneer-forever) | `AucAdvanced.API.GetMarketValue` | Yes (4.0.0) |
| Dwarf Explorer's Bible scan | prices it sees in AH searches **you** do | Always on |
| Forever baseline | bundled `BaselinePrices.lua`: 598 crafting-reagent prices from `forever.normal.horde.us`, captured 27 Nov 2026 | Always last; any live source beats it |

No price addon? It still works: every AH search you make (browse or commodity) is cached. It never searches on its own.
Change the order with `/deb prefer auctionator` or `/deb order tsm,auctionator,scan`; `/deb sources` shows the order and what's installed.

On the buy side a vendor's price wins over a dearer AH price. A price that's missing stays missing: profit shows as unknown, never as 0g.

## Sharing sightings
In a party, raid or guild, Dwarf Explorer's Bible users also share the merchants they've opened and where they gathered herbs, ore, leather and fish, fishing catches per pool and the containers you opened (a separate hidden addon channel, `DEBDATA`, so 1.2.1 users are unaffected). The same rules as drop sharing apply: only out of combat, only party, raid, guild and instance chat, small throttled messages, and each source stays tied to the player who first sent it. Received text is checked and cleaned, and at most 30 sources are kept. `/deb export` shows your drop string (line 1, readable by 1.2.1) and your sightings string (line 2); `/deb import` takes either line or both.

**Realm-wide sharing (1.8.0, on by default):** DEB also exchanges those sightings with other Dwarf Explorer's Bible users on your realm through a hidden channel named DEBShare (it never shows in a chat frame and nothing is ever typed into it). It sends a trimmed copy of your own sightings, a few messages a minute, never in combat or instances, and keeps what it receives apart from your party and guild data. Only the records described above are sent: no gear, gold or chat. Like any addon message, each one shows your character name to the players who receive it. Turn it off with `/deb share off` or the checkbox at the bottom of the window; `/deb share on` turns it back on.

## Seeds (reported)
What a planted seed grows into is not in the game files (planting summons a crop; the server decides the loot). The Seeds tab uses what [Icy Veins reported](https://www.icy-veins.com/wow-forever/news/greenhouse-blueprint-found-how-herbalism-seeds-work-in-wow-forever/): Commonplace Herb Seeds grow Peacebloom or Earthroot, Uncommon grow Silverleaf or Kingsblood, Scarce grow Ghost Mushroom. Unusual Herb Seeds have no report yet. Hybridizing is decided by the server and can fail.

## Where the recipes come from
The recipe list (2,097 recipes across Alchemy, Blacksmithing, Comprehension, Cooking, Enchanting items, Engineering, First Aid, Fishing, Herbalism, Leatherworking, Mining, Poisons, Skinning and Tailoring) comes from **WoW: Forever's own client tables plus the server hotfixes Blizzard has pushed on top of them** (build 1.60.1.71427), so it has Forever's reagents and skill levels, not vanilla's: for example Minor Healing Potion in Forever uses an Empty Vial, Mild Spices and Peaceblooms, and the Tanning Rack turns grey at 125 since the Nov 9 hotfix. `tools/fetch_hotfixes.py` and `tools/gen_data.py` regenerate it after a patch or hotfix. `tools/gen_baseline_prices.py <snapshot.json>` rebuilds the bundled Forever baseline prices in `BaselinePrices.lua`. Recipes whose item Blizzard still keeps out of the game files (for example the Artisan's Tier Fel Leather pieces) are listed under the recipe's name and marked "Not released yet". The row tooltip also lists any tool a recipe needs in your bags. Skill levels are where a recipe turns yellow and grey, coloured against your own skill. Each time you open a profession window the addon also records what you know and adds any recipe the bundled list doesn't have. A few camp changes Blizzard made on the server only (the Nov 19 hotfix: Hybridize Seeds can fail, Scarce Herb Seeds can't be hybridized) are applied from Blizzard's hotfix notes; Blizzard hasn't published the failure chance, so the addon only says it can fail.

Which item teaches which recipe, and at what skill, comes from the same client tables (ItemEffect, ItemXItemEffect, ItemSparse); recipes learned with the profession come from SkillLineAbility. Trainers and quest rewards aren't in the client, so DEB doesn't claim them. The "In Classic" hints come from [nexus-devs/wow-classic-items](https://github.com/nexus-devs/wow-classic-items) (MIT; see LICENSE-RECIPE-SOURCES). Classic drop chances are not copied. Forever sources come only from what players see in game.

Which bag items open for loot (lockboxes, trunks, crates, clams) and the Lockpicking skill of their lock come from the client's ItemSparse and Lock tables. No chest locations or contents are bundled: the client doesn't have them, and Treasure only shows what players have opened.

## Kills and material drops

DEB records identifiable player or party kills from the Forever client's PARTY_KILL event. Restricted identities may leave gaps, especially inside instances. The kill counter starts when you upgrade. Older records count as looted corpses. Reopening a recently recorded corpse or receiving the same shared snapshot twice adds nothing.

Rates on the material page are the share of opened corpses containing the material. Corpses without a loot window are outside this sample. DEB keeps trade goods and crafting reagents, skips unreadable windows, and excludes gathering, skinning, containers, fishing and Pick Pocket. The expanded list shows community, DEB and personal counts when available. Your own observations are included in the DEB sample. Only your observations are exported to other DEB users. Use `/deb export` and `/deb import` to exchange snapshots manually. DEB also shares personal snapshots with party and guild members using the addon.

CommunityDrops.lua uses observed WoW Forever data from [Forever Drop Tables contributors](https://github.com/valcheffnet/DropTables), snapshot b29fbc0d47a7439a178d79f92926951821ac5d83. Its adaptation to crafting materials is licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). See LICENSE-DROPS for contributor notices. With a newer compatible DropTables_Data installed, DEB reads its observations instead. To regenerate, run `python3 tools/gen_community_drops.py /path/to/data/shared.json`.

**Reagent cost** uses the vendor price for reagents a vendor sells (thread, flux, vials, spices, dyes), as Auctionator's crafting view does: learned from merchant windows you open, else Forever's listed price. Everything else uses the auction price. Black Lotus, which Blizzard says a Forever vendor sells, is never costed above the vendor price once you've seen that vendor's window. Profit is shown only when every reagent and the result have a price, so a missing price can't make a recipe look better than it is.

## How it's different
Reverse lookups exist ([Recipe Master by BrenoLudgero](https://www.curseforge.com/wow/addons/recipe-master), ATT, Auctionator's crafting info, TSM's crafting tab, CraftSim on retail, Crafting Dictionary on retail), but they either track which recipes you're missing, price recipes you already know, or start from the recipe rather than the material. This one starts from the material, prices every option from your own AH addon, and lets you walk the chain material > intermediate > final, like the Guide in Terraria.

## Commands
`/deb` (or `/craftguide`) open · `/deb <name, link or itemID>` · `materials` · `shop` (`shop <item> [count]`, `shop clear`, `shop cleardone`) · `seeds` · `alts` (`alts roster`, `alts craft`, `alts mats`, `alts tooltip`, `alts filter <name>|me`, `alts remove <name>`) · `sources` · `prefer <id>` · `order a,b,c` · `tooltip` · `altclick` · `chef` (`chef off`, `chef on`, `chef 0-5`) · `export` · `import` · `report` · `help`. Source ids: `pricelog`, `auctionator`, `tsm`, `auctioneer`, `scan`, `baseline`.

Craft cost vs buy price uses your usual price sources. If PriceLog or MatTooltip is installed, DEB can also read their AH prices for that comparison. If neither is installed, missing prices stay unknown. `/deb chef` is off until you set your Master Chef rank; rank 5 treats cooking as 1.5 expected items per craft.

With a compatible PriceLog, expanded tooltips display seven-day asking-price observations, not completed sales.

## Download
- **CurseForge:** [Dwarf Explorer's Bible on CurseForge](https://www.curseforge.com/wow/addons/dwarf-explorers-bible)
- **Optional support:** [Sponsor MasterRed on GitHub](https://github.com/sponsors/masterred92) to help fund testing and updates. Every feature stays free.
- **GitHub:** [Releases](https://github.com/masterred92/DwarfExplorersBible/releases) · [Issues](https://github.com/masterred92/DwarfExplorersBible/issues)
- **More by Kenny:** [PriceLog](https://github.com/masterred92/PriceLog) · [MatTooltip](https://github.com/masterred92/MatTooltip) · [NeutralFlip](https://github.com/masterred92/NeutralFlip) · [GoldPerSpot](https://github.com/masterred92/GoldPerSpot) · [all WoW: Forever addons](https://github.com/masterred92/wow-forever-addons)

## Install
Put the `DwarfExplorersBible` folder in `World of Warcraft\_forever_\Interface\AddOns\` and restart the game or `/reload`.

## In-game test checklist (launch day)
1. Listed in AddOns with its icon.
2. Hover Linen Cloth: "Used in N recipes (Dwarf Explorer's Bible)". Alt-click it: the guide opens on Linen Cloth.
3. `/deb copper bar` opens Copper Bar; the chain strip shows Copper Bar's own chain. Point at a row: the strip switches to it and stays after the mouse leaves. Click the row: that item opens, and Back returns.
4. Type "copp" in the search box: results appear as you type; Enter opens the top one. Untick My professions, `/reload`: it stays unticked.
5. In the open world, kill two identifiable mobs of one type. Loot one corpse and reopen it. The tooltip should gain two recorded party kills and one looted corpse.
6. Open each profession window: your known recipes turn green and your skill shows; a Forever-only recipe appears with "from your profession window".
6b. `/deb alts` lists this character. Log in on an alt, open a profession, then on the main hover a recipe that alt knows: one `Alts:` line. `/deb alts filter <alt>` shows that alt's professions in Materials. `/deb alts tooltip` hides the line. `/deb alts remove <deleted>` drops a gone character. The roster line shows Legacy marks and the closest next 150 / 225 / 300 crafting mark.
6c. Hover a crafted shopping item or recipe: craft vs buy appears when prices are known. `/deb chef 5` raises cooking expected yield to 1.5. In combat, Alt-click does not open the guide.
7. With Auctionator installed and a scan done, prices say "(Auctionator)". Turn it off: an AH search you do shows "(Dwarf Explorer's Bible scan)".
8. `/deb prefer scan` and `/deb sources` show the new order; it survives `/reload`.
9. Titan Panel or another broker display shows the launcher.

## Credits
- Idea from Kenny's mate, who asked for "the Guide from Terraria, but for WoW, with auction prices".
- Inspired by the Guide NPC in Terraria (Re-Logic) and the tModLoader Recipe Browser mod's way of showing "what can I make from this". No code from either.
- Recipe data: WoW: Forever 1.60.1.71427 client tables and server hotfixes; vendor-sold flags and the "In Classic" recipe source hints from [nexus-devs/wow-classic-items](https://github.com/nexus-devs/wow-classic-items) (MIT, Copyright (c) 2019 Nakroma; see LICENSE-RECIPE-SOURCES).
- Gathering routes: node skill levels from [Wuild/GatherLite](https://github.com/Wuild/GatherLite) (MIT, Copyright (c) 2019 Wuild; its scripts/nodes.lua only, no location data) and Classic zone lists from the [Classic WoW Wiki](https://classic-wow-archive.fandom.com/wiki/Herbalism) (CC BY-SA); see LICENSE-GATHER-NODES.
- Forever Fishing is by Hamish336 (All Rights Reserved). DEB only checks whether it's loaded and runs its documented `/fish journal` command; none of its code or data is included or read. [Forever Fishing on CurseForge](https://www.curseforge.com/wow/addons/forever-fishing).

## Licence
MIT. Written from scratch; no code copied from other addons. Free, no paid features. It doesn't automate anything: it only shows information, only caches AH prices from searches you make yourself, and only reads loot windows you open.

## Development
`tests/run.sh [path-to-wow-ui-source-forever]` runs `luac -p`, luacheck, the mock-client tests (every price source is mocked) and (with a path) an API check against Blizzard's Forever UI source. GitHub Actions runs the tests on every push. `tools/fetch_hotfixes.py <build> <Table> <out.json>` downloads that build's server hotfixes for one table, and `tools/gen_data.py <csv-dir> --build <build> --hotfixes <dir> [--vendor data.json]` regenerates `Data.lua` from the client tables with the hotfixes applied (the header comment in `gen_data.py` lists the tables; `--list-hidden` prints the item IDs whose ItemSparse hotfixes to fetch). `tools/gen_recipe_sources.py <data.json> <zones.json>` regenerates `RecipeSources.lua` from nexus-devs/wow-classic-items. `tools/gen_baseline_prices.py <snapshot.json>` regenerates `BaselinePrices.lua` from a Forever auction snapshot. Pushing a `v*` tag packages a full release with [BigWigsMods/packager](https://github.com/BigWigsMods/packager) and publishes it to CurseForge and GitHub Releases (project IDs are in the TOC).

## More from MasterRed

- [Price Log](https://github.com/masterred92/PriceLog)
- [Mat Tooltip](https://github.com/masterred92/MatTooltip)

## Addon developers

Integrate with DEB through the [public addon API](docs/API.md), including optional Alt-click ownership registration.
