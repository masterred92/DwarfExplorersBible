-- Private dungeon notebook. Never put observations in shared drop samples.
local _, ns = ...
local M,C,E = ns.RM,ns.Compat,ns.Upgrades.Equipment
local P = {}
ns.Dungeons=P
P.classes={"WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID"}
P.profiles={
  WARRIOR={"Arms","Fury","Protection"}, PALADIN={"Retribution","Holy","Protection"},
  HUNTER={"Marksmanship","Beast Mastery","Survival"}, ROGUE={"Combat","Assassination","Subtlety"},
  PRIEST={"Shadow","Holy","Discipline"}, SHAMAN={"Enhancement","Elemental","Restoration"},
  MAGE={"Frost","Fire","Arcane"}, WARLOCK={"Affliction","Demonology","Destruction"},
  DRUID={"Cat","Bear","Balance","Restoration"},
}
local types={Arms="power",Fury="power",Protection="tank",Retribution="power",Holy="heal",
  Marksmanship="ranged",["Beast Mastery"]="ranged",Survival="ranged",Combat="agile",
  Assassination="agile",Subtlety="agile",Discipline="heal",Enhancement="power",Restoration="heal",
  Cat="agile",Bear="tank"}
local weights={
  power={STRENGTH=2,AGILITY=1,ATTACK_POWER=1},
  agile={AGILITY=2,STRENGTH=1,ATTACK_POWER=1},
  ranged={AGILITY=2,ATTACK_POWER=1,RANGED_ATTACK_POWER=1,INTELLECT=.4},
  tank={STAMINA=2,ARMOR=.025,RESISTANCE0_NAME=.025,AGILITY=1,STRENGTH=.7,DEFENSE_SKILL_RATING=2,DODGE_RATING=2,BLOCK_VALUE=1},
  heal={INTELLECT=1.5,SPIRIT=1,SPELL_POWER=1,SPELL_HEALING_DONE=1,MANA_REGENERATION=2},
  caster={INTELLECT=1.2,SPIRIT=.5,SPELL_POWER=1.5,SPELL_DAMAGE_DONE=1.5},
}
local schools={Shadow="SHADOW",Frost="FROST",Fire="FIRE",Arcane="ARCANE",Affliction="SHADOW",
  Destruction="FIRE",Elemental="NATURE",Balance="NATURE"}
-- Modest build preferences on top of the role weights, not damage simulation.
local preference={
  Arms={STRENGTH=.25},Fury={HIT_RATING=.45},Protection={BLOCK_VALUE=.5},
  Retribution={SPELL_POWER=.45},Holy={SPELL_HEALING_DONE=.3},Discipline={INTELLECT=.3},
  Marksmanship={RANGED_ATTACK_POWER=.3},Survival={AGILITY=.25},["Beast Mastery"]={STAMINA=.25},
  Combat={HIT_RATING=.35},Assassination={CRIT_RATING=.4},Subtlety={AGILITY=.2},
  Enhancement={INTELLECT=.35},Restoration={SPIRIT=.3},Bear={ARMOR=.015,RESISTANCE0_NAME=.015},
  Cat={STRENGTH=.4},Demonology={STAMINA=.4},Affliction={SPELL_POWER=.2},
  Fire={CRIT_RATING=.4},Frost={INTELLECT=.1},Arcane={INTELLECT=.35},
  Shadow={SPIRIT=.25},Elemental={CRIT_RATING=.35},Balance={INTELLECT=.2},Destruction={CRIT_RATING=.35},
}
local function score(x,spec,mode)
  local role=types[spec] or "caster"
  local w,total=weights[role],0
  if not x.stats then return end
  local dps=x.dps
  for k,v in pairs(x.stats) do
    k=k:gsub("^ITEM_MOD_",""):gsub("_SHORT$","")
    local factor=w[k]
    if k=="STAMINA" then factor=(factor or .45)+(mode=="PvP" and 1.35 or 0)
    elseif k=="SPIRIT" and mode=="Levelling" then factor=(factor or 0)+.55
    elseif k=="HIT_RATING" then factor=role=="heal" and 0 or mode=="PvE" and 2 or 1
    elseif k=="CRIT_RATING" or k=="HASTE_RATING" then factor=1.3
    elseif k=="RESILIENCE_RATING" then factor=mode=="PvP" and 2 or 0
    elseif schools[spec] and k:find(schools[spec],1,true) and k:find("DAMAGE",1,true) then factor=1.6
    elseif k=="DAMAGE_PER_SECOND" then dps=v end
    local bonus=preference[spec]
    total=total+v*((factor or 0)+(bonus and bonus[k] or 0))
  end
  if x.kind==2 and ((role=="ranged" and x.slot==18) or
    (x.slot~=18 and spec~="Cat" and spec~="Bear" and (role=="agile" or role=="power" or role=="tank"))
    or (mode=="Levelling" and x.sub==19)) then
    if not dps then return end
    total=total+dps*(x.sub==19 and 2 or 5)
  end
  return total
end
P.Score=score

-- Scrolls to inspect. No assumption that an enchant or crafter is available.
function P.Enchant(slot,spec,mode)
  local role=types[spec] or "caster"
  if slot=="Feet" then return 273530,"Minor Speed" end
  if slot=="Chest" then
    if role=="tank" or mode=="PvP" then return 273559,"Major Stamina" end
    return 273558,"Greater Stats"
  end
  if slot=="Wrists" then
    if mode~="PvP" and (role=="heal" or role=="caster") then return 273545,"Greater Intellect" end
    return 273548,"Superior Stamina"
  end
  if slot=="Hands" then
    if role=="power" then return 273550,"Greater Strength" end
    if role=="agile" or role=="ranged" or role=="tank" then return 273549,"Greater Agility" end
  end
  if slot=="Back" then return 273551,"Greater Resistance" end
  if slot=="Main hand" then
    if role=="heal" then return 273571,"Healing Power" end
    if role=="caster" then return 273570,"Spell Power" end
    if role=="power" or (role=="agile" and spec~="Cat") then return 273566,"Crusader" end
  end
end

local byNPC={}
P.tracked={[7001]=true}
for zone,bosses in pairs(ns.DungeonData) do
  for id in pairs(bosses) do if type(id)=="number" then byNPC[id]=zone; for j=3,#bosses[id],2 do P.tracked[bosses[id][j]]=true end end end
end
local dirty=true
function P.Observe(items)
  if not IsInInstance then return end
  local inside,kind=IsInInstance()
  if not C.Safe(inside) or C.Safe(kind)~="party" then return end
  local s=M.Settings()
  s.dungeonFinds=s.dungeonFinds or {}
  for id,guid in pairs(items) do
    local cid=ns.Drops.CreatureID(guid)
    local zone=byNPC[cid] or C.GetZone()
    if cid and zone and zone~="" and not s.dungeonFinds[id] then
      s.dungeonFinds[id]={zone=zone,cid=cid}
      dirty=true
    end
  end
end
local index,cache,queue,missing,running={}, {}, {},0,false
local function sources()
  index={}
  local function add(id,zone,boss,seen,n,entry)
    P.tracked[id]=true
    index[id]=index[id] or {}
    if not index[id][zone] or (seen or 0)>(index[id][zone].seen or 0) then
      index[id][zone]={zone=zone,boss=boss,seen=seen,n=n,entry=entry}
    end
  end
  local live=DropTablesData
  for zone,bosses in pairs(ns.DungeonData) do
    for cid,row in pairs(bosses) do
      if type(cid)=="number" then
        local mob=live and live.format==1 and live.mobs and live.mobs[cid]
        local name=row[1]~="" and row[1] or (mob and mob.name) or ("NPC #"..cid)
        for i=3,#row,2 do add(row[i],zone,name,row[i+1],row[2],bosses.entry) end
        if mob then
          local counts,n={},0
          for _,bucket in pairs(mob.buckets or {}) do
            n=n+(bucket.opened or 0)
            for id,e in pairs(bucket.items or {}) do counts[id]=(counts[id] or 0)+(e.drops or 0) end
          end
          for id,count in pairs(counts) do
            if count>0 and count<=n and count*30>=n then add(id,zone,name,count,n,bosses.entry) end
          end
        end
      end
    end
  end
  add(7001,"Blackfathom Deeps","Blackfathom Villainy · quest",nil,nil,18)
  index[7001]["Blackfathom Deeps"].quest=true
  for id,v in pairs(M.Settings().dungeonFinds or {}) do
    local data=ns.DungeonData[v.zone]
    add(id,v.zone,"Personal sighting · NPC #"..v.cid,nil,nil,data and data.entry or 0)
  end
end
local function inspect(x)
  x.stats=E.stats(x.link)
  if x.kind==2 and C_TooltipInfo and C_TooltipInfo.GetHyperlink and x.link then
    local ok,t=pcall(C_TooltipInfo.GetHyperlink,x.link)
    if ok and type(C.Safe(t))=="table" and type(C.Safe(t.lines))=="table" then
      for _,line in ipairs(t.lines) do
        local s=C.Safe(line.leftText)
        if type(s)=="string" then
          x.dps=x.dps or tonumber(s:match("([%d%.]+) damage per second") or "")
        end
      end
    end
  end
end
local retried=false
local function batch()
  if C.InCombat() or ns.Nav.CurrentTab()~="dungeons" then running=false; return end
  for _=1,(C_Timer and C_Timer.After) and 18 or #queue do
    local id=table.remove(queue)
    if not id then break end
    local x=E.info(id)
    if not x then missing=missing+1
    elseif x.slot then
      x.id=id
      E.restrictions(x)
      inspect(x)
      x.category,x.limit=E.unique(id)
      cache[id]=x
    else cache[id]=false end
  end
  if #queue>0 and C_Timer and C_Timer.After then C_Timer.After(.04,batch); return end
  if missing>0 and not retried and C_Timer and C_Timer.After then
    retried=true
    missing=0
    for id in pairs(index) do
      if cache[id]==nil then
        local kind=C.GetItemClass(id)
        if not kind or kind==2 or kind==4 then queue[#queue+1]=id end
      end
    end
    C_Timer.After(.6,batch)
    return
  end
  running=false
  if M.RefreshCurrent then M.RefreshCurrent() end
end
function P.Load(retry)
  if running or C.InCombat() then return end
  if dirty or retry then
    dirty=false
    retried=false
    sources()
    queue,missing={},0
    if retry then cache={} end
    for id in pairs(index) do
      local kind=C.GetItemClass(id)
      if cache[id]==nil and (not kind or kind==2 or kind==4) then queue[#queue+1]=id end
    end
  end
  if #queue>0 then running=true; batch() end
end
function P.Status()
  if running or #queue>0 then return "Loading · "..#queue end
  return missing>0 and missing.." uncached · Retry" or "Sampled loot"
end

-- Score one possible swap. Don't silently discard a second weapon, shield or unique limit.
local function swap(x,gear,categories,values)
  local slot=x.slot
  if slot==11 or slot==13 then
    if gear[slot] and (not gear[slot+1] or (values[slot+1] or 0)<(values[slot] or 0)) then slot=slot+1 end
  end
  local old=gear[slot]
  if slot==17 and gear[16] and gear[16].loc=="INVTYPE_2HWEAPON" then return slot,nil,"Needs main hand" end
  if slot==16 and x.loc=="INVTYPE_2HWEAPON" and gear[17] then return slot,nil,"Two-slot swap" end
  if x.category and (categories[x.category] or 0)-(old and old.category==x.category and 1 or 0)>=x.limit then
    return slot,nil,"Unique conflict"
  end
  if old and (not values[slot] or values[slot]<=0) then return slot,nil,"Check equipped" end
  return slot,old
end
local function earlier(a,b)
  if not b or a.level~=b.level then return not b or a.level<b.level end
  if a.value~=b.value then return a.value>b.value end
  if a.itemID~=b.itemID then return a.itemID<b.itemID end
  return a.zone<b.zone
end
local function better(a,b)
  if a.priority~=b.priority then return a.priority>b.priority end
  if a.level~=b.level then return a.level<b.level end
  if a.itemID~=b.itemID then return a.itemID<b.itemID end
  return a.zone<b.zone
end
local function owned(rec,id)
  if (rec.bags or {})[id] and rec.bags[id]>0 then return "Bags" end
  if (rec.bank or {})[id] and rec.bank[id]>0 then return "Bank" end
end
function P.Plan(rec,spec,mode,level,items,locations,budget)
  if not items and (running or #queue>0) then return {},P.Status() end
  local gear,cats,values,worn,rows,pool={},{},{},{},{},{}
  if rec.gear then
    gear,cats=E.equipped(rec)
    if not gear then return {},"Gear uncached · Retry" end
    for slot,x in pairs(gear) do
      inspect(x)
      values[slot]=score(x,spec,mode)
      worn[x.id]="Equipped"
    end
  end
  for id,x in pairs(items or cache) do
    local use=x and E.eligibility(x,rec)
    if use then
      local value=score(x,spec,mode)
      local slot,old,check=swap(x,gear,cats,values)
      local have=worn[id] or owned(rec,id)
      for zone,src in pairs((locations or index)[id]) do
        local at=math.max(1,use,src.entry)
        local e={kind="item",itemID=id,name=x.name,link=x.link,slot=E.labels[x.slot],zone=zone,
          source=src,level=at,old=old,have=have,value=value,check=check,loc=x.loc}
        if not check and value and value>0 then
          e.gain=value-(values[slot] or 0)
          local group=x.slot..(x.loc=="INVTYPE_2HWEAPON" and "two" or "")
          pool[group]=pool[group] or {}
          e.group=group
          table.insert(pool[group],e)
        end
        if at<=level then rows[#rows+1]=e end
      end
    end
  end
  for _,e in ipairs(rows) do
    local nextItem
    if e.group then
      for _,r in ipairs(pool[e.group]) do
        local available=not budget or r.have or r.source.quest or
          (r.source.n and r.source.n>=5 and r.source.seen/r.source.n>=.1)
        if available and r.itemID~=e.itemID and r.level<=60 and r.value>=e.value*1.10 and
          earlier(r,nextItem) then
          nextItem=r
        end
      end
    end
    e.nextItem=nextItem
    e.span=nextItem and math.max(0,nextItem.level-level)
    e.priority=e.gain or -100000
    if mode=="Levelling" and e.gain and e.gain>0 and e.span then
      if items or missing==0 then e.priority=e.gain*(1+math.min(e.span,12)/20) end
    end
    e.right1=e.have or e.check or (e.gain and ("%+.1f pts"):format(e.gain)) or "Inspect effect"
    e.right2=e.span and (e.span==0 and "Better available" or "~"..e.span.." levels") or "Next unknown"
    e.line2="L"..e.level.." · "..e.slot.." · "..e.source.boss
  end
  table.sort(rows,better)
  return rows,P.Status()..(rec.gear and "" or " · no gear baseline")
end

-- Only the best eligible upgrade per slot contributes to a dungeon's priority.
function P.Groups(rows,filter,slot,pins,zone)
  local map,groups,top={},{},{}
  for _,e in ipairs(rows) do
    local upgrade=e.gain and e.gain>0 and not e.have
    local best=upgrade and not top[e.slot]
    if best then top[e.slot]=true end
    if (not zone or zone==e.zone) and (not slot or slot==e.slot) and
      (filter=="All" or (filter=="Upgrades" and upgrade) or (filter=="Top slots" and best)
      or (filter=="Pinned" and pins[e.itemID]) or (filter=="Owned" and e.have)) then
      local g=map[e.zone]
      if not g then
        g={zone=e.zone,points=0,slots={},rows={},n=0}
        map[e.zone]=g
        groups[#groups+1]=g
      end
      if upgrade and not g.slots[e.slot] then
        g.slots[e.slot]=true
        g.points=g.points+e.priority
        g.n=g.n+1
      end
      g.rows[#g.rows+1]=e
    end
  end
  table.sort(groups,function(a,b)
    if a.points~=b.points then return a.points>b.points end
    return a.zone<b.zone
  end)
  return groups
end
