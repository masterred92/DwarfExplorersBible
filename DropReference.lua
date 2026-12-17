-- Read-only community observations. Index once, outside the saved and shared DEB samples.
local _, ns = ...
local R = {}
ns.DropReference = R
local byItem, byMob, names, byRecipe

local function add(cid, item, seen, loots)
  if seen <= 0 or seen > loots then return end
  local row = { cid = cid, item = item, seen = seen, loots = loots }
  byItem[item] = byItem[item] or {}
  byMob[cid] = byMob[cid] or {}
  table.insert(byItem[item], row)
  table.insert(byMob[cid], row)
end

-- Recipe item drops stay apart from the material index, so material lists and mob tooltips don't change.
local function addRecipe(cid, item, seen, loots)
  if seen <= 0 or seen > loots then return end
  byRecipe[item] = byRecipe[item] or {}
  table.insert(byRecipe[item], { cid = cid, item = item, seen = seen, loots = loots })
end

local function build()
  if byItem then return end
  byItem, byMob, names, byRecipe = {}, {}, {}, {}
  local bundled = ns.CommunityDrops
  local live = DropTablesData
  if live and live.format == 1 and type(live.built) == "number" and live.built > (bundled and bundled.built or 0)
      and type(live.mobs) == "table" and next(live.mobs) then
    for cid, mob in pairs(live.mobs) do
      local counts, recipes, opened = {}, {}, 0
      for _, bucket in pairs(mob.buckets or {}) do
        opened = opened + bucket.opened
        for id, entry in pairs(bucket.items) do
          if ns.RM.byReagent[id] then counts[id] = (counts[id] or 0) + entry.drops end
          if ns.Learn and ns.Learn.IsRecipeItem(id) then recipes[id] = (recipes[id] or 0) + entry.drops end
        end
      end
      for id, n in pairs(counts) do add(cid, id, n, opened) end
      for id, n in pairs(recipes) do addRecipe(cid, id, n, opened) end
      names[cid] = mob.name
    end
  elseif bundled then
    names = bundled.names
    for item, triples in pairs(bundled.items) do
      for i = 1, #triples, 3 do add(triples[i], item, triples[i + 1], triples[i + 2]) end
    end
    for item, triples in pairs(bundled.recipes or {}) do
      for i = 1, #triples, 3 do addRecipe(triples[i], item, triples[i + 1], triples[i + 2]) end
    end
  end
  for _, rows in pairs(byMob) do
    table.sort(rows, function(a, b)
      if a.seen ~= b.seen then return a.seen > b.seen end
      return a.item < b.item
    end)
  end
end

function R.Sources(item) build(); return byItem[item] or {} end
function R.RecipeSources(item) build(); return byRecipe[item] or {} end
function R.ForMob(cid) build(); return byMob[cid] end
function R.Name(cid) build(); return names[cid] end
