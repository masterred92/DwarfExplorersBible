-- Learn.lua: where a recipe is learned. Bundled from the Forever client: the recipe item that teaches it and the skill
-- that item asks for (ItemEffect / ItemSparse), and recipes learned with the profession (SkillLineAbility). Bundled
-- from Classic (RecipeSources.lua, nexus-devs/wow-classic-items, MIT): a hint, always labelled "In Classic".
-- Observed in Forever: mobs you or Bible users in your party/guild looted it from (Drops.lua), merchants that sold
-- it (Vendors.lua), and containers or fishing it came from (Where.lua). Nothing observed: "Source not confirmed yet".
local _, ns = ...
local C, RM = ns.Compat, ns.RM
local L = {}
ns.Learn = L
L.MAX_LINES = 4

local bySpell, recipeBySpell, recipesSeen

local function teach() return ns.Data and ns.Data.teach or {} end

function L.IsRecipeItem(id) return id ~= nil and teach()[id] ~= nil end

-- Spell a recipe item teaches and the skill the item asks for, or nil.
function L.Teaches(id)
  local v = id and teach()[id]
  if not v then return nil end
  local sp, sk = v:match("^(%d+);(%d+)$")
  return tonumber(sp), tonumber(sk)
end

-- Recipe items that teach a spell, lowest item ID first.
function L.ItemsFor(spell)
  if not bySpell then
    bySpell = {}
    for item in pairs(teach()) do
      local sp = L.Teaches(item)
      bySpell[sp] = bySpell[sp] or {}
      table.insert(bySpell[sp], item)
    end
    for _, list in pairs(bySpell) do table.sort(list) end
  end
  return bySpell[spell] or {}
end

-- The bundled recipe row for a spell (rebuilt when the recipe list is rebuilt).
function L.RecipeOf(spell)
  if recipesSeen ~= RM.recipes then
    recipesSeen, recipeBySpell = RM.recipes, {}
    for _, r in ipairs(RM.recipes) do if r.spell and not recipeBySpell[r.spell] then recipeBySpell[r.spell] = r end end
  end
  return recipeBySpell[spell]
end

function L.IsStarter(spell) return ns.Data and ns.Data.starter and ns.Data.starter[spell] == true or false end

local CLASSIC = { vendor = "sold by %s", world = "world drop", boss = "dropped by %s", zone = "drops in %s", quest = "quest reward: %s" }
-- "In Classic: sold by Kendor Kabonka (Alliance)", or nil.
function L.ClassicText(item)
  local v = ns.RecipeSources and ns.RecipeSources[item]
  if type(v) ~= "string" then return nil end
  local kind, text = v:match("^(%a+);(.*)$")
  local f = kind and CLASSIC[kind]
  if not f then return nil end
  return "In Classic: " .. f:format(text)
end

local function zoneOf(cid)
  local W = ns.Where
  local best, bestN
  for z, n in pairs(W and W.MobZones(cid) or {}) do if not bestN or n > bestN then best, bestN = z, n end end
  return best
end

-- Mobs DEB itself has seen drop the item (you, or Bible users who shared), most likely first.
local function seenDrops(item)
  local out, Dr = {}, ns.Drops
  for _, row in ipairs(Dr and Dr.SourcesOf(item).rows or {}) do
    if (row.seen or 0) > 0 and not row.community then out[#out + 1] = row end
  end
  return out
end

local function dropText(prefix, row)
  local z = zoneOf(row.cid)
  return ("%s%s%s: %d in %d looted corpses"):format(prefix, ns.Drops.MobName(row.cid), z and (", " .. z) or "", row.seen, row.loots)
end

-- "Dropped by <mob>, <zone>: 1 in 40 looted corpses" for every mob DEB has seen drop the item.
function L.DropLines(item)
  local out = {}
  for _, row in ipairs(seenDrops(item)) do out[#out + 1] = dropText("Dropped by ", row) end
  return out
end

-- "Community: dropped by <mob>: 1 in 40 looted corpses" for mobs the Forever Drop Tables community saw drop a
-- recipe item, most likely first. A mob DEB has seen drop it already is left out (its own line comes first).
function L.CommunityDropLines(item)
  local out, seen = {}, {}
  for _, row in ipairs(seenDrops(item)) do seen[row.cid] = true end
  local rows = {}
  for _, row in ipairs(ns.DropReference and ns.DropReference.RecipeSources(item) or {}) do
    if not seen[row.cid] then rows[#rows + 1] = row end
  end
  table.sort(rows, function(a, b)
    if a.seen * b.loots ~= b.seen * a.loots then return a.seen * b.loots > b.seen * a.loots end
    return a.cid < b.cid
  end)
  for _, row in ipairs(rows) do out[#out + 1] = dropText("Community: dropped by ", row) end
  return out
end

-- What DEB has seen in Forever for one recipe item: { "Vendor: ...", "Dropped by ...", "Found in: ...", "Fished up: ..." }.
function L.Observed(item)
  local out = {}
  local V, W, T = ns.Vendors, ns.Where, ns.Treasure
  for _, v in ipairs(V and V.GetVendorsForItem(item) or {}) do
    out[#out + 1] = ("Vendor: %s (%s) — %s%s"):format(v.npc, v.subzone and (v.subzone .. ", " .. v.zone) or v.zone,
      C.Money(v.price), v.limited and " (limited stock)" or "")
  end
  for _, line in ipairs(L.DropLines(item)) do out[#out + 1] = line end
  if L.IsRecipeItem(item) then
    for _, line in ipairs(L.CommunityDropLines(item)) do out[#out + 1] = line end
  end
  for _, r in ipairs(T and T.FoundIn(item) or {}) do out[#out + 1] = "Found in: " .. T.FoundText(r) end
  local finds = {}
  for zone, items in pairs(W and W.AllGather() or {}) do
    local g = items[item]
    if g and g.k == "fish" then finds[#finds + 1] = { text = ("Fished up: %s (%d)"):format(zone, g.n), n = g.n } end
  end
  table.sort(finds, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.text < b.text end)
  for _, f in ipairs(finds) do out[#out + 1] = f.text end
  return out
end

-- The vendor or mob a Classic hint names, without its faction: "Tari'qa (Horde)" -> "tari'qa", or nil.
local function classicName(item)
  local v = ns.RecipeSources and ns.RecipeSources[item]
  if type(v) ~= "string" then return nil end
  local kind, text = v:match("^(%a+);(.*)$")
  if kind ~= "vendor" and kind ~= "boss" then return nil end
  return (text:gsub("%s*%(%a+%)$", "")):lower()
end

-- Is the vendor or mob the Classic hint names already confirmed in Forever (a merchant you saw, a mob that dropped it)?
local function classicConfirmed(item)
  local name = classicName(item)
  if not name then return false end
  for _, v in ipairs(ns.Vendors and ns.Vendors.GetVendorsForItem(item) or {}) do
    if tostring(v.npc):lower() == name then return true end
  end
  local Dr = ns.Drops
  for _, row in ipairs(Dr and Dr.SourcesOf(item).rows or {}) do
    if (row.seen or 0) > 0 and not row.community and tostring(Dr.MobName(row.cid)):lower() == name then return true end
  end
  for _, row in ipairs(ns.DropReference and ns.DropReference.RecipeSources(item) or {}) do
    if Dr and tostring(Dr.MobName(row.cid)):lower() == name then return true end
  end
  return false
end

-- Lines for one recipe item: Forever observations first (DEB's own, then community Drop Tables drops), else
-- "Source not confirmed yet"; then the Classic hint,
-- unless a Forever observation already names the same vendor or mob.
function L.ItemLines(item)
  local out = L.Observed(item)
  if #out > L.MAX_LINES then
    local more = #out - L.MAX_LINES
    for i = #out, L.MAX_LINES + 1, -1 do out[i] = nil end
    out[#out + 1] = ("+%d more"):format(more)
  end
  if #out == 0 then out[1] = "Source not confirmed yet" end
  local classic = L.ClassicText(item)
  if classic and not classicConfirmed(item) then out[#out + 1] = classic end
  return out
end

local function profOf(spell)
  local r = L.RecipeOf(spell)
  return r and r.prof
end

-- "Pattern: Onyxia Scale Cloak (Leatherworking 300)"
function L.ItemTitle(item)
  local spell, skill = L.Teaches(item)
  local prof = spell and profOf(spell)
  local req = prof and (prof .. ((skill or 0) > 0 and (" " .. skill) or "")) or nil
  return RM.Name(item) .. (req and (" (" .. req .. ")") or "")
end

-- Where a recipe (spell) is learned: a list of { text, sub = true for lines under a recipe item }.
function L.ForSpell(spell)
  local out = {}
  if L.IsStarter(spell) then out[1] = { text = "Learned with the profession" } return out end
  local items = L.ItemsFor(spell)
  if #items == 0 then
    out[1] = { text = "Trainer or quest: no recipe item teaches it (source not confirmed yet)" }
    return out
  end
  for _, item in ipairs(items) do
    out[#out + 1] = { text = L.ItemTitle(item) }
    for _, t in ipairs(L.ItemLines(item)) do out[#out + 1] = { text = t, sub = true } end
  end
  return out
end

-- Tooltip on a recipe item: what it teaches, then where it's learned from.
function L.AddTooltip(tooltip, item)
  local spell = L.Teaches(item)
  if not spell then return false end
  local r = L.RecipeOf(spell)
  local _, skill = L.Teaches(item)
  if r then
    tooltip:AddLine(("Teaches %s (%s%s) (Dwarf Explorer's Bible)"):format(RM.Name(r.product), r.prof,
      (skill or 0) > 0 and (" " .. skill) or ""), 0.4, 0.8, 1, true)
  end
  tooltip:AddLine("Learn from:", 1, 0.82, 0)
  for _, t in ipairs(L.ItemLines(item)) do tooltip:AddLine("  " .. t, 0.85, 0.85, 0.85, true) end
  return true
end

-- Recipe row tooltip (Materials list): "Learn from:" and the lines for its spell.
function L.AddRecipeLines(tooltip, r)
  if not (r and r.spell) then return end
  local lines = L.ForSpell(r.spell)
  tooltip:AddLine("Learn from:", 1, 0.82, 0)
  for i, l in ipairs(lines) do
    if i > 8 then tooltip:AddLine(("  +%d more"):format(#lines - 8), 0.6, 0.6, 0.6) break end
    tooltip:AddLine((l.sub and "    " or "  ") .. l.text, 0.85, 0.85, 0.85, true)
  end
end
