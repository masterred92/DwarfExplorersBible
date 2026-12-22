package.path="./tests/?.lua;"..package.path
local T=require("mock_wow")
T.install()
local equip={[5]=100,[11]=101,[12]=102}
GetInventoryItemID=function(_,i) return equip[i] end
GetInventoryItemLink=function(_,i) return equip[i] end
UnitClass=function() return "Mage","MAGE" end
UnitLevel=function() return 19 end
local ns=T.loadAddon(".","DwarfExplorersBible")
local M,U=ns.RM,ns.Upgrades
local me=M.Char()
local alt={name="Silk",realm=me.realm,faction=me.faction,learned={[1]=true,[2]=true,[5]=true},skills={Tailoring=70},bags={[50]=2}}
M.DB().alts["TestRealm-Horde-Silk"]=alt
M.DB().alts.enemy={name="Enemy",realm=me.realm,faction="Alliance",learned={[3]=true},bags={[50]=100}}
local function item(n,level,bind,loc,sub)
  return function() return "Gear"..n,n,2,n,level,"Armor","Cloth",1,"INVTYPE_"..(loc or "CHEST"),0,0,4,sub or 1,bind end
end
local items={
 [100]=item(12,1,2),[101]=item(25,1,2,"FINGER"),[102]=item(15,1,2,"FINGER"),
 item(24,20,2),item(25,20,1),item(26,20,2),item(40,23,2),item(28,20,2,"CHEST",4),
 item(18,20,2,"FINGER",0),item(33,26,2),item(20,20,nil),item(19,20,1),item(22,20,2),
 [50]=item(1,0,0,"NONE"),
}
C_Item={GetItemInfo=function(id) if items[id] then return items[id]() end end,
 GetItemStats=function(link) return {ITEM_MOD_INTELLECT_SHORT=link==100 and 12 or link} end}
C_TooltipInfo={GetHyperlink=function(link)
  if link==22 then return {lines={{leftText="Requires Engineering (100)"}}} end
end}
M.recipes,M.byProduct={},{}
for i=1,10 do
  local r={product=i,prof="Tailoring",reagents={{id=50,n=4}},min=1,max=1}
  M.recipes[i]=r;M.byProduct[i]={r}
end
me.learned[9]=true
T.fire("PLAYER_ENTERING_WORLD")
T.advance(2)
T.check(#U.Rows(nil,0)==0,"no prematurely eligible gear")
T.combat=true
T.fire("PLAYER_LEVEL_UP",20)
T.advance(3)
T.check(not me.lastUpgradeLevel,"combat defers")
T.combat=false
T.fire("PLAYER_REGEN_ENABLED")
T.advance(2)
T.check(me.lastUpgradeLevel==20 and T.prints[#T.prints]:find("Silk"),"level-up names alt")
local count=#T.prints
T.fire("PLAYER_LEVEL_UP",20)
T.advance(2)
T.check(count==#T.prints,"one notice per level")
local rows=U.Rows()
local by={}
for _,e in ipairs(rows) do by[e.itemID]=e end
T.check(#rows==5 and by[1].short==2 and by[1].source=="Alt","alt assessment excludes enemy stock")
T.check(by[3].source=="Other player" and by[9].source=="Self","outside crafter and self BoP")
T.check(not by[2] and not by[5] and not by[8] and not by[10],"BoP, class, unknown transfer and profession gates")
T.check(by[4].soon and not by[7],"default five-level preview")
T.check(by[6].delta==3,"weaker ring")
T.check(U.Diff(by[1]):find("+12",1,true),"stat gain")
me.bags[50]=2
T.check(U.Rows()[1].short==0,"pool same-faction materials")
alt.bags[50]=4
T.check(U.Rows()[1].rank==1,"crafter bags ready")
local copy=DEB_API.GetCraftableUpgrades()
copy[1].r.prof="Changed"
T.check(M.recipes[1].prof=="Tailoring","public copy isolated")
T.check(#U.Rows("TestRealm-Horde-Silk")==0,"no invented equipment for unvisited alt")
alt.gear,alt.class,alt.level={},me.class,20
local found=false
for _,e in ipairs(U.Rows("TestRealm-Horde-Silk")) do if e.itemID==2 and e.source=="Self" then found=true end end
T.check(found,"alt can make its own BoP")
local before=#T.prints
T.fire("BAG_UPDATE_DELAYED")
T.advance(0.6)
me.bags[50]=2
T.advance(1)
T.check(#T.prints==before+1 and T.prints[#T.prints]:find("Materials found"),"materials become available")
T.fire("BAG_UPDATE_DELAYED")
T.advance(2)
T.check(#T.prints==before+1,"no repeated materials notice")
U.Command("off")
T.fire("PLAYER_LEVEL_UP",23)
T.advance(2)
T.check(me.lastUpgradeLevel==20,"alerts can be muted")
U.Command("on")
T.advance(2)
T.check(me.lastUpgradeLevel==20,"muted levels are not replayed")
local old=me.gear
T.combat=true
U.Snapshot()
T.check(me.gear==old,"combat preserves snapshot")
T.combat=false
C_Item.GetItemInfo=function() return nil end
T.check(#U.Rows()==0,"uncached worn gear is never an empty slot")
ns.Nav.ShowTab=function(tab) T.check(tab=="shopping","opens shopping") end
U.Shop(by[1])
T.check(ns.Shopping.Row(50).need==4,"shopping tracks full requirement")
T.check(#ns.Core.errors==0,"no trapped errors")
T.done("Crafting Advisor")
