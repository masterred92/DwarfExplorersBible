#!/usr/bin/env python3
"""Builds GatherNodes.lua: the Herbalism and Mining skill each node asks for, and the zones it grows in (a Classic hint).

Usage: tools/gen_gather_nodes.py <ItemSparse.csv> <Zones.lua> --nodes nodes.lua --herbs Herbalism.md --ores Mining.md
       [--out GatherNodes.lua]

--nodes is scripts/nodes.lua from github.com/Wuild/GatherLite (MIT, Copyright (c) 2019 Wuild): the skill a Forever node
asks for and, where it has them, the skill levels it turns yellow, green and grey at. Nothing else of GatherLite is used
(its location database comes from Wowhead and is not bundled).
--herbs / --ores are the tables of the Classic WoW Wiki pages Herbalism and Mining
(classic-wow-archive.fandom.com, CC BY-SA, via https://www.fandom.com/licensing): Classic zone lists. A zone list is kept
only when the wiki's minimum skill equals GatherLite's for the same node; the zones must be in Zones.lua.
<ItemSparse.csv> names the items (herb names match exactly; ores are listed in ORE_ITEM below)."""
import argparse, csv, re, sys

ap = argparse.ArgumentParser()
ap.add_argument("itemsparse"); ap.add_argument("zones")
ap.add_argument("--nodes", required=True); ap.add_argument("--herbs", required=True); ap.add_argument("--ores", required=True)
ap.add_argument("--out", default="GatherNodes.lua")
args = ap.parse_args()

# Ore node (GatherLite name) -> the item it gives. IDs checked against ItemSparse names below.
ORE_ITEM = {"copper_vein": 2770, "tin_vein": 2771, "silver_vein": 2775, "iron_deposit": 2772, "gold_vein": 2776,
            "mithril_deposit": 3858, "truesilver_deposit": 7911, "dark_iron_deposit": 11370, "small_thorium_vein": 10620,
            "rich_thorium_vein": 10620, "heavy_thorium_vein": 10620, "hakkari_thorium_vein": 10620,
            "incendicite_mineral_vein": 3340, "lesser_bloodstone_deposit": 4278, "indurium_mineral_vein": 5833,
            "cold_iron_deposit": 219401, "starsilver_vein": 219486, "greater_moonstone_formation": 219515}
# Wiki ore row -> GatherLite node name.
WIKI_ORE = {"Copper": "copper_vein", "Tin": "tin_vein", "Incendicite": "incendicite_mineral_vein", "Silver": "silver_vein",
            "Iron": "iron_deposit", "Indurium": "indurium_mineral_vein", "Gold": "gold_vein",
            "Lesser Bloodstone": "lesser_bloodstone_deposit", "Mithril": "mithril_deposit", "Truesilver": "truesilver_deposit",
            "Dark Iron": "dark_iron_deposit", "Small Thorium": "small_thorium_vein", "Rich Thorium": "rich_thorium_vein"}
ZONE_ALIAS = {"hillsbad foot hills": "Hillsbrad Foothills"}   # typos on the wiki

def norm(s): return re.sub(r"[^a-z]", "", s.lower())

names = {}
for r in csv.DictReader(open(args.itemsparse, encoding="utf-8")):
    names.setdefault(norm(r["Display_lang"]), []).append((int(r["ID"]), r["Display_lang"]))
item_name = {i: n for v in names.values() for i, n in v}
for i in set(ORE_ITEM.values()):
    assert i in item_name, f"ore item {i} not in ItemSparse"

zones = set(re.findall(r'^\s*\["([^"]+)"\] = \{ map', open(args.zones, encoding="utf-8").read(), re.M))
zone_ci = {z.lower(): z for z in zones}

# GatherLite nodes: kind, ids, name, levels.
src = open(args.nodes, encoding="utf-8").read()
nodes = []
for m in re.finditer(r'InsertObject\("(ore|herb)",\s*\{[^}]*\},\s*"([^"]+)",\s*"[^"]*",\s*(\{[^}]*\}|nil)', src):
    kind, name, lv = m.group(1), m.group(2), m.group(3)
    levels = [int(x) for x in re.findall(r"\d+", lv)] if lv != "nil" else []
    # A lone minimum of 1 is a placeholder for objects with no real skill requirement; skip it.
    if levels and not (len(levels) == 1 and levels[0] <= 1): nodes.append((kind, name, levels))

def table(path):
    rows = []
    for line in open(path, encoding="utf-8"):
        c = [x.strip() for x in line.strip().strip("|").split("|")]
        if len(c) >= 4 and c[0] not in ("Name", "Ore (Veins)") and not c[0].startswith("---"): rows.append(c)
    return rows

def zone_list(text, skipped):
    out = []
    for raw in [x.strip() for x in text.split(",")]:
        z = zone_ci.get(ZONE_ALIAS.get(raw.lower(), raw).lower())
        if z and z not in out: out.append(z)
        elif not z and raw not in ("-",): skipped.add(raw)
    return out

wiki = {}   # node name -> (min, [zones])
skipped_zones, notes = set(), []
for c in table(args.herbs):
    if c[1].isdigit():
        wiki[norm(c[0])] = (int(c[1]), c[3])
for c in table(args.ores):
    n = WIKI_ORE.get(c[0])
    if n and c[1].isdigit(): wiki[n] = (int(c[1]), c[4])

out_items = {}
for kind, name, levels in nodes:
    if kind == "herb":
        hits = names.get(norm(name), [])
        if len(hits) != 1: notes.append(f"skipped herb {name}: {len(hits)} items named like it"); continue
        item, title = hits[0][0], hits[0][1]
        key = norm(name)
    else:
        item = ORE_ITEM.get(name)
        if not item: notes.append(f"skipped ore {name}: no item mapped"); continue
        title, key = " ".join(w.capitalize() for w in name.split("_")), name
    zl = []
    if key in wiki:
        wmin, ztext = wiki[key]
        if wmin == levels[0]: zl = zone_list(ztext, skipped_zones)
        else: notes.append(f"{name}: wiki says skill {wmin}, GatherLite {levels[0]}: no zones kept")
    out_items.setdefault(item, []).append((kind, title, levels, zl))

def q(s): return '"' + s + '"'
lines = ["-- GENERATED by tools/gen_gather_nodes.py. Do not edit by hand.",
         "-- Skill levels: GatherLite scripts/nodes.lua (github.com/Wuild/GatherLite, MIT, Copyright (c) 2019 Wuild; see LICENSE-GATHER-NODES).",
         "-- Zones: Classic WoW Wiki Herbalism and Mining pages (classic-wow-archive.fandom.com, CC BY-SA; see LICENSE-GATHER-NODES).",
         "-- Row per item: \"kind;node name;orange,yellow,green,grey (or just the minimum);classic zone,zone\". A hint, not confirmed for Forever.",
         "local _, ns = ...", "ns.GatherNodes = {"]
for item in sorted(out_items):
    rows = [f"{k};{t};{','.join(map(str, lv))};{','.join(zl)}" for k, t, lv, zl in sorted(out_items[item], key=lambda x: x[2][0])]
    lines.append(f"  [{item}] = {{ " + ", ".join(q(r) for r in rows) + " },")
lines.append("}")
open(args.out, "w", encoding="utf-8").write("\n".join(lines) + "\n")
print(len(out_items), "items,", sum(len(v) for v in out_items.values()), "nodes,", sum(1 for v in out_items.values() for r in v if r[3]), "with Classic zones")
print("zones not in Zones.lua:", sorted(z for z in skipped_zones if z))
for n in notes: print("note:", n)
