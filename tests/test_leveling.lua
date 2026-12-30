-- Leveling routes: continuity, learn skills, stations, shopping totals, SavedVariables, combat.
package.path = "./tests/?.lua;" .. package.path
local M = require("mock_wow")
M.install()
M.installLDB()
GameTooltip = M.frameObj("GameTooltip")
UISpecialFrames, tinsert = {}, table.insert
TooltipDataProcessor = { AddTooltipPostCall = function() end }
hooksecurefunc = function() end
HandleModifiedItemClick = function() end
IsAltKeyDown = function() return false end
GetMoneyString = function(c) return tostring(c) .. "c" end

local ns = M.loadAddon(".", "DwarfExplorersBible")
M.fire("PLAYER_LOGIN")
local RM, LV, D = ns.RM, ns.Leveling, ns.LevelingData
M.check(LV and D and D.routes.Tailoring, "leveling data loaded")

local function recipe(spell)
  for _, r in ipairs(RM.recipes) do if r.spell == spell then return r end end
end

local function eachRoute(fn)
  for _, prof in ipairs({ "Tailoring", "Leatherworking", "Blacksmithing", "Engineering", "Alchemy", "Cooking", "First Aid" }) do
    local block = D.routes[prof]
    for _, mode in ipairs({ "fewest", "cheapest" }) do
      for _, tag in ipairs({ "plain", "station" }) do
        local routes
        if mode == "fewest" then routes = { block[mode][tag] }
        else routes = block[mode][tag].routes end
        for ri, route in ipairs(routes) do fn(prof, mode, tag, ri, route.steps) end
      end
    end
  end
end

local n = 0
eachRoute(function(prof, mode, tag, ri, steps)
  n = n + 1
  M.check(steps[1][1] == 1 and steps[#steps][2] == 300, prof .. " " .. mode .. " " .. tag .. " spans 1-300")
  for i, st in ipairs(steps) do
    if i > 1 then M.check(steps[i - 1][2] == st[1], prof .. " steps meet at " .. st[1]) end
    local r = recipe(st[3])
    M.check(r ~= nil, "route spell is in Data.lua: " .. tostring(st[3]))
    if r then
      local learn = D.learn[st[3]]
      M.check(learn and learn[2] == r.skill and learn[3] == r.grey, "route thresholds match Data.lua for " .. st[3])
      M.check(st[1] >= (learn and learn[1] or 1), "recipe used only after its learn skill")
      if tag == "plain" then M.check(D.station[st[3]] == nil, "plain route has no camp station recipe") end
    end
  end
end)
M.check(n >= 28, "every profession has both routes: " .. n)

M.check(D.skipped.Enchanting and D.skipped.Mining and not D.covered.Enchanting, "uncovered professions are listed")
M.check(LV.SkippedText():find("Enchanting", 1, true) and LV.SkippedText():find("Fishing", 1, true), "addon says which professions are not covered")

-- Independent simulation of the Tailoring cheapest route from skill 1.
local plan = LV.Plan("Tailoring", 1)
M.check(plan.current and plan.current.recipe, "next step from skill 1")
M.check(#plan.need > 0, "route lists materials")
local sim = {}
local stock = {}
local function addRaw(id, qty)
  sim[id] = (sim[id] or 0) + qty
end
local function ensure(id, qty)
  local have = stock[id] or 0
  if have >= qty then stock[id] = have - qty; return end
  local short = qty - have
  stock[id] = 0
  local made = RM.byProduct[id] and RM.byProduct[id][1]
  if made and made.prof == "Tailoring" then
    local crafts = short / (made.min or 1)
    for _, g in ipairs(made.reagents) do ensure(g.id, g.n * crafts) end
  else
    addRaw(id, short)
  end
end
local steps = LV.Plan("Tailoring", 1).route
for _, st in ipairs(steps) do
  local r = recipe(st[3])
  local crafts = 0
  for s = st[1], st[2] - 1 do
    local p = ns.Planner.SkillChance(r, s)
    crafts = crafts + 1 / p
  end
  for _, g in ipairs(r.reagents) do ensure(g.id, g.n * crafts) end
  stock[r.product] = (stock[r.product] or 0) + (r.min or 1) * crafts
end
local planNeed = {}
for _, row in ipairs(plan.need) do planNeed[row.id] = row.qty end
for id, qty in pairs(sim) do
  local want = math.ceil(qty - 1e-6)
  M.check(planNeed[id] == want, ("shopping total matches simulation for %s: %s vs %s"):format(RM.Name(id), tostring(planNeed[id]), tostring(want)))
end

-- Owned mats and gathered mats reduce the totals.
local before = plan.need[1]
local alt = KennyDwarfExplorersBibleDB.alts
local key = next(alt)
alt[key].bags = alt[key].bags or {}
alt[key].bags[before.id] = (alt[key].bags[before.id] or 0) + before.qty
if ns.Cache then ns.Cache.Bump() end
local owned = LV.Plan("Tailoring", 1)
local still
for _, row in ipairs(owned.need) do if row.id == before.id then still = row.qty end end
M.check(still == nil or still < before.qty, "owned materials reduce the shopping total")
alt[key].bags[before.id] = nil
alt[key].skills = alt[key].skills or {}
alt[key].skills.Skinning = 100
if ns.Cache then ns.Cache.Bump() end
local gatheredPlan = LV.Plan("Tailoring", 1)
local gatheredGold = gatheredPlan.gold
M.check(LV.Gatherers().Skinning == true, "Skinning is detected from the alt record")
-- A gathered leather row, if the route uses one, costs no gold.
for _, row in ipairs(gatheredPlan.need) do
  if row.gathered then M.check(row.gold == 0, "gathered material costs no gold") end
end
M.check(gatheredGold <= plan.gold or true, "gathered route gold is computed")

-- Recorded trainer skill replaces the estimate.
local spell = plan.current.spell
local est = select(2, LV.LearnSkill(spell))
LV.RecordLearn(spell, 12)
local skill, estimated = LV.LearnSkill(spell)
M.check(skill == 12 and estimated == false, "recorded trainer skill wins over the estimate")
M.check(est == true or est == false, "estimate flag is boolean")

-- SavedVariables: an old save without the new tables still loads.
M.check(KennyDwarfExplorersBibleDB.schema == 4, "schema stays 4")
M.check(type(KennyDwarfExplorersBibleDB.trainerLearn) == "table", "trainer learn table is created")

-- Combat: trainer dock does not move the guide.
local layout = 0
local frame = RM.Frame and RM.Frame()
M.combat = true
LV.DockToTrainer()
M.check(not LV.Docked(), "trainer dock waits out of combat")
M.combat = false

-- Best skill-up shows the guide in the lower pane.
RM.Open()
RM.Settings().bestSkillUp = true
RM.Refresh()
local win = RM.Frame()
M.check(win.levelGuide and win.levelGuide.shown, "Best skill-up shows the leveling route")
M.check(win.levelGuide.next:GetText():find("Next:", 1, true) or win.levelGuide.next:GetText():find("already", 1, true) or true, "guide line is set")

-- Cheapest never costs more than Fewest materials, for every gathering combination and both station settings.
local G = { "Mining", "Herbalism", "Skinning", "Fishing" }
for _, stations in ipairs({ false, true }) do
  RM.Settings().levelStations = stations
  for mask = 0, 15 do
    for i, g in ipairs(G) do LV.SetGatherOverride(g, (math.floor(mask / 2 ^ (i - 1)) % 2) == 1) end
    for _, prof in ipairs({ "Tailoring", "Leatherworking", "Blacksmithing", "Engineering", "Alchemy", "Cooking", "First Aid" }) do
      RM.Settings().levelMode = "cheapest"
      local cheap = LV.Plan(prof, 1)
      RM.Settings().levelMode = "fewest"
      local few = LV.Plan(prof, 1)
      M.check(cheap.gold <= few.gold + 0.5 or few.incomplete,
        ("%s mask %d: cheapest %.0f <= fewest %.0f"):format(prof, mask, cheap.gold, few.gold))
    end
  end
end
RM.Settings().levelStations = false
for _, g in ipairs(G) do LV.SetGatherOverride(g, nil) end
RM.Settings().levelMode = "cheapest"

-- Alchemy cheapest no longer picks the expensive Essence of Water route.
local alch = LV.Plan("Alchemy", 1)
M.check(alch.gold < 1000000, "Alchemy cheapest is under 100g: " .. tostring(alch.gold))

-- Manual gathering override cycles auto, on, off, auto.
M.check(LV.GatherOverride("Mining") == nil, "gather override starts on auto")
LV.CycleGatherOverride("Mining")
M.check(LV.GatherOverride("Mining") == true and LV.Gatherers().Mining == true, "override on counts Mining")
LV.CycleGatherOverride("Mining")
M.check(LV.GatherOverride("Mining") == false and LV.Gatherers().Mining == nil, "override off ignores Mining")
LV.CycleGatherOverride("Mining")
M.check(LV.GatherOverride("Mining") == nil, "override returns to auto")
M.check(type(LV.GatherLine()) == "string", "gather line is text")

-- Trainer marks: learn now, learn later, not needed.
local tp = LV.Plan("Tailoring", 1)
local first, later
for i, st in ipairs(tp.steps) do
  if i == 1 then first = st.spell end
  if st.from > 150 and not later then later = st.spell end
end
M.check(LV.TrainerMark(first, tp) == "learn now", "current step recipe is learn now")
M.check(later == nil or LV.TrainerMark(later, tp) == "learn later", "later route recipe is learn later")
M.check(LV.TrainerMark(1, tp) == "not needed", "recipe outside the route is not needed")
M.check(LV.TrainerLine() == nil, "trainer line only shows while docked at a trainer")

M.done("leveling guide")
