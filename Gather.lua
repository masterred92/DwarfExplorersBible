-- Gather.lua: gathering routes. For an herb or ore: the skill each node asks for, which colour it is for your skill
-- (orange, yellow, green, grey), and the zones it grows in, nearest first. Zones you found it in (Where.lua, yours
-- and shared) come first; the rest are a Classic hint (GatherNodes.lua: skills from GatherLite, MIT; zones from the
-- Classic WoW Wiki, CC BY-SA). Your skill is read live from the client. No coordinates: a route is the zone list.
local _, ns = ...
local C = ns.Compat
local G = {}
ns.Gather = G
G.MAX_ZONES = 3          -- zones named in a tooltip line
G.MAX_NODES = 5          -- nodes per profession in /deb gather
G.PROF = { herb = "Herbalism", ore = "Mining" }
G.SKILL_LINE = { herb = 182, ore = 186 }   -- locale-safe profession ids
G.KIND = { herb = "herb", ore = "mine" }   -- the sighting kind (Where.lua) for each node kind
local TIER = { "orange", "yellow", "green", "grey" }
local RGB = { orange = { 1, 0.5, 0.25 }, yellow = { 1, 1, 0 }, green = { 0.25, 0.75, 0.25 }, grey = { 0.55, 0.55, 0.55 } }

local parsed = {}
-- Nodes that give an item: { { kind, name, min, levels = { orange, yellow, green, grey } or nil, zones = { ... } } }
function G.Nodes(item)
  if parsed[item] == nil then
    local out = {}
    local rows = ns.GatherNodes and ns.GatherNodes[item]
    for _, row in ipairs(type(rows) == "table" and rows or {}) do
      local kind, name, lv, zl = row:match("^(%a+);([^;]*);([%d,]+);(.*)$")
      local n = { kind = kind, name = name, zones = {} }
      if kind and G.PROF[kind] then
        local nums = {}
        for v in lv:gmatch("%d+") do nums[#nums + 1] = tonumber(v) end
        n.min = nums[1]
        if #nums == 4 then n.levels = nums end
        for z in zl:gmatch("[^,]+") do n.zones[#n.zones + 1] = z end
        out[#out + 1] = n
      end
    end
    parsed[item] = out
  end
  return parsed[item]
end

-- Your current Herbalism or Mining skill (kind "herb" / "ore"), or nil when you don't have it.
function G.MySkill(kind)
  local function remembered()
    local RM = ns.RM
    if RM and RM.FilterAltKey and RM.FilterAltKey() and RM.ViewSkill then
      return C.SafeNumber(RM.ViewSkill(G.PROF[kind]))
    end
    return RM and RM.Skill and C.SafeNumber(RM.Skill(G.PROF[kind])) or nil
  end
  if ns.RM and ns.RM.FilterAltKey and ns.RM.FilterAltKey() then return remembered() end
  if not (GetProfessions and GetProfessionInfo) then return remembered() end
  local ok, a, b, c, d, e = pcall(GetProfessions)
  if not ok then return remembered() end
  local list = { a, b, c, d, e }
  for i = 1, 5 do
    if C.SafeNumber(list[i]) then
      local valid, _, _, rank, _, _, _, line = pcall(GetProfessionInfo, list[i])
      if not valid then return remembered() end
      if C.SafeNumber(line) == G.SKILL_LINE[kind] then return C.SafeNumber(rank) end
    end
  end
  return nil
end

-- What a node is for a given skill: "locked" (below its minimum), "orange" / "yellow" / "green" / "grey" (a node with
-- known tiers), or "open" (a node that publishes only its minimum). nil without a skill.
function G.Tier(node, skill)
  if not (node and skill) then return nil end
  if skill < node.min then return "locked" end
  if not node.levels then return "open" end
  local t = 1
  for i = 2, 4 do if skill >= node.levels[i] then t = i end end
  return TIER[t]
end

-- Zones for an item, yours first: { { zone, n = times you or your party found it (0 = hint only), cost } }, nearest
-- first in each group. Only zones where its nodes grow (a Classic hint) or where you gathered it.
function G.Zones(item, from)
  local W = ns.Where
  from = from or C.GetZone()
  local out, seen = {}, {}
  local function add(zone, n)
    if seen[zone] then return end
    seen[zone] = true
    local cost = W and W.Reach(from, zone) or 0
    out[#out + 1] = { zone = zone, n = n, cost = cost }
  end
  for zone, items in pairs(W and W.AllGather() or {}) do
    local e = items[item]
    if e and (e.k == "herb" or e.k == "mine") then add(zone, e.n or 1) end
  end
  for _, node in ipairs(G.Nodes(item)) do for _, z in ipairs(node.zones) do add(z, 0) end end
  table.sort(out, function(a, b)
    if (a.n > 0) ~= (b.n > 0) then return a.n > 0 end
    if a.cost ~= b.cost then return a.cost < b.cost end
    return a.zone < b.zone
  end)
  return out
end

local function zoneText(z) return z.n > 0 and ("%s (found %dx)"):format(z.zone, z.n) or (z.zone .. " (Classic hint)") end

-- "Gather" lines for an item tooltip or card: { { text, color = {r,g,b} or nil } }, empty when no node gives it.
function G.Lines(item, expanded)
  local out = {}
  local nodes = G.Nodes(item)
  for i, node in ipairs(nodes) do
    if i > 2 then break end
    local skill = G.MySkill(node.kind)
    local tier = G.Tier(node, skill)
    local text = ("%s: %s %d"):format(node.name, G.PROF[node.kind], node.min)
    if tier == "locked" then text = text .. (" — you're at %d: too low"):format(skill)
    elseif tier == "open" then text = text .. (" — you're at %d"):format(skill)
    elseif tier then text = text .. (" — you're at %d: %s%s"):format(skill, tier, tier == "grey" and ", no skill-ups" or "") end
    if node.levels and (expanded or not tier) then
      text = text .. (" (yellow %d, green %d, grey %d)"):format(node.levels[2], node.levels[3], node.levels[4])
    end
    out[#out + 1] = { text = text, color = tier and RGB[tier] or nil }
  end
  if #out > 0 then
    local zones = G.Zones(item)
    if #zones > 0 then
      local names = {}
      for i = 1, math.min(G.MAX_ZONES, #zones) do names[i] = zoneText(zones[i]) end
      out[#out + 1] = { text = "Gather in: " .. table.concat(names, ", ") .. (#zones > G.MAX_ZONES and (" +" .. (#zones - G.MAX_ZONES)) or "") }
    end
  end
  return out
end

function G.AddTooltip(tooltip, item, expanded)
  for _, l in ipairs(G.Lines(item, expanded)) do
    local c = l.color or { 0.85, 0.85, 0.85 }
    tooltip:AddLine(l.text, c[1], c[2], c[3], true)
  end
end

-- Best nodes for your skill, per profession: { { prof, skill, rows = { { item, name, tier, zones } } } }. Only nodes that
-- can still raise your skill (orange, yellow, green; or a node with only a minimum you meet), orange first, then
-- the nearest zone.
function G.Best()
  local out = {}
  for _, kind in ipairs({ "herb", "ore" }) do
    local skill = G.MySkill(kind)
    if skill then
      local rows = {}
      for item in pairs(ns.GatherNodes or {}) do
        for _, node in ipairs(G.Nodes(item)) do
          local tier = node.kind == kind and G.Tier(node, skill)
          if tier and tier ~= "locked" and tier ~= "grey" then
            local zones = G.Zones(item)
            if #zones > 0 then rows[#rows + 1] = { item = item, name = node.name, tier = tier, zones = zones } end
          end
        end
      end
      local rank = { orange = 1, yellow = 2, green = 3, open = 4 }
      table.sort(rows, function(a, b)
        if a.tier ~= b.tier then return rank[a.tier] < rank[b.tier] end
        if a.zones[1].cost ~= b.zones[1].cost then return a.zones[1].cost < b.zones[1].cost end
        return a.item < b.item
      end)
      local unique, seen = {}, {}
      for _, row in ipairs(rows) do
        if not seen[row.name] and #unique < G.MAX_NODES then
          seen[row.name] = true
          unique[#unique + 1] = row
        end
      end
      rows = unique
      out[#out + 1] = { prof = G.PROF[kind], skill = skill, rows = rows }
    end
  end
  return out
end

-- /deb gather
function G.Print(print)
  local best = G.Best()
  if #best == 0 then print("Gathering: no Herbalism or Mining found on this character.") return end
  for _, p in ipairs(best) do
    print(("%s %d: best nodes for you, nearest first"):format(p.prof, p.skill))
    if #p.rows == 0 then print("  nothing known that still gives skill-ups") end
    for _, r in ipairs(p.rows) do
      local names = {}
      for i = 1, math.min(G.MAX_ZONES, #r.zones) do names[i] = zoneText(r.zones[i]) end
      print(("  %s (%s): %s"):format(r.name, r.tier, table.concat(names, ", ")))
    end
  end
  print("Zones you found it in come first; the rest are a Classic hint.")
end
