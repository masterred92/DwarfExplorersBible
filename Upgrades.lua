-- Equipment is private to each alt record. Never put item links in realm sharing.
local _, ns = ...
local M, C, Core = ns.RM, ns.Compat, ns.Core
local U = {}
ns.Upgrades = U
local slots = { HEAD=1, NECK=2, SHOULDER=3, CHEST=5, ROBE=5, WAIST=6, LEGS=7, FEET=8,
  WRIST=9, HAND=10, FINGER=11, TRINKET=13, CLOAK=15, WEAPON=16, WEAPONMAINHAND=16,
  ["2HWEAPON"]=16, SHIELD=17, HOLDABLE=17, WEAPONOFFHAND=17, RANGED=18, RANGEDRIGHT=18, THROWN=18 }
local labels = {"Head","Neck","Shoulders","Shirt","Chest","Waist","Legs","Feet","Wrists","Hands",
  "Ring","Ring","Trinket","Trinket","Back","Main hand","Off hand","Ranged"}
local armor = { WARRIOR=4,PALADIN=4,HUNTER=3,SHAMAN=3,ROGUE=2,DRUID=2,MAGE=1,PRIEST=1,WARLOCK=1 }
-- Weapon subclasses potentially learnable by class. Actual training can vary.
local weapons = {
  WARRIOR="0 1 2 3 4 5 6 7 8 10 13 15 16 18", PALADIN="0 1 4 5 6 7 8",
  ROGUE="2 3 4 7 13 15 16 18", HUNTER="0 1 2 3 6 7 8 10 13 15 16 18",
  SHAMAN="0 1 4 5 10 13 15", DRUID="4 5 10 13 15", PRIEST="4 10 15 19",
  MAGE="7 10 15 19", WARLOCK="7 10 15 19",
}
local function slotOf(loc)
  return type(loc) == "string" and slots[loc:gsub("^INVTYPE_","")]
end
local function read(fn,...)
  if not fn then return end
  local ok,v = pcall(fn,...)
  if ok then return C.Safe(v) end
end
local function info(id)
  if not (C_Item and C_Item.GetItemInfo) then return end
  local ok,name,link,_,ilvl,level,_,_,_,loc,_,_,kind,sub,bind = pcall(C_Item.GetItemInfo,id)
  if not ok or not C.Safe(name) or not C.SafeNumber(ilvl) or not C.SafeNumber(level) then return end
  return {name=name,link=C.Safe(link),ilvl=ilvl,level=level,loc=C.Safe(loc),slot=slotOf(C.Safe(loc)),
    kind=C.SafeNumber(kind),sub=C.SafeNumber(sub),bind=C.SafeNumber(bind)}
end
local function transferable(item)
  return item and (item.bind==0 or item.bind==2 or item.bind==3)
end
function U.Snapshot()
  local rec = M.Char()
  if not rec or C.InCombat() or not GetInventoryItemID then return end
  local gear = {}
  for i=1,18 do
    local ok,id = pcall(GetInventoryItemID,"player",i)
    if not ok or C.IsSecret(id) then return end
    if C.SafeNumber(id) and id>0 then
      gear[i] = {id=id, link=read(GetInventoryItemLink,"player",i)}
    elseif id and id~=0 then return end
  end
  rec.gear,rec.gearAt = gear,C.Now()
  ns.Cache.Bump()
end
-- Supplement class ceilings with restrictions that the client actually reports.
local function restrictions(x)
  local data=read(C_TooltipInfo and C_TooltipInfo.GetHyperlink,x.link)
  if type(data)~="table" or type(C.Safe(data.lines))~="table" then return end
  for _,line in ipairs(data.lines) do
    local t=C.Safe(line.leftText)
    if type(t)=="string" then
      t=t:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
      local classes=t:match("^Classes: (.+)")
      if classes then x.classes=","..classes:upper():gsub("%s","").."," end
      local skill,rank=t:match("^Requires (.-) %((%d+)%)")
      if skill then x.skill,x.rank=skill,tonumber(rank) end
    end
  end
end
local function eligibility(x,rec)
  local class = rec.class
  if not class or (x.classes and not x.classes:find(","..class..",",1,true)) then return end
  if x.skill and ((rec.skills or {})[x.skill] or 0)<x.rank then return end
  local cap = armor[class]
  if not cap or not x.sub then return end
  local level = x.level
  if x.kind==4 then
    if x.sub==6 then
      if class~="WARRIOR" and class~="SHAMAN" and class~="PALADIN" then return end
    elseif x.sub>cap then return
    elseif cap>=3 and x.sub==cap then level=math.max(level,40) end
  elseif x.kind==2 then
    if not (" "..weapons[class].." "):find(" "..x.sub.." ",1,true) then return end
    if x.slot==17 and class~="WARRIOR" and class~="HUNTER" and class~="ROGUE" then return end
  else return end
  return level
end
local function unique(id)
  if C_Item and C_Item.GetItemUniqueness then
    local ok,k,n=pcall(C_Item.GetItemUniqueness,id)
    if ok and C.SafeNumber(k) and k>0 and C.SafeNumber(n) and n>0 then return k,n end
  end
end
local function equipped(rec)
  local out,categories={},{}
  for i,g in pairs(rec.gear) do
    local x=info(g.link or g.id)
    if not x then return end
    x.id,x.link=g.id,g.link or x.link
    x.category=unique(g.id)
    if x.category then categories[x.category]=(categories[x.category] or 0)+1 end
    out[i]=x
  end
  return out,categories
end
local function compare(x,gear,categories)
  local s=x.slot
  if s==11 or s==13 then
    if gear[s] and (not gear[s+1] or gear[s+1].ilvl<gear[s].ilvl) then s=s+1 end
  end
  if s==17 and gear[16] and gear[16].loc=="INVTYPE_2HWEAPON" then return end
  if s==16 and x.loc=="INVTYPE_2HWEAPON" and gear[17] then return end
  local old=gear[s]
  if old and old.ilvl>=x.ilvl then return end
  for _,g in pairs(gear) do if g.id==x.id then return end end
  if not x.checkedUnique then
    x.category,x.maxUnique=unique(x.id)
    x.checkedUnique=true
  end
  local k,n=x.category,x.maxUnique
  if k and (categories[k] or 0)-(old and old.category==k and 1 or 0)>=n then return end
  return s,old
end

-- Lazily warm item data in bounded batches. A cache miss never means an empty slot.
local items, waiting, running, scanned, missing = {},{},false,0,0
local function loadBatch()
  if C.InCombat() then running=false; return end
  for _=1,32 do
    local id=table.remove(waiting)
    if not id then break end
    local x=info(id)
    if not x then missing=missing+1
    elseif x.slot and x.ilvl>0 then x.id=id; restrictions(x); items[id]=x end
  end
  if #waiting>0 and C_Timer and C_Timer.After then C_Timer.After(0.12,loadBatch); return end
  running=false
  ns.Cache.Bump()
  if U.Pending then U.Pending() end
end
function U.Load(retry)
  if running or C.InCombat() or not (C_Item and C_Item.GetItemInfo) then return end
  if not retry and scanned==#M.recipes and #waiting==0 then return end
  if #waiting==0 or scanned~=#M.recipes then
    scanned,missing,waiting=#M.recipes,0,{}
    for id in pairs(M.byProduct) do
      if not items[id] and not M.IsHidden(id) and id>0 then
        local loc
        if C_Item.GetItemInfoInstant then
          local ok,_,_,_,v=pcall(C_Item.GetItemInfoInstant,id)
          if ok then loc=C.Safe(v) end
        end
        if not loc or slotOf(loc) then waiting[#waiting+1]=id end
      end
    end
  end
  running=true
  loadBatch()
end
local function materials(r,who,chars,cache)
  local mats,short,move={},0,false
  for _,g in ipairs(r.reagents) do
    local h=cache[g.id]
    if not h then
      h=ns.Inventory.Count(g.id)
      h.trade=transferable(info(g.id))
      cache[g.id]=h
    end
    local have,where,bagCount=0,{},0
    for _,v in ipairs(h.holders) do
      local rec=chars[v.key]
      if rec and (who and who.key==v.key or h.trade) then
        have=have+v.bags+v.bank
        where[#where+1]=("%s %d bags / %d bank"):format(v.name,v.bags,v.bank)
        if who and who.key==v.key then
          bagCount=v.bags
        end
      end
    end
    if bagCount<g.n then move=true end
    local need=math.max(0,g.n-have)
    short=short+need
    mats[#mats+1]={id=g.id,n=g.n,bags=bagCount,short=need,where=table.concat(where,", "),trade=h.trade}
  end
  return mats,short,move
end
-- Reuse the advisor's binding and faction checks even after an item stops being an upgrade.
function U.Requirements(r,key)
  local chars={}
  for _,ch in ipairs(ns.Alts.Characters()) do
    if ch.isMe or ch.mailable then chars[ch.key]=ch.rec end
  end
  if key and not chars[key] then return end
  return materials(r,key and {key=key},chars,{})
end
function U.Range() return math.min(10,math.max(0,tonumber(M.Settings().upgradeRange) or 5)) end
function U.SetHidden(key,id,hidden)
  local rec=M.DB().alts[key]
  if not rec or C.InCombat() then return end
  rec.hiddenUpgrades=rec.hiddenUpgrades or {}
  rec.hiddenUpgrades[id]=hidden or nil
end

function U.Knows(rec,r)
  return rec.learned and rec.learned[r.product] and
    (#M.byProduct[r.product]==1 or (rec.upgradeSpells and rec.upgradeSpells[r.spell])) or false
end
function U.Rows(key,ahead,knownOnly,hiddenOnly,planner)
  local out,chars,target,cache={},{},nil,{}
  if C.InCombat() then return out,"Paused in combat" end
  for _,ch in ipairs(ns.Alts.Characters()) do
    if ch.isMe or ch.mailable then
      chars[ch.key]=ch.rec
      if ch.key==(key or M.CharKey()) then target=ch end
    end
  end
  if not target then return out,"Select a character on your faction." end
  local rec=target.rec
  if not rec.gear or not rec.level or not armor[rec.class] then return out,"Log in on "..target.name.." to record equipment." end
  local gear,categories=equipped(rec)
  if not gear then return out,"Loading equipped items. Retry shortly." end
  local function add(r,x,level,s,old,who)
    local mats,short,move=materials(r,who,chars,cache)
    local source=not who and "Other player" or who.key==target.key and "Self" or "Alt"
    local crafter=who and who.name or "Find a "..r.prof.." crafter"
    local status=short>0 and ("Missing "..short..(short==1 and " material." or " materials."))
      or not who and "Find a crafter" or move and "Transfer materials" or "Ready in bags"
    local delta=x.ilvl-(old and old.ilvl or 0)
    out[#out+1]={kind="item",itemID=x.id,name=x.name,r=r,slot=labels[s],level=level,soon=level>rec.level,
      old=old,link=x.link,delta=delta,source=source,crafter=crafter,who=who and who.key,
      seen=who and chars[who.key].seen,short=short,mats=mats,move=move,
      line2=labels[s].." · "..crafter..(who and " · "..r.prof or ""),
      right1=(level>rec.level and "Lv "..level.." · " or "")..(old and "+"..delta.." ilvl" or "Empty slot"),
      right2=status,rank=(not who and 4 or short>0 and 3 or move and 2 or 1)}
  end
  for id,x in pairs(items) do
    local level=eligibility(x,rec)
    local hidden=rec.hiddenUpgrades and rec.hiddenUpgrades[id] or false
    if hidden==(hiddenOnly or false) and level and level<=rec.level+(tonumber(ahead) or U.Range()) then
      local s,old=compare(x,gear,categories)
      if s then
        for _,r in ipairs(M.byProduct[id] or {}) do
          if planner then
            local c=chars[planner.key]
            if c and r.prof==planner.prof and (planner.key==target.key or transferable(x)) then
              add(r,x,level,s,old,planner)
              out[#out].learned=U.Knows(c,r)
            end
          else
            local known=false
            for _,who in ipairs(ns.Alts.WhoCanCraft(r)) do
              local c=chars[who.key]
              if c and who.knows and (who.key==target.key or transferable(x))
                and (#M.byProduct[id]==1 or (c.upgradeSpells and c.upgradeSpells[r.spell])) then
                add(r,x,level,s,old,who)
                known=true
              end
            end
            if not known and not knownOnly and transferable(x) then add(r,x,level,s,old) end
          end
        end
      end
    end
  end
  table.sort(out,function(a,b)
    if a.soon~=b.soon then return b.soon end
    if a.soon and a.level~=b.level then return a.level<b.level end
    if a.rank~=b.rank then return a.rank<b.rank end
    if a.delta~=b.delta then return a.delta>b.delta end
    if a.itemID~=b.itemID then return a.itemID<b.itemID end
    return a.crafter<b.crafter
  end)
  local status=not (C_Item and C_Item.GetItemInfo) and "Item data unavailable" or running and ("Scanning · "..#waiting.." left") or missing>0 and (missing.." uncached · Retry") or "Scan complete"
  return out,status.." · Gear "..M.Ago(C.Now()-(rec.gearAt or 0)).." old"
end

local function stats(link)
  local data=link and read(C_Item and C_Item.GetItemStats,link)
  if type(data)~="table" then return end
  local t={}
  for k,v in pairs(data) do
    if type(k)=="string" and C.SafeNumber(v) then t[k]=v end
  end
  return t
end
local abbreviations={STRENGTH="Str",AGILITY="Agi",STAMINA="Sta",INTELLECT="Int",
  SPIRIT="Spi",ATTACK_POWER="AP",SPELL_POWER="SP",CRIT_RATING="Crit",HASTE_RATING="Haste",
  HIT_RATING="Hit",ARMOR="Armor",RESISTANCE0_NAME="Armor"}
function U.Diff(row,compact)
  local a,b=stats(row.link),{}
  if row.old then b=stats(row.old.link) end
  if not a or not b then return compact and "" or "Stat comparison unavailable" end
  local changes={}
  for k in pairs(b) do a[k]=a[k] or 0 end
  for k,v in pairs(a) do
    local n=v-(b[k] or 0)
    local key=k:gsub("^ITEM_MOD_",""):gsub("_SHORT$","")
    local label=(compact and abbreviations[key]) or _G[k] or key:gsub("_"," ")
    if n~=0 then changes[#changes+1]=("%+g %s"):format(n,label) end
  end
  table.sort(changes)
  if compact then return table.concat(changes,", ") end
  return #changes>0 and table.concat(changes,", ") or "No reported stat changes"
end
function U.Shop(e)
  local S=ns.Shopping
  local slotsNeeded=0
  for _,g in ipairs(e.mats) do
    if g.short>0 and not g.trade then return Core.Print("Check bound or unknown reagents on the crafter first.") end
    if not S.Has(g.id) then slotsNeeded=slotsNeeded+1 end
  end
  if S.Count()+slotsNeeded>S.MAX_ITEMS then return Core.Print("Make room in Shopping first.") end
  for _,g in ipairs(e.mats) do
    if g.trade then S.AddItem(g.id,g.n,e.name.." ("..e.crafter..")") end
  end
  ns.Nav.ShowTab("shopping")
end

-- One short message per level. Recipe and bag events notify only on a transition.
local pendingLevel,newRecipes,bagChange,queued,ready,tries=nil,{},false,false,nil,0
local function enabled() return M.Settings() and M.Settings().upgradeAlerts~=false end
function U.Learned(rec,id,rid)
  rec.upgradeSpells=rec.upgradeSpells or {}
  if not C.SafeNumber(rid) then return end
  if not rec.upgradeSpells[rid] and not rec.learned[id] and rec.upgradeScanned then newRecipes[id]=true end
  rec.upgradeSpells[rid]=true
  if not rec.upgradeScanned and C_Timer and C_Timer.After and not U.scanQueued then
    U.scanQueued=true
    C_Timer.After(0.1,function() rec.upgradeScanned=true; U.scanQueued=false end)
  end
end
local function notify(row,target,why)
  local rec=M.Char()
  if not rec.upgradeNotices or rec.noticeLevel~=rec.level then
    rec.upgradeNotices,rec.noticeLevel={},rec.level
  end
  local key=target.key.."/"..row.itemID.."/"..why
  if rec.upgradeNotices[key] then return end
  rec.upgradeNotices[key]=true
  Core.Print(("%s · %s for %s (%s) · %s · %s · /deb upgrades"):format(
    why,row.name,target.name,row.right1,row.who and (row.crafter.." can craft it ("..row.r.prof..")") or row.crafter,row.right2))
  return true
end
local function evaluate()
  if not enabled() or C.InCombat() or not M.Char().gear then return end
  local me=M.Char()
  if pendingLevel then me.level=pendingLevel end
  local rows,status=U.Rows(nil,0,not pendingLevel)
  if (missing>0 or status:find("^Loading")) and tries<3 and C_Timer and C_Timer.After then
    tries=tries+1
    C_Timer.After(1.5,function() U.Load(true) end)
    return
  end
  local roster=ns.Alts.Characters()
  local target=roster[1]
  if not target then return end
  if pendingLevel and me.lastUpgradeLevel==pendingLevel then pendingLevel=nil end
  local now,announced={},false
  for _,e in ipairs(rows) do
    local key=e.itemID.."/"..tostring(e.who)
    if e.who and e.short==0 then now[key]=true end
    if not announced and pendingLevel and e.level==pendingLevel then
      announced=notify(e,target,"Level "..pendingLevel)
    end
  end
  if not announced and next(newRecipes) then
    for _,ch in ipairs(roster) do
      if ch.isMe or ch.mailable then
        local list=ch.isMe and rows or U.Rows(ch.key,0,true)
        for _,e in ipairs(list) do
          if newRecipes[e.itemID] and e.who==M.CharKey() then
            announced=notify(e,ch,"Recipe discovered")
            if announced then break end
          end
        end
      end
      if announced then break end
    end
  end
  if not announced and bagChange and ready then
    for _,e in ipairs(rows) do
      local key=e.itemID.."/"..tostring(e.who)
      if now[key] and not ready[key] and notify(e,target,"Materials found") then break end
    end
  end
  if pendingLevel and announced then me.lastUpgradeLevel=pendingLevel end
  pendingLevel,newRecipes,bagChange,ready=nil,{},false,now
end
local function queue()
  if queued or C.InCombat() or not enabled() then return end
  queued=true
  local function run()
    queued=false
    if C.InCombat() or not enabled() then return end
    if running then return end
    if scanned~=#M.recipes or #waiting>0 then U.Load() else Core.SafeCall("gear advisor",evaluate) end
  end
  if C_Timer and C_Timer.After then C_Timer.After(1,run) else run() end
end
U.Pending=queue
local frame=CreateFrame("Frame")
for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_EQUIPMENT_CHANGED","PLAYER_LEVEL_UP","PLAYER_REGEN_ENABLED",
  "TRADE_SKILL_LIST_UPDATE","BAG_UPDATE_DELAYED","SKILL_LINES_CHANGED","BANKFRAME_OPENED"}) do frame:RegisterEvent(event) end
frame:SetScript("OnEvent",function(_,event,value)
  if not M.Char() or not GetInventoryItemID then return end
  if event=="PLAYER_LEVEL_UP" then
    pendingLevel=C.SafeNumber(value)
    if pendingLevel then M.Char().level=pendingLevel end
    tries=0
  elseif event=="BAG_UPDATE_DELAYED" or event=="BANKFRAME_OPENED" then bagChange=true
  elseif event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_EQUIPMENT_CHANGED" or event=="PLAYER_REGEN_ENABLED" then
    Core.SafeCall("equipment",U.Snapshot)
  end
  if event=="PLAYER_REGEN_ENABLED" and ns.Nav.CurrentTab()=="upgrades" then U.Load() end
  queue()
end)
function U.Command(arg)
  local s=M.Settings()
  if arg=="on" or arg=="off" then
    s.upgradeAlerts=arg=="on"
    pendingLevel,newRecipes,ready=nil,{},nil
    Core.Print("Crafting alerts "..arg)
    queue()
  elseif arg:match("^%d+$") and tonumber(arg)<=10 then
    s.upgradeRange=tonumber(arg)
    ns.Nav.ShowTab("upgrades")
  else Core.Print("/deb upgrades [on|off|0-10]") end
  return true
end

-- Shared client reads for the dungeon planner. Crafted upgrade policy stays independent.
U.Equipment={info=info, restrictions=restrictions, eligibility=eligibility, stats=stats,
  labels=labels, unique=unique, equipped=equipped}
