# tools

- `fetch_hotfixes.py <build> <Table> <out.json> [ids]` - public Forever hotfix list for one table (product wowf).
- `gen_data.py <csv dir> --build <full build> [--hotfixes <dir>] [--hotfix-build <n>] [--vendor data.json]` - writes Data.lua.
- `gen_zones.py <maps csv dir> <SpellName.csv> <build> [--out Zones.lua]` - writes Zones.lua (zone names, continents and
  centres from UiMap / UiMapAssignment; gathering spell ids from Data.lua's lootCasts and SpellName).
- `gen_baseline_prices.py <snapshot.json> [--out BaselinePrices.lua]` - writes the bundled Forever auction baseline
  (itemID -> copper, with market and capture time) from a snapshot such as `forever-prices-2026-11-27.json`.
- `gen_gather_nodes.py <ItemSparse.csv> Zones.lua --nodes nodes.lua --herbs Herbalism.md --ores Mining.md` - writes GatherNodes.lua (GatherLite MIT skills, Classic wiki CC BY-SA zones; see LICENSE-GATHER-NODES).
- `gen_leveling.py --prices prices.json --classic-items data.json --csv <csv dir> --era <era csv dir>` - writes `LevelingData.lua`. Prices choose the routes and are not stored in the addon.
- `verify_api.py <wow-ui-source checkout> *.lua` - checks every API, event, template and font object we use exists in
  Blizzard's Forever UI source (run by `tests/run.sh <path>`). `host_api.py` lists client globals that aren't in it.

## Inputs each release was built from

| Release | Client build | Kept at |
|---|---|---|
| 1.8.3 | 1.60.1.71427 (tables + that build's hotfixes; ItemSparse hotfixes include the hotfix-only recipe items 274049 and 288206; Zones.lua rebuilt for 71427; CommunityDrops from DropTables b29fbc0) | `<deb-db2 export folder>/1.60.1.71427/csv` |
| 1.8.2 | 1.60.1.71346 (tables + hotfixes refetched Dec 12; Zones.lua rebuilt for 71346; CommunityDrops from DropTables fa590e4) | `<deb-db2 export folder>/1.60.1.71346/csv` (client tables unchanged since 1.5.1) |
| 1.5.1 | 1.60.1.71346 (tables + that build's hotfixes; Zones.lua stays on 71139) | `<deb-db2 export folder>/1.60.1.71346/` (CSV exports, hotfix JSON, rebuild command in its README.md) |
| 1.3.0 | 1.60.1.71139 (Data.lua unchanged from 1.2.1; Zones.lua from UiMap + UiMapAssignment) | `<deb-db2 export folder>/1.60.1.71139-maps/` (CSV exports, SHA256SUMS, README.md) |
| 1.2.1 | 1.60.1.71139 (tables + that build's hotfixes) | `<deb-db2 export folder>/1.60.1.71139/` (CSV exports, hotfix JSON, SHA256SUMS, rebuild command in its README.md) |
| 1.2.0 | 1.60.1.71037 (tables) + 70959 hotfixes | `<deb-db2 export folder>/1.60.1.71037/` (CSV exports, hotfix JSON, SHA256SUMS, rebuild command in its README.md) |
| 1.2.0 (first build, d939aec) | 1.60.1.70959 tables | `<deb-db2 export folder>/1.60.1.70959/` (same 10 tables, byte-identical to 71037's; `cmp` command in its README.md) |

Rebuild 1.2.1's Data.lua:

    D=<deb-db2 export folder>/1.60.1.71139
    tools/gen_data.py $D/csv --build 1.60.1.71139 --hotfixes $D/hotfixes-71139 \
      --vendor <nexus-data.json> --out Data.lua

Rebuild 1.2.0's Data.lua:

    D=<deb-db2 export folder>/1.60.1.71037
    tools/gen_data.py $D/csv --build 1.60.1.71037 --hotfixes $D/hotfixes-70959 --hotfix-build 70959 \
      --vendor <nexus-data.json> --out Data.lua
