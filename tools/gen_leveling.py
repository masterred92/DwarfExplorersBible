#!/usr/bin/env python3
"""Builds LevelingData.lua: start-to-300 profession routes for the Materials Best skill-up guide.

Usage:
  tools/gen_leveling.py --prices prices.json [--classic-items data.json] [--csv DIR] [--era DIR] [--out LevelingData.lua]

Prices are copper per item id (vendor prices from Data.lua win). They choose routes only and are not written
into the addon. Trainer learn skills are estimates (Classic required skill shifted by the Forever yellow change)
until a player opens a trainer. Skill-up chance matches Planner.SkillChance.
"""
import argparse, collections, csv, json, math, os, re, sys

try:
    import pulp
except ImportError:
    sys.exit("pulp is required to generate routes")

PROFS = ["Tailoring", "Leatherworking", "Blacksmithing", "Engineering", "Alchemy", "Cooking", "First Aid"]
PROF_INDEX = {name: i + 1 for i, name in enumerate(
    ["Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering", "First Aid", "Leatherworking",
     "Mining", "Tailoring", "Herbalism", "Skinning", "Fishing", "Poisons", "Comprehension"])}
GATHER = ["Mining", "Herbalism", "Skinning", "Fishing"]
# Ordinary profession stations stay available. Camp and special stations are optional.
ALWAYS_STATIONS = {"Anvil", "Forge", "Cooking Fire"}
TARGET = 300
MAX_STEPS = 22
BIG = 10 ** 7
# Supply rule. A material can be bought only if a vendor sells it or the price snapshot has it, and it is not
# bind-on-pickup or a raid drop. No single material may exceed SUPPLY_CAP over a route from 1 to 300.
SUPPLY_CAP = 3000
# Arcanite Bar and Enchanted Thorium Bar are tradeable and priced, but they are rare, expensive
# specialty bars, so routes leave them out too.
EXCLUDED = {
    15410,  # Scale of Onyxia (Onyxia's Lair)
    17010,  # Fiery Core (Molten Core)
    17011,  # Lava Core (Molten Core)
    17012,  # Core Leather (Molten Core)
    17203,  # Sulfuron Ingot (Molten Core)
    12360,  # Arcanite Bar (Alchemy transmute, rare crystal)
    12655,  # Enchanted Thorium Bar (Enchanting, expensive)
    18562,  # Elementium Ore (Blackwing Lair)
    19017,  # Essence of the Firelord (Molten Core)
}

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def parse_data(path):
    text = open(path, encoding="utf-8").read()
    profs = re.search(r'professions = \{([^}]+)\}', text).group(1)
    names_p = [p.strip().strip('"') for p in profs.split(",")]
    recipes = []
    for row in re.findall(r'"(\d+;\d+;\d+;\d+;\d+;\d+;\d+;[^"]*)"', text.split("recipes = {", 1)[1].split("\n  },", 1)[0]):
        product, mn, mx, prof, yellow, grey, spell, rg = row.split(";", 7)
        reagents = [(int(a), int(b)) for a, b in re.findall(r"(\d+):(\d+)", rg)]
        recipes.append({
            "product": int(product), "min": int(mn), "prof": names_p[int(prof) - 1],
            "yellow": int(yellow), "grey": int(grey), "spell": int(spell), "reagents": reagents,
        })
    def block(name):
        m = re.search(r"\n  " + name + r" = \{", text)
        if not m:
            return ""
        return text[m.end():].split("\n  },", 1)[0]
    buy = {int(a): int(b) for a, b in re.findall(r"\[(\d+)\] = (\d+)", block("buy"))}
    hidden = {int(a) for a in re.findall(r"\[(\d+)\] = true", block("hidden"))}
    starter = {int(a) for a in re.findall(r"\[(\d+)\] = true", block("starter"))}
    teach = {}
    for item, spell, skill in re.findall(r"\[(\d+)\] = \"(\d+);(\d+)\"", block("teach")):
        teach.setdefault(int(spell), []).append((int(item), int(skill)))
    names = {int(a): b for a, b in re.findall(r'\[(\d+)\] = "([^"]*)"', block("names"))}
    return recipes, buy, hidden, starter, teach, names


def parse_sources(path):
    out = {}
    for item, kind in re.findall(r'\[(\d+)\] = "(\w+);', open(path, encoding="utf-8").read()):
        out[int(item)] = kind
    return out


def load_stations(csvdir):
    focus = {r["ID"]: r["Name_lang"] for r in csv.DictReader(open(os.path.join(csvdir, "SpellFocusObject.csv"), encoding="utf-8"))}
    need = {}
    for r in csv.DictReader(open(os.path.join(csvdir, "SpellCastingRequirements.csv"), encoding="utf-8")):
        fid = r["RequiresSpellFocus"]
        if fid not in ("0", ""):
            need[int(r["SpellID"])] = focus.get(fid, fid)
    return need


def load_items(csvdir):
    out = {}
    for r in csv.DictReader(open(os.path.join(csvdir, "Item.csv"), encoding="utf-8")):
        out[int(r["ID"])] = (int(r["ClassID"] or 0), int(r["SubclassID"] or 0))
    return out


def classic_yellow(eradir):
    out = {}
    path = os.path.join(eradir, "SkillLineAbility.csv")
    if not os.path.exists(path):
        return out
    for r in csv.DictReader(open(path, encoding="utf-8")):
        out[int(r["Spell"])] = int(r["TrivialSkillLineRankLow"] or 0)
    return out


def classic_required(path):
    if not path or not os.path.exists(path):
        return {}
    out = {}
    for it in json.load(open(path, encoding="utf-8")):
        for c in it.get("createdBy") or []:
            if c.get("requiredSkill") is not None:
                out[(c.get("category"), int(it["itemId"]))] = int(c["requiredSkill"])
    return out


def chance(yellow, grey, skill):
    if skill < yellow:
        return 1.0
    if skill >= grey:
        return 0.0
    if grey <= yellow:
        return 1.0
    return (grey - skill) / (grey - yellow)


def expected_crafts(yellow, grey, start, end):
    total = 0.0
    for s in range(start, end):
        p = chance(yellow, grey, s)
        if p <= 0:
            break
        total += 1.0 / p
    return total


class Model:
    def __init__(self, recipes, buy, hidden, starter, teach, names, stations, sources, items, era_y, classic_req, snap):
        self.recipes = recipes
        self.buy = buy
        self.hidden = hidden
        self.starter = starter
        self.teach = teach
        self.names = names
        self.stations = stations
        self.sources = sources
        self.items = items
        self.era_y = era_y
        self.classic_req = classic_req
        self.snap = snap
        self.by_spell = {r["spell"]: r for r in recipes}
        self.produced = {r["product"] for r in recipes}
        self.produced_trade = set()

    def load_supply(self, csvdir):
        self.bop = set()
        path = os.path.join(csvdir, "ItemSparse.csv")
        for r in csv.DictReader(open(path, encoding="utf-8")):
            if r["Bonding"] == "1":
                self.bop.add(int(r["ID"]))

    def obtainable(self, item):
        """A material qualifies if it has a vendor price or an auction price, and is not BoP or a raid drop."""
        if item in self.bop or item in EXCLUDED:
            return False
        return item in self.buy or item in self.snap

    def price(self, item, gathered):
        if item in gathered:
            # A token cost keeps a free gathered mat from being spent without limit.
            # In game those mats still count as gathered and add no gold.
            return 1
        if item in self.buy:
            return self.buy[item]
        if item in self.snap:
            return self.snap[item]
        return None

    def learn_of(self, r):
        sp = r["spell"]
        if sp in self.starter:
            return 1, "starter", False
        if sp in self.teach:
            req = min(s for _, s in self.teach[sp]) or 1
            return req, "pattern", False
        classic = self.classic_req.get((r["prof"], r["product"]))
        era = self.era_y.get(sp)
        if classic and era:
            return max(1, classic - (era - r["yellow"])), "trainer", True
        return max(1, r["yellow"] - 25), "trainer", True

    def easy_pattern(self, spell):
        items = self.teach.get(spell) or []
        if not items:
            return False
        kinds = {self.sources.get(i) for i, _ in items}
        # Vendor and quest patterns are easy. Drop sources are not. A pattern with no Classic
        # hint is kept: many Forever recipe items have no recorded drop, and the guide marks the step.
        if kinds & {"vendor", "quest"}:
            return True
        if kinds & {"world", "boss", "zone"}:
            return False
        return True

    def gathered_ids(self, flags):
        ids = set()
        crafted = self.produced
        for item, (cls, sub) in self.items.items():
            if cls != 7:
                continue
            if flags.get("Herbalism") and sub == 9:
                ids.add(item)
            elif flags.get("Mining") and sub == 7 and item not in crafted:
                ids.add(item)
            elif flags.get("Skinning") and sub == 6 and not self.names.get(item, "").startswith("Cured "):
                ids.add(item)
            elif flags.get("Fishing") and sub == 8 and item not in crafted:
                ids.add(item)
        return ids

    def candidates(self, prof, stations_on, trainer_only=False):
        out = []
        for r in self.recipes:
            if r["prof"] != prof or r["product"] in self.hidden:
                continue
            if r["grey"] <= 0 or r["yellow"] <= 0 or not r["reagents"]:
                continue
            st = self.stations.get(r["spell"])
            if st and st not in ALWAYS_STATIONS and not stations_on:
                continue
            learn, kind, est = self.learn_of(r)
            if kind == "pattern" and (trainer_only or not self.easy_pattern(r["spell"])):
                continue
            if learn >= TARGET:
                continue
            if any(not self.obtainable(j) and j not in self.produced for j, _ in r["reagents"]):
                continue
            out.append(dict(r, learn=learn, kind=kind, estimate=est, station=st if st and st not in ALWAYS_STATIONS else None))
        return out


def solve(cands, price_fn, mode, gathered, model):
    """Return per-skill dominant recipe index, or None if the cap cannot be reached."""
    prob = pulp.LpProblem("route", pulp.LpMinimize)
    x = {}
    for ci, r in enumerate(cands):
        for s in range(1, TARGET):
            if s >= r["learn"] and chance(r["yellow"], r["grey"], s) > 0:
                x[ci, s] = pulp.LpVariable("x_%d_%d" % (ci, s), lowBound=0)
    for s in range(1, TARGET):
        terms = [chance(cands[ci]["yellow"], cands[ci]["grey"], s) * v for (ci, s2), v in x.items() if s2 == s]
        if not terms:
            return None
        prob += pulp.lpSum(terms) >= 1
    items = set()
    for r in cands:
        items.add(r["product"])
        items.update(i for i, _ in r["reagents"])
    produced = {r["product"] for r in cands}
    used = {i for r in cands for i, _ in r["reagents"]}
    buyv = {i: pulp.LpVariable("b_%d" % i, lowBound=0) for i in items}
    extra = {ci: pulp.LpVariable("e_%d" % ci, lowBound=0) for ci, r in enumerate(cands) if r["product"] in used}
    for i in items:
        made = pulp.lpSum(cands[ci]["min"] * v for (ci, s), v in x.items() if cands[ci]["product"] == i)
        made += pulp.lpSum(cands[ci]["min"] * v for ci, v in extra.items() if cands[ci]["product"] == i)
        spent = pulp.lpSum(n * v for (ci, s), v in x.items() for j, n in cands[ci]["reagents"] if j == i)
        spent += pulp.lpSum(n * v for ci, v in extra.items() for j, n in cands[ci]["reagents"] if j == i)
        prob += buyv[i] + made >= spent
        # A crafted item may be bought instead of made when it is a trade good with a real price
        # (leather tiers, bolts, bars). Crafted gear is never bought for skill-ups.
        if i in produced and not (i in model.produced_trade and model.obtainable(i)):
            prob += buyv[i] == 0
        if i not in produced or i in model.produced_trade:
            if not model.obtainable(i) and i not in gathered:
                prob += buyv[i] == 0
            prob += buyv[i] <= SUPPLY_CAP
    if mode == "fewest":
        prob += pulp.lpSum(buyv[i] for i in items if i not in produced)
    else:
        prob += pulp.lpSum((BIG if price_fn(i) is None else price_fn(i)) * buyv[i] for i in items if i not in produced)
    status = prob.solve(pulp.PULP_CBC_CMD(msg=False, threads=1, timeLimit=40))
    if pulp.LpStatus[status] != "Optimal":
        return None
    per = {}
    for s in range(1, TARGET):
        best, bestv = None, 0
        for ci in range(len(cands)):
            v = x[ci, s].value() if (ci, s) in x else 0
            if v and v > bestv:
                best, bestv = ci, v
        if best is None:
            return None
        per[s] = best
    return per


def collapse(per, cands):
    steps = []
    for s in range(1, TARGET):
        ci = per[s]
        if steps and steps[-1]["ci"] == ci and steps[-1]["to"] == s:
            steps[-1]["to"] = s + 1
        else:
            steps.append({"ci": ci, "from": s, "to": s + 1})
    return steps


def simplify(steps, cands):
    steps = [dict(s) for s in steps]
    while len(steps) > MAX_STEPS:
        # Merge the shortest step into a neighbour that can still cover its skills.
        idx = min(range(len(steps)), key=lambda i: (steps[i]["to"] - steps[i]["from"], i))
        opts = []
        if idx > 0:
            opts.append(idx - 1)
        if idx + 1 < len(steps):
            opts.append(idx + 1)
        merged = False
        for nb in opts:
            host = cands[steps[nb]["ci"]]
            a, b = steps[idx]["from"], steps[idx]["to"]
            if a >= host["learn"] and chance(host["yellow"], host["grey"], b - 1) > 0 and chance(host["yellow"], host["grey"], a) > 0:
                steps[nb]["from"] = min(steps[nb]["from"], a)
                steps[nb]["to"] = max(steps[nb]["to"], b)
                del steps[idx]
                steps.sort(key=lambda s: s["from"])
                # re-collapse identical neighbours
                joined = []
                for s in steps:
                    if joined and joined[-1]["ci"] == s["ci"] and joined[-1]["to"] == s["from"]:
                        joined[-1]["to"] = s["to"]
                    else:
                        joined.append(s)
                steps = joined
                merged = True
                break
        if not merged:
            break
    # Second pass: hand a leftover short range to any recipe already on the route that can cover it.
    guard = 0
    while len(steps) > MAX_STEPS and guard < 40:
        guard += 1
        before = len(steps)
        moved = False
        for i, st in enumerate(steps):
            if st["to"] - st["from"] > 4:
                continue
            for j, other in enumerate(steps):
                if i == j or other["ci"] == st["ci"]:
                    continue
                host = cands[other["ci"]]
                if st["from"] >= host["learn"] and chance(host["yellow"], host["grey"], st["from"]) > 0 and chance(host["yellow"], host["grey"], st["to"] - 1) > 0:
                    steps[i] = {"ci": other["ci"], "from": st["from"], "to": st["to"]}
                    joined = []
                    for s in sorted(steps, key=lambda s: s["from"]):
                        if joined and joined[-1]["ci"] == s["ci"] and joined[-1]["to"] == s["from"]:
                            joined[-1]["to"] = s["to"]
                        else:
                            joined.append(dict(s))
                    steps = joined
                    moved = True
                    break
            if moved:
                break
        if not moved or len(steps) >= before:
            break
    return steps


def source_raw(steps, cands, model, price_fn, start=1):
    """Forward simulation with the supply rule.

    A crafted trade good (leather tier, bolt, bar) is bought instead of made when buying it is cheaper than
    making it, or when making it would push any material past SUPPLY_CAP. Returns raw materials and reached skill.
    """
    by_product = {}
    for r in cands:
        by_product.setdefault(r["product"], r)

    def unit_cost(item, seen):
        if item in by_product and item not in seen:
            r = by_product[item]
            made = sum(q * unit_cost(j, seen | {item}) for j, q in r["reagents"]) / max(1, r["min"])
            if item in model.produced_trade and model.obtainable(item):
                p = price_fn(item)
                return min(made, p if p is not None else made)
            return made
        p = price_fn(item)
        return p if p is not None else BIG

    def run(buy_set):
        stock = collections.Counter()
        raw = collections.Counter()
        visiting = set()

        def ensure(item, qty):
            if item in by_product and item not in visiting and item not in buy_set:
                use = min(stock[item], qty)
                stock[item] -= use
                need = qty - use
                if need <= 1e-9:
                    return
                r = by_product[item]
                n = need / r["min"]
                visiting.add(item)
                for j, q in r["reagents"]:
                    ensure(j, q * n)
                visiting.remove(item)
                stock[item] += n * r["min"] - need
                return
            use = min(stock[item], qty)
            stock[item] -= use
            raw[item] += qty - use

        skill = start
        for st in steps:
            if skill >= st["to"]:
                continue
            r = cands[st["ci"]]
            a = max(skill, st["from"])
            crafts = expected_crafts(r["yellow"], r["grey"], a, st["to"])
            if crafts <= 0:
                continue
            for j, q in r["reagents"]:
                ensure(j, q * crafts)
            stock[r["product"]] += r["min"] * crafts
            skill = st["to"]
        return raw, skill

    buy_set = set()
    for item in by_product:
        if item in model.produced_trade and model.obtainable(item):
            r = by_product[item]
            made = sum(q * unit_cost(j, {item}) for j, q in r["reagents"]) / max(1, r["min"])
            p = price_fn(item)
            if p is not None and p < made - 1e-9:
                buy_set.add(item)
    for _ in range(20):
        raw, skill = run(buy_set)
        over = [i for i, q in raw.items() if q > SUPPLY_CAP + 1e-6]
        if not over:
            break
        # Stop converting lower materials into a trade good that is over the cap: buy that trade good instead.
        added = False
        for item in by_product:
            if item in buy_set or item not in model.produced_trade or not model.obtainable(item):
                continue
            if any(j in over for j, _ in by_product[item]["reagents"]):
                buy_set.add(item)
                added = True
        if not added:
            break
    return raw, skill


def trainer_reach(cands):
    skill = 1
    guard = 0
    while skill < TARGET and guard < 400:
        guard += 1
        best = None
        for r in cands:
            if r["kind"] == "pattern":
                continue
            if skill >= r["learn"] and chance(r["yellow"], r["grey"], skill) > 0:
                # prefer the recipe that stays useful longest
                key = (r["grey"], -r["learn"])
                if best is None or key > best[0]:
                    best = (key, r)
        if not best:
            break
        skill += 1
    return skill


def lua_steps(steps, cands):
    parts = []
    for st in steps:
        r = cands[st["ci"]]
        parts.append("{%d,%d,%d}" % (st["from"], st["to"], r["spell"]))
    return "{" + ",".join(parts) + "}"


def route_key(steps):
    return tuple((s["from"], s["to"], s["ci"]) for s in steps)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--prices", required=True)
    ap.add_argument("--classic-items")
    ap.add_argument("--csv", default="/tmp/deb-gen/csv71619")
    ap.add_argument("--era", default="/tmp/deb-gen/era")
    ap.add_argument("--out", default=os.path.join(ROOT, "LevelingData.lua"))
    ap.add_argument("--report", default="")
    args = ap.parse_args()

    recipes, buy, hidden, starter, teach, names = parse_data(os.path.join(ROOT, "Data.lua"))
    sources = parse_sources(os.path.join(ROOT, "RecipeSources.lua"))
    stations = load_stations(args.csv)
    items = load_items(args.csv)
    era_y = classic_yellow(args.era)
    classic_req = classic_required(args.classic_items)
    snap_doc = json.load(open(args.prices, encoding="utf-8"))
    snap = {int(k): int(v) for k, v in snap_doc["prices"].items()}
    model = Model(recipes, buy, hidden, starter, teach, names, stations, sources, items, era_y, classic_req, snap)
    model.load_supply(args.csv)
    model.produced_trade = {i for i in model.produced if items.get(i, (0, 0))[0] == 7}

    report = []
    routes = {}
    learn_rows = {}
    station_rows = {}
    for prof in PROFS:
        routes[prof] = {"trainerOnlyTo": 1, "fewest": {}, "cheapest": {}}
        for stations_on in (False, True):
            tag = "station" if stations_on else "plain"
            base = model.candidates(prof, stations_on, trainer_only=False)
            trainer = model.candidates(prof, stations_on, trainer_only=True)
            reach = trainer_reach(trainer)
            if not stations_on:
                routes[prof]["trainerOnlyTo"] = reach
            for r in base:
                learn_rows[r["spell"]] = (r["learn"], r["kind"], r["estimate"], r["yellow"], r["grey"], r["product"])
                if r["station"]:
                    station_rows[r["spell"]] = r["station"]
            # Fewest materials ignores gatherers and gold.
            price_none = lambda i, g=set(): model.price(i, g)
            print("solving", prof, tag, "fewest", flush=True)
            per = solve(base, price_none, "fewest", set(), model)
            if not per:
                print("FAILED fewest", prof, tag, file=sys.stderr)
                continue
            steps = simplify(collapse(per, base), base)
            raw, reached = source_raw(steps, base, model, price_none)
            if reached < TARGET:
                print("fewest route short", prof, tag, reached, file=sys.stderr)
            routes[prof]["fewest"][tag] = steps_pack(steps, base, raw, model, set())
            report.append(summarize(prof, "fewest", tag, 0, steps, base, raw, model, set()))

            # Cheapest: share one route per distinct gatherer outcome.
            seen = {}
            variants = {}
            for mask in range(16):
                flags = {GATHER[i]: bool(mask & (1 << i)) for i in range(4)}
                gathered = model.gathered_ids(flags)
                price_fn = lambda i, g=gathered: model.price(i, g)
                print("solving", prof, tag, "cheapest", mask, flush=True)
                per = solve(base, price_fn, "cheapest", gathered, model)
                if not per:
                    print("FAILED cheapest", prof, tag, mask, file=sys.stderr)
                    continue
                steps = simplify(collapse(per, base), base)
                key = tuple((s["from"], s["to"], base[s["ci"]]["spell"]) for s in steps)
                if key not in seen:
                    raw, reached = source_raw(steps, base, model, price_none)
                    seen[key] = steps_pack(steps, base, raw, model, gathered)
                    report.append(summarize(prof, "cheapest", tag, mask, steps, base, raw, model, gathered))
                variants[mask] = key
            # Store unique routes and a mask map.
            uniq = []
            index = {}
            for key, packed in seen.items():
                index[key] = len(uniq)
                uniq.append(packed)
            routes[prof]["cheapest"][tag] = {"routes": uniq, "mask": [index[variants[m]] for m in range(16) if m in variants]}

    write_lua(args.out, routes, learn_rows, station_rows, model, snap_doc)
    if args.report:
        open(args.report, "w", encoding="utf-8").write("\n".join(report) + "\n")
    print("wrote", args.out)
    print("\n".join(report))


def steps_pack(steps, cands, raw, model, gathered):
    packed = []
    later = collections.Counter()
    for st in steps:
        r = cands[st["ci"]]
        packed.append({
            "from": st["from"], "to": st["to"], "spell": r["spell"], "product": r["product"],
            "pattern": r["kind"] == "pattern", "station": r["station"],
            "learn": r["learn"], "estimate": r["estimate"], "kind": r["kind"],
        })
    return {"steps": packed, "raw": {int(i): round(q, 2) for i, q in raw.items()}}


def summarize(prof, mode, tag, mask, steps, cands, raw, model, gathered):
    gold = 0
    missing = []
    mats = []
    for i, q in sorted(raw.items(), key=lambda kv: -kv[1])[:6]:
        mats.append("%s %d" % (model.names.get(i, i), math.ceil(q - 1e-9)))
        p = model.price(i, gathered)
        if p is None:
            missing.append(model.names.get(i, str(i)))
        else:
            gold += p * q
    # gold above only used top mats; recompute full
    gold = 0
    for i, q in raw.items():
        p = model.price(i, gathered)
        if p:
            gold += p * q
    return "%s %s %s mask %d: %d steps, ~%.1fg, %s" % (
        prof, mode, tag, mask, len(steps), gold / 10000.0, ", ".join(mats))


def write_lua(path, routes, learn_rows, station_rows, model, snap_doc):
    lines = []
    lines.append("-- GENERATED by tools/gen_leveling.py. Do not edit by hand.")
    lines.append("-- Routes from skill 1 to 300. Trainer learn skills are estimates until a trainer window records them.")
    lines.append("-- Step: { fromSkill, toSkill, spellID }. Auction prices used at generation are not stored here.")
    lines.append("local _, ns = ...")
    lines.append("ns.LevelingData = {")
    lines.append('  build = "1.60.1.71427",')
    lines.append("  target = 300,")
    lines.append("  covered = { Tailoring = true, Leatherworking = true, Blacksmithing = true, Engineering = true, Alchemy = true, Cooking = true, [\"First Aid\"] = true },")
    lines.append("  skipped = { Enchanting = true, Mining = true, Herbalism = true, Skinning = true, Fishing = true },")
    lines.append("  learn = {")
    for spell in sorted(learn_rows):
        learn, kind, est, yellow, grey, product = learn_rows[spell]
        lines.append("    [%d] = { %d, %d, %d, %d, %s }, -- %s" % (
            spell, learn, yellow, grey, product, "true" if est else "false", kind))
    lines.append("  },")
    lines.append("  station = {")
    for spell in sorted(station_rows):
        lines.append('    [%d] = "%s",' % (spell, station_rows[spell].replace('"', "")))
    lines.append("  },")
    lines.append("  gathered = {")
    # Ship gathered item ids per gathering profession (independent of player flags).
    for prof in GATHER:
        ids = sorted(model.gathered_ids({prof: True}))
        lines.append("    %s = { %s }," % (prof, ", ".join("[%d] = true" % i for i in ids)))
    lines.append("  },")
    lines.append("  routes = {")
    for prof in PROFS:
        block = routes[prof]
        lines.append('    ["%s"] = {' % prof)
        lines.append("      trainerOnlyTo = %d," % block["trainerOnlyTo"])
        for mode in ("fewest", "cheapest"):
            lines.append("      %s = {" % mode)
            for tag in ("plain", "station"):
                data = block[mode].get(tag)
                if not data:
                    continue
                if mode == "fewest":
                    lines.append("        %s = %s," % (tag, lua_from_packed(data)))
                else:
                    lines.append("        %s = {" % tag)
                    lines.append("          routes = {")
                    for packed in data["routes"]:
                        lines.append("            %s," % lua_from_packed(packed))
                    lines.append("          },")
                    lines.append("        },")
            lines.append("      },")
        lines.append("    },")
    lines.append("  },")
    lines.append("}")
    open(path, "w", encoding="utf-8").write("\n".join(lines) + "\n")


def lua_from_packed(packed):
    steps = ",".join("{%d,%d,%d}" % (s["from"], s["to"], s["spell"]) for s in packed["steps"])
    return "{ steps = { %s } }" % steps


if __name__ == "__main__":
    main()
