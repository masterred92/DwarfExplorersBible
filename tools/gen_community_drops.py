"""Build CommunityDrops.lua from Forever Drop Tables data/shared.json and DEB recipes."""
import collections
import json
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parents[1]
source = json.loads(pathlib.Path(sys.argv[1]).read_text())
recipes = (root / "Data.lua").read_text().split("  recipes = {", 1)[1].split("\n  },", 1)[0]
materials = {item for item in re.findall(r"(\d+):\d+", recipes)}
rows = collections.defaultdict(list)
names = {}
for cid, mob in sorted(source["mobs"].items(), key=lambda entry: int(entry[0])):
    buckets = mob["buckets"].values()
    opened = sum(bucket["opened"] for bucket in buckets)
    counts = collections.Counter()
    for bucket in buckets:
        for item, record in bucket["items"].items():
            if item in materials:
                counts[item] += record["drops"]
    for item, hits in counts.items():
        if 0 < hits <= opened:
            rows[int(item)].extend((int(cid), hits, opened))
            if mob.get("name"):
                names[int(cid)] = mob["name"]

with (root / "CommunityDrops.lua").open("w") as output:
    print("-- Adapted from Forever Drop Tables contributors, https://github.com/valcheffnet/DropTables", file=output)
    print("-- CC BY-SA 4.0. Material drops per opened corpse. See LICENSE-DROPS.", file=output)
    print("local _, ns = ...", file=output)
    print("ns.CommunityDrops = { built = %d, items = {" % source["built"], file=output)
    for item, triples in sorted(rows.items()):
        print("  [%d] = {%s}," % (item, ",".join(map(str, triples))), file=output)
    print("}, names = {", file=output)
    for cid, name in sorted(names.items()):
        print("  [%d] = %s," % (cid, json.dumps(name, ensure_ascii=False)), file=output)
    print("} }", file=output)
print(len(rows), "materials,", sum(len(v)//3 for v in rows.values()), "mob/material pairs")
