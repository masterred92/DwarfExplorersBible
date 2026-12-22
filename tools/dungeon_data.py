"""python3 tools/dungeon_data.py /path/to/DropTables_Data/Data.lua > DungeonData.lua"""
import re
import sys
from collections import Counter
from pathlib import Path
import json

# Read data as text, never execute the upstream Lua file.
zones = Path(__file__).with_name('dungeon-bosses.txt').read_text().splitlines()
records = {}
names = json.loads(Path(__file__).with_name("dungeon-names.json").read_text())
for line in Path(sys.argv[1]).read_text().splitlines():
    if line.startswith('DropTablesData.version = '):
        version = line.split('"')[1]
    match = re.match(r'^\[(\d+)\]=\{buckets=', line)
    if not match:
        continue
    body = line.split('from={')[0]
    n = sum(map(int, re.findall(r'opened=(\d+)', body)))
    counts = Counter()
    for item, seen in re.findall(r'\[(\d+)\]=\{drops=(\d+)', body):
        counts[int(item)] += int(seen)
    label = re.search(r',name="([^"\\]+)"', line)
    records[match[1]] = (label[1] if label else '', n, counts)
assert len(records) > 100
print('-- Forever Drop Tables contributors, https://github.com/valcheffnet/DropTables')
print('-- Adapted boss samples, CC BY-SA 4.0. See LICENSE-DROPS. Snapshot', version)
print('local _, ns = ...\nns.DungeonData = {')
for zone in zones:
    name, floor, ids = zone.split('|')
    print('  [' + json.dumps(name) + '] = { entry = ' + floor + ',')
    for npc in ids.split():
        label, n, counts = records.get(npc, ('', 0, {}))
        label = label or names.get(npc, "")
        pairs = [f'{k},{v}' for k, v in sorted(counts.items())
                 if (v >= 2 or k >= 200000 or n <= 6) and v <= n and v * 30 >= n
                 and k not in (21524, 21525, 2589, 2592, 4306, 4338, 14047)]
        print('    [' + npc + '] = {' + json.dumps(label, ensure_ascii=False) + ',' + str(n)
              + (',' if pairs else '') + ','.join(pairs) + '},')
    print('  },')
print('}')
