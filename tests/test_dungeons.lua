package.path="./tests/?.lua;"..package.path
local T=require("mock_wow")
T.install()
tinsert=table.insert
UISpecialFrames={}
UnitClass=function() return "Mage","MAGE" end
UnitLevel=function() return 19 end
GetInventoryItemID=function(_,i) if i==5 then return 999 end end
GetInventoryItemLink=GetInventoryItemID
local ns=T.loadAddon(".","DwarfExplorersBible")
local M,P=ns.RM,ns.Dungeons
local n=0
local function ok(v,label) assert(v,label); n=n+1 end
local zones,bosses,ids=0,0,{}
for _,z in pairs(ns.DungeonData) do
  zones=zones+1
  for cid,row in pairs(z) do
    if type(cid)=="number" then
      if #row>2 then bosses=bosses+1 end
      for j=3,#row,2 do
        assert(row[j+1]>0 and row[j+1]<=row[2])
        ids[row[j]]=true
      end
    end
  end
end
local count=0
for _ in pairs(ids) do count=count+1 end
ok(zones>=23 and bosses>150 and count>400 and ids[271096],"Forever coverage")
local function item(id,level,stats)
  return {id=id,name="Sample"..id,slot=5,kind=4,sub=1,level=level,stats=stats,link=id,loc="INVTYPE_CHEST"}
end
local items={
  item(1,15,{ITEM_MOD_INTELLECT_SHORT=10}),
  item(2,24,{ITEM_MOD_INTELLECT_SHORT=12}),
  item(3,18,{ITEM_MOD_STAMINA_SHORT=10}),
  item(4,19,{}),
  item(5,19,{ITEM_MOD_INTELLECT_SHORT=40}),
  item(6,19,{ITEM_MOD_INTELLECT_SHORT=45}),
}
items[5].sub=4
items[6].classes=",ROGUE,"
local sources={}
for i=1,6 do sources[i]={A={entry=10,boss="Boss"}} end
sources[2]={B={entry=26,boss="Next"}}
local mage={class="MAGE"}
local function plan(mode) return P.Plan(mage,"Frost",mode,19,items,sources) end
local rows=plan("Levelling")
ok(#rows==3 and rows[1].itemID==1,"level, class and armor")
ok(rows[1].span==7 and rows[1].nextItem.zone=="B","replacement respects entry")
ok(not rows[3].gain and not rows[3].span,"unknown effects")
ok(plan("PvP")[1].itemID==3 and plan("PvE")[1].itemID==1,"survival vs caster")
local g=P.Groups(rows,"Upgrades",nil,{})[1]
ok(#g.rows==2 and g.n==1 and g.points==rows[1].priority,"no double counting")
ok(#P.Groups(rows,"Top slots",nil,{})[1].rows==1,"top per slot")
ok(#P.Groups(rows,"Pinned",nil,{[4]=true})[1].rows==1,"pin effects")
ok(#P.Groups(rows,"All","Head",{})==0,"slot filter")
mage.bank={[1]=1}
ok(P.Groups(plan("PvE"),"Owned",nil,{})[1].rows[1].have=="Bank","bank")
for _,class in ipairs(P.classes) do
  for _,spec in ipairs(P.profiles[class]) do
    for _,level in ipairs({19,29,39,49,59,60}) do
      for _,mode in ipairs({"PvP","PvE","Levelling"}) do
        local r=P.Plan({class=class},spec,mode,level,items,sources)
        ok(#r>=3 and r[1].priority>0,class..spec..mode..level)
      end
    end
  end
end
local warrior={class="WARRIOR"}
ok(#P.Plan(warrior,"Arms","PvE",39,items,sources)==4,"plate locked")
ok(#P.Plan(warrior,"Arms","PvE",40,items,sources)==5,"plate unlocked")
C_Item={
  GetItemInfoInstant=function(id) return id,nil,nil,"INVTYPE_CHEST",nil,(id==999 or id==7001 or id==999991) and 4 or 7,1 end,
  GetItemInfo=function(id) return "Gear"..id,id,3,20,18,"Armor","Cloth",1,"INVTYPE_CHEST",0,0,4,1,1 end,
  GetItemStats=function(id) return {ITEM_MOD_INTELLECT_SHORT=id==999 and 5 or 15} end,
}
ns.Upgrades.Snapshot()
T.slash("/deb","twink 19")
T.advance(3)
ok(ns.Nav.CurrentTab()=="dungeons" and M.ShownPane()=="dungeons","tab")
local me=M.Char()
local list=P.Plan(me,"Frost","PvE",19)
ok(#list==1 and list[1].itemID==7001 and math.abs(list[1].gain-13)<.001,"equipped delta")
local guid="Creature-0-1-2-3-646-123"
IsInInstance=function() return false,"none" end
P.Observe({[999991]=guid})
ok(not M.Settings().dungeonFinds,"world ignored")
IsInInstance=function() return true,"party" end
GetNumLootItems=function() return 1 end
GetLootSlotInfo=function() return 1,"New equipment",1 end
GetLootSlotType=function() return 1 end
GetLootSlotLink=function() return "item:999991" end
GetLootSourceInfo=function() return guid,1,"Creature-0-1-2-3-639-ABC",1 end
ns.Drops.OnLootOpened(false)
ok(not M.Settings().dungeonFinds,"ambiguous sources ignored")
GetLootSourceInfo=function() return guid,1 end
ns.Loot.Ready()
GetNumLootItems=function() return 0 end
ns.Drops.OnLootOpened(false)
ns.Loot.Closed()
P.Load()
T.advance(3)
list=P.Plan(me,"Frost","PvE",19)
ok(#list==2 and M.Settings().dungeonFinds[999991].zone=="The Deadmines","new item")
ok(not (M.DB().drops[646] or {})[999991],"private")
local clicked=false
for _,f in ipairs(T.frames) do
  local e=rawget(f,"entry")
  if e and e.itemID==7001 then
    f.scripts.OnClick(f)
    ok(M.Settings().dungeonPins[M.CharKey()][7001],"pinned")
    f.scripts.OnClick(f)
    ok(not M.Settings().dungeonPins[M.CharKey()][7001],"unpinned")
    clicked=true
    break
  end
end
ok(clicked,"visible loot row")
ok(P.Enchant("Chest","Frost","PvP")==273559 and P.Enchant("Chest","Frost","PvE")==273558,"enchants")
ok(P.Enchant("Main hand","Cat","PvE")==nil,"feral weapon")
local weapon={slot=16,kind=2,stats={}}
ok(not P.Score(weapon,"Arms","PvE"),"unknown weapon damage")
weapon.dps=10
ok(P.Score(weapon,"Arms","PvE")==50 and P.Score(weapon,"Cat","PvE")==0,"weapon damage")
local oldStats=C_Item.GetItemStats
C_Item.GetItemStats=function() return {} end
ok(not P.Plan(me,"Frost","PvE",19)[1].gain,"unknown baseline")
C_Item.GetItemStats=oldStats
local oldInfo=C_Item.GetItemInfo
C_Item.GetItemInfo=function() return nil end
ok(#P.Plan(me,"Frost","PvE",19)==0,"missing gear is not empty")
C_Item.GetItemInfo=oldInfo
ok(#ns.Core.errors==0,"no trapped errors")
io.write(("Dungeons: %d passed, %d zones, %d NPCs with samples, %d distinct raw IDs\n"):format(n,zones,bosses,count))
