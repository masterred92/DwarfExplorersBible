-- Direct enchant spell IDs and materials from the Forever spell pages.
-- Scroll IDs are lookup keys only. A database entry alone is not an offer.
local _,ns=...
local P,M,C=ns.Dungeons,ns.RM,ns.Compat
local B={tracked={},spells={}}
ns.Budget=B
local recipes={}
local function add(scroll,spell,name,...)
  local mats={}
  for i=1,select("#",...),2 do
    local id,n=select(i,...)
    mats[#mats+1]={id=id,n=n}
    B.tracked[id]=true
  end
  recipes[scroll]={id=scroll,spell=spell,name=name,mats=mats}
  B.spells[spell]=true
  B.tracked[scroll]=true
end
add(273459,7420,"Inferior Stamina",10940,1)
add(273462,7443,"Minor Intellect",10938,1)
add(273497,13626,"Minor Stats",10998,1,11083,1,11084,1)
add(273464,7457,"Minor Stamina",10940,2)
add(273471,7782,"Minor Strength",10940,3)
add(273470,7779,"Minor Agility",10940,1,10938,2)
add(273478,7863,"Minor Stamina",10940,4)
add(273479,7867,"Minor Agility",10940,3,10998,1)
add(273468,7771,"Minor Protection",10940,2)
add(273482,13419,"Minor Agility",10998,1)
add(273520,13815,"Agility",11137,1)
add(273529,13887,"Strength",11174,1,11137,2)
add(273473,7788,"Minor Striking",10940,1,10938,1,10978,1)
add(273465,7745,"Minor Impact",10940,1,10978,1)
add(273480,13378,"Minor Stamina",10998,1,10940,1)
add(273498,13631,"Lesser Stamina",11134,1)
add(273530,13890,"Minor Speed",11177,1,7909,1,11174,1)
add(273558,20025,"Greater Stats",14344,4,16204,15,16203,10)
add(273559,20026,"Major Stamina",16204,6,14343,1)
add(273545,20008,"Greater Intellect",16202,2)
add(273548,20011,"Superior Stamina",16204,15)
add(273549,20012,"Greater Agility",16202,2,16204,2)
add(273550,20013,"Greater Strength",16203,4,16204,4)
add(273551,20014,"Greater Resistance",16202,1,7077,1,7075,1,7079,1,7081,1,7972,1)
add(273566,20034,"Crusader",14344,4,12811,2)
add(273570,22749,"Spell Power",14344,4,16203,12,7078,4,7080,4,7082,4,13926,2)
add(273571,22750,"Healing Power",14344,4,16203,8,12803,6,7080,6,12811,1)

function B.Record(rec,spell)
  if B.spells[spell] then
    rec.directEnchants=rec.directEnchants or {}
    rec.directEnchants[spell]=true
  end
end

local function choices(e,spec,mode)
  local high=P.Enchant(e.slot,spec,mode)
  local agile=P.Enchant("Hands",spec,mode)==273549
  local ids={}
  if e.slot=="Chest" then
    ids={273459,273497}
    if P.Enchant("Wrists",spec,"PvE")==273545 then table.insert(ids,1,273462) end
  elseif e.slot=="Wrists" then
    ids={273464}
    if agile then ids[2]=273470 elseif P.Enchant("Hands",spec,mode)==273550 then ids[2]=273471 end
  elseif e.slot=="Feet" then
    ids={273478}
    if agile then ids[2]=273479 end
  elseif e.slot=="Back" then
    ids={273468}
    if agile then ids[2]=273482 end
  elseif e.slot=="Hands" then
    if high==273550 then ids={273529} elseif high==273549 then ids={273520} end
  elseif e.loc=="INVTYPE_SHIELD" then ids={273480,273498}
  elseif e.slot=="Main hand" and high==273566 then
    ids={273473}
    if e.loc=="INVTYPE_2HWEAPON" then table.insert(ids,1,273465) end
  end
  if high then ids[#ids+1]=high end
  return ids,high
end
local function stock(rec,id)
  return ((rec.bags or {})[id] or 0)+((rec.bank or {})[id] or 0)
end
local function price(id,scroll)
  local r=M.Resolve(id,"buy")
  if r.label and r.label:find("legacy market",1,true) then return end
  local f=ns.Prices.Freshness(r)
  if r.price and r.price>0 and not r.capped and
    ((r.kind=="ah" and f=="fresh") or (not scroll and f=="vendor")) then return r.price end
end
local function quote(rec,r)
  local total,parts,unknown,missing=0,{},false,0
  for _,g in ipairs(r.mats) do
    local n=math.max(0,g.n-stock(rec,g.id))
    parts[#parts+1]=g.n.."x "..M.Name(g.id)
    if n>0 then
      local p=price(g.id)
      if p then total=total+n*p else unknown=true end
      missing=missing+1
    end
  end
  local known=rec.directEnchants and rec.directEnchants[r.spell]
  local q={recipe=r,known=known,parts=table.concat(parts,", "),missing=missing}
  if not unknown then q.cost=total end
  local have=stock(rec,r.id)>0
  local scroll=have and 0 or price(r.id,true)
  q.scrollPrice=scroll
  if scroll and (have or not q.cost or scroll<q.cost or (scroll==q.cost and not known)) then
    q.scroll=true
    q.cost=scroll
    q.missing=have and 0 or 1
  end
  return q
end
local function easier(a,b)
  if not b then return true end
  if a.cost~=b.cost then
    if a.cost==nil then return false end
    return b.cost==nil or a.cost<b.cost
  end
  local ownA,ownB=a.scroll or a.known or false,b.scroll or b.known or false
  if ownA~=ownB then return ownA end
  return a.missing<b.missing
end
function B.Options(e,rec,spec,mode)
  local ids,high=choices(e,spec,mode)
  local best,target
  for _,id in ipairs(ids) do
    local q=quote(rec,recipes[id])
    if id==high then target=q end
    if easier(q,best) then best=q end
  end
  return best,target
end
function B.Cap() return (M.Settings().budgetSilver or 25)*100 end
function B.Skip(e,q)
  if not q then return "No enchant pick" end
  if e.span and e.span<4 then return "Save gold · short use" end
  if not q.cost then return "Save gold · unpriced" end
  if q.cost>B.Cap() then return "Save gold · over cap" end
end
function B.Describe(q)
  if q.scroll then return q.recipe.name.." · "..(q.cost==0 and "scroll owned" or "scroll ~"..C.Money(q.cost)) end
  local cost=q.cost==0 and "mats owned" or (q.cost and "mats ~"..C.Money(q.cost) or "mats unpriced")
  return q.recipe.name.." · "..cost..(q.known and " · learned" or " · find enchanter")
end
-- Use Shopping only for the active character, whose stock its counters subtract.
function B.Shop(q)
  if not q or not q.cost or q.cost<=0 or q.cost>B.Cap() or C.InCombat() then return end
  local S=ns.Shopping
  local list=q.scroll and {{id=q.recipe.id,n=1}} or q.recipe.mats
  local pending,extra={},0
  for _,g in ipairs(list) do
    if stock(M.Char(),g.id)<g.n then
      local row=S.Has(g.id) and S.Row(g.id)
      if not row then extra=extra+1 end
      pending[#pending+1]={id=g.id,n=g.n-(row and row.need or 0)}
    end
  end
  if S.Count()+extra>S.MAX_ITEMS then ns.Core.Print("Shopping is full."); return end
  for _,g in ipairs(pending) do
    if g.n>0 then S.AddItem(g.id,g.n,q.recipe.name) end
    S.SetDone(g.id,false)
  end
  ns.Nav.ShowTab("shopping")
end

-- One ready upgrade per slot, then one run with the most worthwhile remaining slots.
function B.Run(rows,slot,zone)
  local ready={zone="Already in bags or bank",rows={},n=0}
  local owned,groups={},{}
  for _,e in ipairs(rows) do
    if (not slot or slot==e.slot) and e.gain and e.gain>0 and e.have and e.have~="Equipped" then
      if not owned[e.slot] or e.gain>owned[e.slot].gain then owned[e.slot]=e end
    end
  end
  local best
  for _,e in ipairs(rows) do
    local s=e.source
    if owned[e.slot]==e then
      ready.rows[#ready.rows+1]=e
      ready.n=ready.n+1
    elseif (not zone or zone==e.zone) and (not slot or slot==e.slot) and not owned[e.slot]
      and not e.have and e.gain and e.gain>0 and e.gain>=.1*(e.value-e.gain)
      and (not e.span or e.span>=4) and (s.quest or (s.n and s.n>=5 and s.seen/s.n>=.1)) then
      local g=groups[e.zone] or {zone=e.zone,rows={},slots={},n=0,points=0}
      groups[e.zone]=g
      if not g.slots[e.slot] then
        g.slots[e.slot]=true
        g.n=g.n+1
        g.points=g.points+e.priority
        g.rows[#g.rows+1]=e
        if not best or g.n>best.n or (g.n==best.n and (g.points>best.points or
          (g.points==best.points and g.zone<best.zone))) then best=g end
      end
    end
  end
  local result={}
  if ready.n>0 then result[1]=ready end
  if best then result[#result+1]=best end
  return result
end
