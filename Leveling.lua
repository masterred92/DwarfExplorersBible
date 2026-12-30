-- Leveling.lua: start-to-300 routes for the Materials Best skill-up guide. Routes are precomputed
-- (LevelingData.lua). This file only reads the player's skill, known recipes, bags and recorded trainer
-- skills. It never trains, buys or crafts. Skill-up chance matches Planner.SkillChance and is an estimate.
local _, ns = ...
local C, RM = ns.Compat, ns.RM
local LV = {}
ns.Leveling = LV

LV.COVERED = { Tailoring = true, Leatherworking = true, Blacksmithing = true, Engineering = true,
  Alchemy = true, Cooking = true, ["First Aid"] = true }
LV.SKIPPED = { "Enchanting", "Mining", "Herbalism", "Skinning", "Fishing" }
LV.GATHER = { "Mining", "Herbalism", "Skinning", "Fishing" }
LV.GATES = { 75, 150, 225 }
-- Working Overtime ranks 1-5: +4% to +20% skill-up chance.
LV.OVERTIME = { [0] = 0, [1] = 0.04, [2] = 0.08, [3] = 0.12, [4] = 0.16, [5] = 0.20 }

local db
local docked, savedPoint, trainerProf
local trainerRows = {}

function LV.Attach(d)
  db = d
  db.trainerLearn = db.trainerLearn or {}
  db.gatherOverride = db.gatherOverride or {}
end

local function settings()
  return RM.Settings and RM.Settings() or {}
end

function LV.Covered(prof) return LV.COVERED[prof] == true end

function LV.SkippedText()
  return "Not covered yet: Enchanting, Mining, Herbalism, Skinning, Fishing."
end

-- Recorded trainer skill wins over the shipped estimate.
function LV.LearnSkill(spell)
  local rec = db and db.trainerLearn and db.trainerLearn[spell]
  if type(rec) == "number" then return rec, false end
  local row = ns.LevelingData and ns.LevelingData.learn and ns.LevelingData.learn[spell]
  if not row then return 1, true end
  return row[1] or 1, row[5] == true
end

function LV.RecordLearn(spell, skill)
  spell, skill = C.SafeNumber(spell), C.SafeNumber(skill)
  if not (db and spell and skill and skill >= 1) then return false end
  db.trainerLearn = db.trainerLearn or {}
  db.trainerLearn[spell] = math.floor(skill)
  if ns.Cache then ns.Cache.Bump() end
  return true
end

-- Gathering professions on the account, from the same alt skill records the Alts tab uses.
-- A manual override in SavedVariables wins when the player sets one.
function LV.Gatherers()
  local flags, A = {}, ns.Alts
  local over = db and db.gatherOverride or {}
  for _, row in ipairs(A and A.Gatherers and A.Gatherers() or {}) do
    for _, prof in ipairs(row.profs or {}) do flags[prof] = true end
  end
  for _, prof in ipairs(LV.GATHER) do
    if over[prof] == true then flags[prof] = true end
    if over[prof] == false then flags[prof] = nil end
  end
  return flags
end

function LV.SetGatherOverride(prof, value)
  if not db then return end
  db.gatherOverride = db.gatherOverride or {}
  if value == nil then db.gatherOverride[prof] = nil else db.gatherOverride[prof] = value and true or false end
  if ns.Cache then ns.Cache.Bump() end
end

-- Manual override for one gathering profession: nil = use the alt records, true = count it, false = ignore it.
function LV.GatherOverride(prof)
  local over = db and db.gatherOverride or {}
  return over[prof]
end

function LV.CycleGatherOverride(prof)
  local cur = LV.GatherOverride(prof)
  if cur == nil then LV.SetGatherOverride(prof, true)
  elseif cur == true then LV.SetGatherOverride(prof, false)
  else LV.SetGatherOverride(prof, nil) end
  return LV.GatherOverride(prof)
end

-- "Gathering: Mining (alt), Skinning (manual)" plus each profession's override state for the buttons.
function LV.GatherLine()
  local flags, parts = LV.Gatherers(), {}
  for _, prof in ipairs(LV.GATHER) do
    if flags[prof] then
      local o = LV.GatherOverride(prof)
      parts[#parts + 1] = prof .. (o == true and " (manual)" or "")
    end
  end
  if #parts == 0 then return "Gathering: none on your alts" end
  return "Gathering: " .. table.concat(parts, ", ")
end

function LV.GatherMask(flags)
  flags = flags or LV.Gatherers()
  local mask = 0
  for i, prof in ipairs(LV.GATHER) do if flags[prof] then mask = mask + 2 ^ (i - 1) end end
  return mask
end

function LV.IsGathered(itemID, flags)
  flags = flags or LV.Gatherers()
  local g = ns.LevelingData and ns.LevelingData.gathered
  if not g then return false end
  for _, prof in ipairs(LV.GATHER) do
    if flags[prof] and g[prof] and g[prof][itemID] then return true end
  end
  return false
end

local function recipeOf(spell)
  for _, r in ipairs(RM.recipes or {}) do if r.spell == spell then return r end end
  return nil
end
LV.RecipeOf = recipeOf

function LV.Chance(r, skill, overtime)
  local base = ns.Planner and ns.Planner.SkillChance(r, skill)
  if not base or base <= 0 then return 0 end
  local bonus = LV.OVERTIME[overtime or 0] or 0
  return math.min(1, base * (1 + bonus))
end

-- Candidate routes for a profession: the fewest-materials route plus every bundled cheapest route.
local function routeSteps(prof, mode, stations)
  local data = ns.LevelingData and ns.LevelingData.routes and ns.LevelingData.routes[prof]
  if not data then return nil end
  local tag = stations and "station" or "plain"
  if mode == "fewest" then
    local block = data.fewest and data.fewest[tag]
    return block and block.steps, data.trainerOnlyTo
  end
  local block = data.cheapest and data.cheapest[tag]
  if not block or not block.routes or #block.routes == 0 then return nil end
  return block.routes, data.trainerOnlyTo
end

function LV.Mode()
  local s = settings()
  return s.levelMode == "fewest" and "fewest" or "cheapest"
end

function LV.StationsOn()
  return settings().levelStations == true
end

function LV.Overtime()
  local n = math.floor(tonumber(settings().workingOvertime) or 0)
  if n < 0 then return 0 end
  if n > 5 then return 5 end
  return n
end

-- Profession the guide follows: the open material's recipe, else the first covered profession you have.
function LV.Profession()
  if docked and trainerProf and LV.Covered(trainerProf) then return trainerProf end
  local st = RM.State and RM.State()
  if st and st.id then
    local made = RM.byProduct[st.id]
    if made and made[1] and LV.Covered(made[1].prof) then return made[1].prof end
    local uses = RM.byReagent[st.id]
    if uses and uses[1] and LV.Covered(uses[1].prof) then return uses[1].prof end
  end
  for _, prof in ipairs({ "Tailoring", "Leatherworking", "Blacksmithing", "Engineering", "Alchemy", "Cooking", "First Aid" }) do
    if RM.Skill(prof) then return prof end
  end
  return "Tailoring"
end

local function expectedCrafts(r, fromSkill, toSkill, overtime)
  local total = 0
  for s = fromSkill, toSkill - 1 do
    local p = LV.Chance(r, s, overtime)
    if p <= 0 then break end
    total = total + 1 / p
  end
  return total
end

-- Walk the route from the player's skill. Intermediates are crafted when stock is short.
-- Owned counts include mailable alts. Gathered materials stay on the shopping list but cost no gold.
-- Supply rule: a crafted trade good (a leather tier, bolt or bar that other recipes use) is bought instead of
-- made when buying it is cheaper, or when making it would need more than LV.SUPPLY_CAP of one material.
LV.SUPPLY_CAP = 3000

local function tradeGood(id, prof)
  local made = RM.byProduct[id] and RM.byProduct[id][1]
  return made ~= nil and made.prof == prof and RM.byReagent[id] ~= nil
end

local function priceOf(id, flags)
  if LV.IsGathered(id, flags) then return 0 end
  return RM.ReagentPrice and RM.ReagentPrice(id) or nil
end

local function unitCost(id, prof, flags, seen)
  local price = priceOf(id, flags)
  local made = RM.byProduct[id] and RM.byProduct[id][1]
  if made and made.prof == prof and not seen[id] then
    seen[id] = true
    local madeCost = 0
    for _, g in ipairs(made.reagents) do madeCost = madeCost + g.n * unitCost(g.id, prof, flags, seen) end
    seen[id] = nil
    madeCost = madeCost / (made.min or 1)
    if tradeGood(id, prof) and price then return math.min(madeCost, price) end
    return madeCost
  end
  return price or 0
end

local function cheaperToBuy(prof, flags)
  local buy = {}
  for id in pairs(RM.byProduct or {}) do
    if tradeGood(id, prof) then
      local price = priceOf(id, flags)
      local made = RM.byProduct[id][1]
      local madeCost = 0
      for _, g in ipairs(made.reagents) do madeCost = madeCost + g.n * unitCost(g.id, prof, flags, { [id] = true }) end
      if price and price < madeCost / (made.min or 1) then buy[id] = true end
    end
  end
  return buy
end

function LV.Plan(prof, skill, forced, buySet)
  prof = prof or LV.Profession()
  skill = skill or RM.Skill(prof) or 1
  skill = math.max(1, math.floor(skill))
  local plan = { prof = prof, skill = skill, covered = LV.Covered(prof), steps = {}, need = {}, gold = 0,
    incomplete = false, trainerOnlyTo = 300, mode = LV.Mode() }
  if not plan.covered then
    plan.note = LV.SkippedText()
    return plan
  end
  if skill >= 300 then
    plan.note = prof .. " is already 300."
    return plan
  end
  local flags = LV.Gatherers()
  local steps, trainerOnlyTo
  local data = ns.LevelingData and ns.LevelingData.routes and ns.LevelingData.routes[prof]
  if forced then
    steps, trainerOnlyTo = forced, data and data.trainerOnlyTo
  elseif plan.mode == "cheapest" then
    -- Pick the bundled route with the lowest gold still to spend, counting owned and gathered mats.
    local routes
    routes, trainerOnlyTo = routeSteps(prof, "cheapest", LV.StationsOn())
    local best, bestScore
    local fewest = routeSteps(prof, "fewest", LV.StationsOn())
    local candidates = {}
    for _, r in ipairs(routes or {}) do candidates[#candidates + 1] = r.steps end
    if fewest then candidates[#candidates + 1] = fewest end
    for _, cand in ipairs(candidates) do
      local p = LV.Plan(prof, skill, cand)
      local score = p.gold + (p.incomplete and 1e12 or 0)
      if not best or score < bestScore then best, bestScore = cand, score end
    end
    steps = best
  else
    steps, trainerOnlyTo = routeSteps(prof, plan.mode, LV.StationsOn())
  end
  plan.trainerOnlyTo = trainerOnlyTo or 300
  plan.route = steps
  plan.buyInstead = buySet
  if not steps then
    plan.note = "No route is bundled for " .. prof .. "."
    return plan
  end
  local overtime = LV.Overtime()
  local stock = {}
  local function have(id)
    if stock[id] == nil then
      local c = ns.Inventory and ns.Inventory.Count(id)
      stock[id] = c and c.total or 0
    end
    return stock[id]
  end
  local raw = {}
  local visiting = {}
  local function take(id, qty)
    local left = have(id)
    if left >= qty then stock[id] = left - qty; return end
    local short = qty - left
    stock[id] = 0
    local made = RM.byProduct[id] and RM.byProduct[id][1]
    if made and made.prof == prof and not visiting[id] and not (plan.buyInstead and plan.buyInstead[id]) then
      local crafts = short / (made.min or 1)
      visiting[id] = true
      for _, g in ipairs(made.reagents) do take(g.id, g.n * crafts) end
      visiting[id] = nil
      stock[id] = (stock[id] or 0) + crafts * (made.min or 1) - short
    else
      raw[id] = (raw[id] or 0) + short
    end
  end

  local current
  for _, st in ipairs(steps) do
    local from, to, spell = st[1], st[2], st[3]
    if to > skill then
      local r = recipeOf(spell)
      if r then
        local a = math.max(skill, from)
        local crafts = expectedCrafts(r, a, to, overtime)
        plan.steps[#plan.steps + 1] = { from = a, to = to, spell = spell, recipe = r, crafts = crafts }
        if not current then current = plan.steps[#plan.steps] end
        for _, g in ipairs(r.reagents) do take(g.id, g.n * crafts) end
        stock[r.product] = have(r.product) + (r.min or 1) * crafts
      end
    end
  end
  plan.current = current
  if current then
    local r = current.recipe
    local known = RM.Knows(r)
    local learn, estimated = LV.LearnSkill(current.spell)
    current.known = known
    current.learn = learn
    current.estimated = estimated
    current.pattern = ns.LevelingData.learn[current.spell] and ns.LevelingData.learn[current.spell][4] ~= nil and false
    current.needsPattern = ns.Learn and ns.Learn.ItemsFor and #ns.Learn.ItemsFor(current.spell) > 0
    current.station = ns.LevelingData.station and ns.LevelingData.station[current.spell]
    if not known then
      current.alt = LV.KnownAlternative(prof, skill, steps)
    end
    -- Keep intermediates the later steps still use.
    current.keep = nil
    if RM.byReagent[r.product] then current.keep = RM.Name(r.product) end
  end
  for id, qty in pairs(raw) do
    local n = math.ceil(qty - 1e-6)
    if n > 0 then
      local gathered = LV.IsGathered(id, flags)
      local price = RM.ReagentPrice and RM.ReagentPrice(id)
      local row = { id = id, name = RM.Name(id), qty = n, gathered = gathered, price = price }
      if gathered then row.gold = 0
      elseif price then row.gold = price * n; plan.gold = plan.gold + row.gold
      else plan.incomplete = true end
      plan.need[#plan.need + 1] = row
    end
  end
  if steps and buySet == nil then
    -- Decide which crafted trade goods to buy, then plan again with that choice.
    local buy = cheaperToBuy(prof, flags)
    for _ = 1, 20 do
      local trial = LV.Plan(prof, skill, steps, buy)
      local over = {}
      for _, row in ipairs(trial.need) do if row.qty > LV.SUPPLY_CAP then over[row.id] = true end end
      if not next(over) then break end
      local added = false
      for id in pairs(RM.byProduct or {}) do
        if not buy[id] and tradeGood(id, prof) and priceOf(id, flags) then
          for _, g in ipairs(RM.byProduct[id][1].reagents) do
            if over[g.id] then buy[id] = true; added = true; break end
          end
        end
      end
      if not added then break end
    end
    return LV.Plan(prof, skill, steps, buy)
  end
  table.sort(plan.need, function(a, b) if a.qty ~= b.qty then return a.qty > b.qty end return a.name < b.name end)
  local gate
  for _, g in ipairs(LV.GATES) do if skill < g and g < 300 then gate = g; break end end
  plan.gate = gate
  return plan
end

function LV.KnownAlternative(prof, skill, steps)
  for _, st in ipairs(steps or {}) do
    if st[2] > skill then
      local r = recipeOf(st[3])
      if r and RM.Knows(r) and skill >= (LV.LearnSkill(st[3])) and LV.Chance(r, skill, LV.Overtime()) > 0 then
        return r
      end
    end
  end
  -- Fall back to the best known skill-up the planner already ranks.
  local list = ns.Planner and ns.Planner.SkillUps(prof, false) or {}
  return list[1] and list[1].r or nil
end

function LV.NextLine(plan)
  plan = plan or LV.Plan()
  if plan.note then return plan.note end
  local cur = plan.current
  if not cur then return plan.prof .. " has no further step." end
  local n = math.max(1, math.ceil(cur.crafts - 1e-6))
  local line = ("Next: %s x%d to %d"):format(RM.Name(cur.recipe.product), n, cur.to)
  if cur.keep then line = line .. ". Keep " .. cur.keep end
  if cur.needsPattern then line = line .. ". Needs the pattern" end
  if cur.station then line = line .. ". Needs " .. cur.station end
  if not cur.known then
    line = line .. ". Not learned"
    if cur.alt then line = line .. "; try " .. RM.Name(cur.alt.product) end
  elseif cur.estimated then
    line = line .. (". Learn skill %d (estimate)"):format(cur.learn)
  end
  return line
end

function LV.NeedLine(plan)
  plan = plan or LV.Plan()
  if not plan.need or #plan.need == 0 then return "Materials: none short." end
  local parts = {}
  for i, row in ipairs(plan.need) do
    if i > 4 then parts[#parts + 1] = ("+%d more"):format(#plan.need - 4); break end
    parts[#parts + 1] = row.name .. " " .. row.qty .. (row.gathered and " gathered" or "")
  end
  local gold = plan.incomplete and "gold incomplete" or (C.Money and C.Money(plan.gold) or tostring(plan.gold))
  return "Need: " .. table.concat(parts, ", ") .. " · " .. gold
end

function LV.AddShopping(plan)
  plan = plan or LV.Plan()
  local S = ns.Shopping
  if not S then return 0 end
  local n = 0
  for _, row in ipairs(plan.need or {}) do
    if S.AddItem(row.id, row.qty, "Leveling " .. plan.prof) then n = n + 1 end
  end
  return n
end

-- Trainer window: read services only. Never calls BuyTrainerService.
function LV.TrainerServices()
  local out = {}
  if not (GetNumTrainerServices and GetTrainerServiceInfo) then return out end
  local n = C.SafeNumber(GetNumTrainerServices()) or 0
  for i = 1, n do
    local name, kind = GetTrainerServiceInfo(i)
    name, kind = C.Safe(name), C.Safe(kind)
    if type(name) == "string" and kind ~= "header" then
      local skillName, rank = nil, nil
      if GetTrainerServiceSkillReq then
        skillName, rank = GetTrainerServiceSkillReq(i)
        skillName, rank = C.Safe(skillName), C.SafeNumber(rank)
      end
      local spell
      for _, r in ipairs(RM.recipes) do
        if r.spell and RM.Name(r.product) == name then spell = r.spell; break end
      end
      if spell and rank then LV.RecordLearn(spell, rank) end
      out[#out + 1] = { index = i, name = name, kind = kind, skill = skillName, rank = rank, spell = spell }
    end
  end
  trainerRows = out
  return out
end

function LV.TrainerMark(spell, plan)
  plan = plan or LV.Plan()
  if not spell or not plan.steps then return "not needed" end
  local skill = plan.skill or 1
  for i, st in ipairs(plan.steps) do
    if st.spell == spell then
      if i == 1 or st.from <= skill + 1 then return "learn now" end
      return "learn later"
    end
  end
  return "not needed"
end

-- Trainer recipes the route still uses: learn now (needed for the current step), learn later, not needed.
function LV.TrainerLine(plan)
  if not docked then return nil end
  plan = plan or LV.Plan()
  local groups = { ["learn now"] = {}, ["learn later"] = {}, ["not needed"] = {} }
  local seen = {}
  for _, row in ipairs(trainerRows) do
    if row.spell and not seen[row.spell] and row.kind ~= "used" then
      seen[row.spell] = true
      local mark = LV.TrainerMark(row.spell, plan)
      groups[mark][#groups[mark] + 1] = row.name
    end
  end
  local parts = {}
  for _, mark in ipairs({ "learn now", "learn later", "not needed" }) do
    local names = groups[mark]
    if #names > 0 then
      local shown = table.concat(names, ", ", 1, math.min(3, #names))
      if #names > 3 then shown = shown .. (" +%d"):format(#names - 3) end
      parts[#parts + 1] = mark .. ": " .. shown
    end
  end
  if #parts == 0 then return "Trainer: no recipes listed." end
  return "Trainer: " .. table.concat(parts, " · ")
end

function LV.TrainerProf()
  if not GetTrainerServiceSkillLine or not GetNumTrainerServices then return nil end
  local n = C.SafeNumber(GetNumTrainerServices()) or 0
  for i = 1, n do
    local line = C.Safe(GetTrainerServiceSkillLine(i))
    if type(line) == "string" and LV.Covered(line) then return line end
  end
  return nil
end

-- Dock the guide to the right of the trainer. Layout only out of combat.
function LV.DockToTrainer()
  local s = settings()
  if s.trainerGuide == false then return false end
  if C.InCombat() then LV.dockPending = true; return false end
  local frame = RM.Frame and RM.Frame()
  local trainer = _G.ClassTrainerFrame
  if not (frame and trainer and trainer.IsShown and trainer:IsShown()) then return false end
  trainerProf = LV.TrainerProf()
  if not trainerProf then return false end
  if not docked then
    local point, rel, relPoint, x, y = frame:GetPoint(1)
    savedPoint = { point, rel, relPoint, x, y }
  end
  frame:ClearAllPoints()
  frame:SetPoint("TOPLEFT", trainer, "TOPRIGHT", 8, 0)
  frame:Show()
  docked = true
  if RM.Settings() then RM.Settings().bestSkillUp = true end
  if ns.Nav then ns.Nav.ShowTab("materials") end
  if RM.Refresh then RM.Refresh() end
  return true
end

function LV.Undock()
  if C.InCombat() then LV.undockPending = true; return end
  local frame = RM.Frame and RM.Frame()
  if not (docked and frame) then docked = false; return end
  frame:ClearAllPoints()
  if savedPoint and savedPoint[1] then
    frame:SetPoint(savedPoint[1], savedPoint[2], savedPoint[3], savedPoint[4] or 0, savedPoint[5] or 0)
  else
    frame:SetPoint("CENTER")
  end
  docked, savedPoint, trainerProf = false, nil, nil
end

function LV.Docked() return docked == true end

local f = CreateFrame("Frame")
f:RegisterEvent("TRAINER_SHOW")
f:RegisterEvent("TRAINER_CLOSED")
f:RegisterEvent("TRAINER_UPDATE")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", function(_, event)
  if event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" then
    if C.InCombat() then
      LV.trainerPending = true
      if event == "TRAINER_SHOW" then LV.dockPending = true end
      return
    end
    ns.Core.SafeCall("trainer learn", LV.TrainerServices)
    if event == "TRAINER_SHOW" then ns.Core.SafeCall("trainer dock", LV.DockToTrainer)
    elseif docked and RM.Refresh then RM.Refresh() end
  elseif event == "TRAINER_CLOSED" then
    ns.Core.SafeCall("trainer undock", LV.Undock)
  elseif event == "PLAYER_REGEN_ENABLED" then
    if LV.trainerPending then LV.trainerPending = nil; ns.Core.SafeCall("trainer learn", LV.TrainerServices) end
    if LV.dockPending then LV.dockPending = nil; ns.Core.SafeCall("trainer dock", LV.DockToTrainer) end
    if LV.undockPending then LV.undockPending = nil; ns.Core.SafeCall("trainer undock", LV.Undock) end
  end
end)
LV._frame = f

if RM.AddModule then RM.AddModule(LV) end
