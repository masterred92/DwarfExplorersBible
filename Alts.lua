-- Alts.lua: what each of your characters knows and holds, account-wide (KennyDwarfExplorersBibleDB.alts).
-- Each character fills its own record when you log in on it and open its professions and bank.
-- Class, level, zone, gold, rested and profession ranks are cheap reads on login and a few later events.
-- Known recipes are recorded only when that character's profession window opens. Nothing is sent anywhere.
local _, ns = ...
local A = {}
ns.Alts = A
local C, RM = ns.Compat, ns.RM
local db, myKey

function A.Attach(d, _, key)
  db, myKey = d, key
  A.Snapshot()
end

local function realmOf(rec, key) return rec.realm or (key and key:match("^(.-)%-[^%-]+%-[^%-]+$")) or "?" end
local function factionOf(rec, key) return rec.faction or (key and key:match("%-([^%-]+)%-[^%-]+$")) or "?" end
local function nameOf(rec, key) return rec.name or (key and key:match("([^%-]+)$")) or "?" end

local function bump() if ns.Cache then ns.Cache.Bump() end end

-- Your characters on this realm (you first): { key, name, faction, isMe, mailable (same faction), rec, skills }.
function A.Characters()
  if not db then return {} end
  local function build()
    local me = db.alts[myKey]
    local realm, faction = me and realmOf(me, myKey), me and factionOf(me, myKey)
    local out = {}
    for key, rec in pairs(db.alts) do
      if type(rec) == "table" and realmOf(rec, key) == realm then
        local isMe = key == myKey
        out[#out + 1] = { key = key, name = nameOf(rec, key), faction = factionOf(rec, key), isMe = isMe,
          mailable = (not isMe) and factionOf(rec, key) == faction, rec = rec, skills = rec.skills or {} }
      end
    end
    table.sort(out, function(a, b) if a.isMe ~= b.isMe then return a.isMe end return a.name < b.name end)
    return out
  end
  return ns.Cache and ns.Cache.Get("alts.chars", build) or build()
end

-- Class-locked skills: Poisons is Rogue, Comprehension is Mage. Other professions have no class gate.
A.CLASS_PROF = { Poisons = "ROGUE", Comprehension = "MAGE" }
-- Crafting professions that award a Legacy Point at 150, 225 and 300. Gathering, Cooking, Fishing and First Aid do not.
A.LEGACY_MARKS = { 150, 225, 300 }
A.LEGACY_PROFS = { "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Leatherworking", "Tailoring" }
A.LEGACY_TOTAL = 18

function A.ClassAllows(class, prof)
  local need = A.CLASS_PROF[prof]
  if not need then return true end
  return class == need
end

-- Class unknown on an old save: allow a class skill only when that skill is already recorded.
function A.CanUseProf(rec, prof)
  if type(rec) ~= "table" or type(prof) ~= "string" then return false end
  local need = A.CLASS_PROF[prof]
  if not need then return true end
  if rec.class then return rec.class == need end
  return rec.skills ~= nil and rec.skills[prof] ~= nil
end

-- Completed marks and the next mark for one skill rank. skill 149 -> {}, 150; 225 -> {150, 225}, 300; 300 -> all, nil.
function A.ProfMilestones(skill)
  skill = C.SafeNumber(skill) or 0
  local done, nextMark = {}, nil
  for _, mark in ipairs(A.LEGACY_MARKS) do
    if skill >= mark then done[#done + 1] = mark
    elseif not nextMark then nextMark = mark end
  end
  return done, nextMark
end

function A.CharLegacyText(rec)
  if type(rec) ~= "table" then return "" end
  local parts = {}
  for _, prof in ipairs(A.LEGACY_PROFS) do
    local skill = rec.skills and rec.skills[prof]
    if skill then
      local done = A.ProfMilestones(skill)
      if #done > 0 then parts[#parts + 1] = ("%s %d"):format(prof, done[#done]) end
    end
  end
  return table.concat(parts, " · ")
end

-- Account-wide: a crafting milestone counts once if any recorded character has reached it.
-- Closest next is the incomplete mark with the fewest skill points left on the character nearest it.
function A.AccountLegacy()
  local best, holder = {}, {}
  if db then
    for key, rec in pairs(db.alts) do
      if type(rec) == "table" then
        for _, prof in ipairs(A.LEGACY_PROFS) do
          local skill = rec.skills and C.SafeNumber(rec.skills[prof])
          if skill and (not best[prof] or skill > best[prof]) then
            best[prof] = skill
            holder[prof] = { name = nameOf(rec, key), skill = skill, key = key }
          end
        end
      end
    end
  end
  local done, nextHit = 0, nil
  for _, prof in ipairs(A.LEGACY_PROFS) do
    local skill = best[prof] or 0
    local marks = A.ProfMilestones(skill)
    done = done + #marks
    local _, nxt = A.ProfMilestones(skill)
    if nxt and best[prof] then
      local need = nxt - skill
      if not nextHit or need < nextHit.need or (need == nextHit.need and prof < nextHit.prof) then
        nextHit = { name = holder[prof].name, prof = prof, mark = nxt, skill = skill, need = need }
      end
    end
  end
  return { done = done, total = A.LEGACY_TOTAL, next = nextHit }
end

function A.LegacySummary()
  local s = A.AccountLegacy()
  local text = ("Legacy %d/%d"):format(s.done, s.total)
  if s.next then
    text = text .. (" · next %s %s %d (%d to go)"):format(s.next.name, s.next.prof, s.next.mark, s.next.need)
  elseif s.done >= s.total then
    text = text .. " · all crafting milestones done"
  end
  return text
end

-- Gathering professions recorded on the account. The leveling guide uses this; Alts rows stay unchanged.
A.GATHER_PROFS = { "Mining", "Herbalism", "Skinning", "Fishing" }
function A.Gatherers()
  local out = {}
  for _, ch in ipairs(A.Characters()) do
    local profs = {}
    for _, prof in ipairs(A.GATHER_PROFS) do
      if ch.skills and ch.skills[prof] then profs[#profs + 1] = prof end
    end
    if #profs > 0 then out[#out + 1] = { name = ch.name, key = ch.key, profs = profs, isMe = ch.isMe } end
  end
  return out
end

-- Who can craft: one row per character with the recipe's profession or the recipe itself.
-- target = a recipe table or an itemID (its first recipe). Rows { name, key, prof, skill, knows, isMe }, those who
-- know it first, then highest skill. Wrong-class characters never appear.
function A.WhoCanCraft(target)
  local r = type(target) == "table" and target or (RM.byProduct[target] or {})[1]
  if not r then return {} end
  local out = {}
  for _, ch in ipairs(A.Characters()) do
    local skill = ch.skills[r.prof]
    local knows = ch.rec.learned ~= nil and ch.rec.learned[r.product] == true
    if (skill or knows) and A.CanUseProf(ch.rec, r.prof) then
      out[#out + 1] = { name = ch.name, key = ch.key, prof = r.prof, skill = skill, knows = knows, isMe = ch.isMe,
        recipeSkill = r.skill }
    end
  end
  table.sort(out, function(a, b)
    if a.knows ~= b.knows then return a.knows end
    if (a.skill or 0) ~= (b.skill or 0) then return (a.skill or 0) > (b.skill or 0) end
    return a.name < b.name
  end)
  return out
end

-- "Blacksmithing 185 · Knows recipe" / "Blacksmithing 140 · doesn't know it yet".
function A.CraftText(row)
  return ("%s · %s%s · %s"):format(row.name, row.prof, row.skill and (" " .. row.skill) or "",
    row.knows and "Knows recipe" or "doesn't know it yet")
end

-- Who has mats: { { itemID, name, total, holders = { { name, bags, bank, isMe } } } }, most first.
-- filter (optional) keeps rows whose item name or a holder's name contains it (case-insensitive).
function A.WhoHasMats(filter)
  local rows = ns.Cache and ns.Cache.Get("alts.mats", A.BuildMats) or A.BuildMats()
  filter = (filter or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if filter == "" then return rows end
  local out = {}
  for _, row in ipairs(rows) do
    local hit = row.name:lower():find(filter, 1, true) ~= nil
    for _, h in ipairs(row.holders) do if h.name:lower():find(filter, 1, true) then hit = true end end
    if hit then out[#out + 1] = row end
  end
  return out
end

function A.BuildMats()
  local byItem, rows = {}, {}
  for _, ch in ipairs(A.Characters()) do
    for _, part in ipairs({ "bags", "bank" }) do
      for id, n in pairs(ch.rec[part] or {}) do
        if RM.byReagent[id] then
          local row = byItem[id]
          if not row then row = { itemID = id, name = RM.Name(id), total = 0, holders = {}, by = {} }; byItem[id] = row; rows[#rows + 1] = row end
          local h = row.by[ch.key]
          if not h then h = { name = ch.name, bags = 0, bank = 0, isMe = ch.isMe }; row.by[ch.key] = h; row.holders[#row.holders + 1] = h end
          h[part] = h[part] + n
          row.total = row.total + n
        end
      end
    end
  end
  for _, row in ipairs(rows) do
    row.by = nil
    table.sort(row.holders, function(a, b) if a.bags + a.bank ~= b.bags + b.bank then return a.bags + a.bank > b.bags + b.bank end return a.name < b.name end)
  end
  table.sort(rows, function(a, b) if a.total ~= b.total then return a.total > b.total end return a.itemID < b.itemID end)
  return rows
end

-- "Copper Bar — 42 total: Main 14, Bankalt 28 (bank)"
function A.MatsText(row)
  local parts = {}
  for _, h in ipairs(row.holders) do
    parts[#parts + 1] = ("%s %d%s"):format(h.name, h.bags + h.bank, (h.bags == 0 and h.bank > 0) and " (bank)" or "")
  end
  return ("%s — %d total: %s"):format(row.name, row.total, table.concat(parts, ", "))
end

-- Forget another character's record (it fills again next time you log in on it).
function A.Forget(key)
  if not db or key == myKey or not db.alts[key] then return false end
  db.alts[key] = nil
  if RM.Settings and RM.Settings() and RM.Settings().filterAlt == key then RM.SetFilterAlt(nil) end
  bump()
  return true
end

-- Find another character by name. Same realm first; a unique name on another realm still matches.
function A.FindByName(name)
  if not db or type(name) ~= "string" then return nil end
  name = name:gsub("^%s+", ""):gsub("%s+$", ""):lower()
  if name == "" then return nil end
  local me = db.alts[myKey]
  local realm = me and realmOf(me, myKey)
  local same, any = {}, {}
  for key, rec in pairs(db.alts) do
    if type(rec) == "table" and key ~= myKey and nameOf(rec, key):lower() == name then
      any[#any + 1] = key
      if realmOf(rec, key) == realm then same[#same + 1] = key end
    end
  end
  if #same == 1 then return same[1] end
  if #same == 0 and #any == 1 then return any[1] end
  return nil
end

function A.ForgetName(name)
  local key = A.FindByName(name)
  if not key then return false end
  return A.Forget(key)
end

function A.HasAlts() return #A.Characters() > 1 end
function A.Status()
  local n = #A.Characters()
  if n <= 1 then return "Log in on your other characters once and open their professions/bank so DEB can remember them." end
  return ("%d characters on this realm"):format(n)
end

-- Cheap snapshot of the logged-in character. No bag scan and no recipe scan.
function A.ReadProfessions(rec)
  rec.skills = rec.skills or {}
  rec.skillsMax = rec.skillsMax or {}
  if not (GetProfessions and GetProfessionInfo) then return end
  local ok, a, b, c, d, e = pcall(GetProfessions)
  if not ok then return end
  for _, idx in ipairs({ a, b, c, d, e }) do
    idx = C.SafeNumber(idx)
    if idx then
      local valid, name, _, rank, maxRank = pcall(GetProfessionInfo, idx)
      name, rank, maxRank = C.Safe(name), C.SafeNumber(rank), C.SafeNumber(maxRank)
      if valid and type(name) == "string" and name ~= "" and rank then
        rec.skills[name] = rank
        if maxRank then rec.skillsMax[name] = maxRank end
      end
    end
  end
end

function A.Snapshot()
  if not db or not myKey then return false end
  local rec = db.alts[myKey]
  if type(rec) ~= "table" then return false end
  rec.learned, rec.skills = rec.learned or {}, rec.skills or {}
  if UnitClass then
    local _, classFile = UnitClass("player")
    classFile = C.Safe(classFile)
    if type(classFile) == "string" and classFile ~= "" then rec.class = classFile end
  end
  if UnitLevel then rec.level = C.SafeNumber(UnitLevel("player")) or rec.level end
  rec.zone = C.GetZone() or rec.zone
  local money = C.GetMoney()
  if money ~= nil then rec.money = money end
  if GetXPExhaustion then
    local xp = C.SafeNumber(GetXPExhaustion())
    rec.rested = xp ~= nil and xp > 0
  elseif IsResting then
    rec.rested = C.Safe(IsResting()) == true
  end
  A.ReadProfessions(rec)
  rec.seen = C.Now()
  bump()
  return true
end

function A.GoldText(copper)
  copper = C.SafeNumber(copper)
  if copper == nil then return "?" end
  if copper <= 0 then return "0c" end
  return C.Money(copper)
end

function A.ClassRGB(class)
  local c = type(class) == "string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if c and C.SafeNumber(c.r) and C.SafeNumber(c.g) and C.SafeNumber(c.b) then return { c.r, c.g, c.b } end
  return { 1, 1, 1 }
end

function A.ProfText(rec)
  local parts = {}
  local skills = rec and rec.skills or {}
  local names = {}
  for prof in pairs(skills) do names[#names + 1] = prof end
  table.sort(names)
  for _, prof in ipairs(names) do
    local skill, maxs = skills[prof], rec.skillsMax and rec.skillsMax[prof]
    parts[#parts + 1] = maxs and ("%s %d/%d"):format(prof, skill, maxs) or ("%s %d"):format(prof, skill)
  end
  if #parts == 0 then return "No professions recorded yet" end
  return table.concat(parts, " · ")
end

function A.SeenText(rec)
  if not rec or not rec.seen then return "never" end
  local ago = RM.Ago and RM.Ago(C.Now() - rec.seen) or "?"
  return ago .. " ago"
end

-- Roster rows for this realm, you first. filter matches a character name.
function A.Roster(filter)
  filter = (filter or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local out, gold = {}, 0
  for _, ch in ipairs(A.Characters()) do
    local rec = ch.rec
    if rec.money then gold = gold + rec.money end
    if filter == "" or ch.name:lower():find(filter, 1, true) then
      out[#out + 1] = {
        key = ch.key, name = ch.name, isMe = ch.isMe, rec = rec,
        class = rec.class, level = rec.level, zone = rec.zone, money = rec.money, rested = rec.rested == true,
        color = A.ClassRGB(rec.class), profs = A.ProfText(rec), gold = A.GoldText(rec.money), seen = A.SeenText(rec),
        legacy = A.CharLegacyText(rec),
      }
    end
  end
  return out, gold
end

function A.RealmGold()
  local _, gold = A.Roster("")
  return gold
end

-- Recipe the item teaches, or the first recipe that makes it.
function A.RecipeForItem(itemID)
  if not itemID then return nil end
  local L = ns.Learn
  if L and L.Teaches then
    local spell = L.Teaches(itemID)
    if spell and L.RecipeOf then
      local r = L.RecipeOf(spell)
      if r then return r end
    end
  end
  return (RM.byProduct[itemID] or {})[1]
end

local function canLearn(skill, need)
  if not skill then return false end
  need = need or 0
  return need <= 0 or skill >= need
end

-- One unobtrusive line: "Alts: Thoric (Known), Brann (Alchemy 225)". Other characters on this realm only.
A.STATUS_MAX = 5
function A.RecipeStatus(target)
  local r = type(target) == "table" and target or A.RecipeForItem(target)
  if not r then return nil end
  local parts = {}
  for _, ch in ipairs(A.Characters()) do
    if not ch.isMe and A.CanUseProf(ch.rec, r.prof) then
      local skill = ch.skills[r.prof]
      local knows = ch.rec.learned ~= nil and ch.rec.learned[r.product] == true
      if knows then
        parts[#parts + 1] = ch.name .. " (Known)"
      elseif canLearn(skill, r.skill) then
        parts[#parts + 1] = ("%s (%s %d)"):format(ch.name, r.prof, skill)
      end
    end
  end
  if #parts == 0 then return nil end
  table.sort(parts)
  local extra = 0
  if #parts > A.STATUS_MAX then extra = #parts - A.STATUS_MAX; for i = #parts, A.STATUS_MAX + 1, -1 do parts[i] = nil end end
  local line = "Alts: " .. table.concat(parts, ", ")
  if extra > 0 then line = line .. (" +%d more"):format(extra) end
  return line
end

function A.TooltipOn()
  local s = RM.Settings and RM.Settings()
  return s == nil or s.altTooltip ~= false
end

function A.AddTooltip(tooltip, itemID)
  if not A.TooltipOn() or not tooltip then return end
  local line = A.RecipeStatus(itemID)
  if line then tooltip:AddLine(line, 0.6, 0.8, 0.6, true) end
end

function A.AddRecipeLine(tooltip, r)
  if not A.TooltipOn() or not tooltip then return end
  local line = A.RecipeStatus(r)
  if line then tooltip:AddLine(line, 0.6, 0.8, 0.6, true) end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_MONEY")
f:RegisterEvent("PLAYER_LEVEL_UP")
f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
f:RegisterEvent("PLAYER_UPDATE_RESTING")
f:RegisterEvent("SKILL_LINES_CHANGED")
f:SetScript("OnEvent", function()
  if db and myKey then ns.Core.SafeCall("alt snapshot", A.Snapshot) end
end)
A._frame = f

RM.AddModule(A)
