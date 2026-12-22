package.path="./tests/?.lua;"..package.path
local T=require("mock_wow")
T.install()
GameTooltip=T.frameObj("GameTooltip")
UISpecialFrames,tinsert={},table.insert
GetRealZoneText=function() return "Dun Morogh" end
local ns=T.loadAddon(".","DwarfExplorersBible")
local M,U,P=ns.RM,ns.Upgrades,ns.Tracker
local me=M.Char()
local key="TestRealm-Horde-Rogue"
local alt={name="Rogue",realm=me.realm,faction=me.faction,class="ROGUE",level=10,gear={},
  skills={Leatherworking=150},skillsMax={Leatherworking=150},learned={[80002]=true},bags={},bank={[81001]=1}}
M.DB().alts[key]=alt
me.level,me.class,me.gear,me.bags=25,"HUNTER",{},{[81001]=3}
M.DB().alts.enemy={name="Enemy",realm=me.realm,faction="Alliance",bags={[81001]=90}}
C_Item={GetItemNameByID=function(id) return "Item "..id end,GetItemInfo=function(id)
  return "Item "..id,id,2,32,id==80003 and 17 or 24,"Armor","Leather",1,id<81000 and "INVTYPE_HAND" or "",0,0,4,2,(id==80002 or id==81004) and 1 or 2
end}
M.recipes,M.byProduct,M.byReagent={},{},{}
for i=1,3 do
  local r={product=80000+i,spell=90000+i,prof="Leatherworking",skill=160,grey=190,
    reagents={{id=81001,n=6},{id=81002,n=3},{id=81003,n=1}}}
  M.recipes[i]=r
  M.byProduct[r.product]={r}
  for _,g in ipairs(r.reagents) do M.byReagent[g.id]={r} end
end
ns.Cache.Bump()
ns.Vendors.Record({{id=81002,unit=10,avail=-1}},"Thread Vendor","Dun Morogh","")
ns.Where.Note(81001,"skin","Dun Morogh")
ns.Prices.live={[81001]={p=40,t=T.now},[81002]={p=20,t=T.now}}
ns.Prices.ahOpen=true
local function find(fn)
  for _,f in ipairs(T.frames) do if fn(f) then return f end end
end
local function entry(id)
  return find(function(b) return rawget(b,"entry") and b.entry.itemID==id and b.entry.makerKey end)
end
local function button(label)
  return find(function(b) return rawget(b,"text_")==label and b.scripts.OnClick end)
end
local function click(b) b.scripts.OnClick(b,"LeftButton") end
SlashCmdList.KENNYDWARFEXPLORERSBIBLE("needs")
T.check(ns.Nav.CurrentTab()=="needs" and M.ShownPane()=="needs","Alt Needs opens")
T.check(entry(80001) and not entry(80001).entry.learned,"plan an unlearned upgrade")
T.check(not entry(80002),"no cross-character BoP")
T.check(#U.Rows(nil,0,true)==0,"plans do not trigger known-craft alerts")
click(entry(80001))
T.check(P.Matches(M.recipes[1],key,M.CharKey()),"target and crafter saved separately")
local panel=assert(find(function(b) return rawget(b,"progress") and rawget(b,"fold") end))
M.Frame():Hide()
T.check(panel:IsShown(),"checklist independent of main window")
local data=P.Snapshot()
T.check(data.rows[1].short==2 and data.rows[1].where:find("Rogue"),"hunter bags and rogue bank")
T.check(data.rows[1].farm:find("Dun Morogh") and data.rows[1].cost==80,"skinning and live AH estimate")
T.check(data.rows[2].vendor:find("Thread Vendor") and data.rows[2].cost==30,"cheaper vendor")
T.check(data.total==110 and data.unknown==1 and data.summary:find("unpriced"),"partial totals")
ns.Prices.live[81002].p=5
T.check(P.Snapshot().total==95,"cheaper AH overrides vendor")
me.bags[81001]=5
ns.Cache.Bump()
panel.scripts.OnUpdate(panel,1)
T.check(panel.rows[1].count:GetText()=="6/6" and panel.rows[1].action:GetText()=="Collect or transfer","live progress")
click(panel.fold)
T.check(not panel.rows[1]:IsShown(),"fold")
SlashCmdList.KENNYDWARFEXPLORERSBIBLE("needs off")
T.check(P.Goal().paused and not panel:IsShown(),"pause keeps goal")
T.fire("PLAYER_ENTERING_WORLD")
T.check(not panel:IsShown(),"pause survives world entry")
SlashCmdList.KENNYDWARFEXPLORERSBIBLE("track")
T.check(panel:IsShown() and panel.rows[1]:IsShown(),"restore")
T.combat=true
T.check(P.Snapshot()==nil,"no scans in combat")
T.combat=false
T.faction="Alliance"
T.check(P.Goal()==nil,"goal isolated by faction")
T.faction="Horde"
ns.Nav.ShowTab("needs")
click(button("For Kenny >"))
for _=1,7 do click(button("+"..(_-1).." lv")) end
T.check(entry(80003) and entry(80003).entry.forKey==key,"rogue level 17 preview")
click(button("Gear"))
T.check(entry(80002) and entry(80002).entry.chance==1 and not entry(80001),"skill-ups use learned recipes only")
click(entry(80002))
T.check(P.Matches(M.recipes[2],key,key),"skill-up materials target crafter")
M.recipes[2].reagents[1].n=99
T.check(P.Snapshot()==nil,"changed recipe cannot silently substitute")
me.bags[81004]=20
M.recipes[3].reagents={{id=81004,n=2}}
P.Pin(M.recipes[3],key,key)
T.check(P.Snapshot().rows[1].short==2 and P.Snapshot().unknown==1,"bound reagents stay on their owner")
P.Command("stop")
T.check(not P.Goal() and not panel:IsShown(),"stop clears goal")
T.check(#ns.Core.errors==0,"no trapped errors")
T.done("Craft tracking")
