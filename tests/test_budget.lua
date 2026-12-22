package.path="./tests/?.lua;"..package.path
local T=require("mock_wow")
T.install()
tinsert=table.insert
UISpecialFrames={}
UnitClass=function() return "Mage","MAGE" end
UnitLevel=function() return 19 end
local ns=T.loadAddon(".","DwarfExplorersBible")
local M,B,S=ns.RM,ns.Budget,ns.Shopping
local me=M.Char()
local check=T.check
local prices={}
local original=M.Resolve
M.Resolve=function(id) return prices[id] or {} end
local function fresh(p) return {price=p,kind="ah",source="scan",ageSeconds=15} end
local e={slot="Feet",span=6}
local function pick() return B.Options(e,me,"Frost","Levelling") end
check(B.Cap()==2500,"default cap")
check(pick().cost==nil and B.Skip(e,pick()),"missing prices never free")
prices[10940]=fresh(100)
check(pick().cost==400 and not pick().scroll,"four dust")
me.bags[10940]=1
me.bank[10940]=1
check(pick().cost==200,"stock deducted")
prices[273478]={price=50,kind="ah",source="baseline",ageSeconds=3}
check(not pick().scroll,"no synthetic scroll")
prices[273478]=fresh(50)
prices[273478].ageSeconds=4*86400
check(not pick().scroll,"stale scroll")
prices[273478]=fresh(50)
check(pick().scroll and pick().cost==50,"cheaper scroll")
me.bags[273478]=1
prices[273478]=nil
check(pick().cost==0 and pick().scroll,"owned scroll")
me.bags[273478]=nil
C_TradeSkillUI={GetFilteredRecipeIDs=function() return {7863} end,
  GetRecipeInfo=function() return {learned=true} end,IsTradeSkillLinked=function() return true end}
M.ScanTradeSkill()
check(not pick().known,"linked window ignored")
C_TradeSkillUI.IsTradeSkillLinked=function() return false end
M.ScanTradeSkill()
check(pick().known,"direct enchant with no item output recorded")
check(B.Skip({span=3},pick()) and not B.Skip({span=4},pick()),"avoid short-lived enchants")
check(ns.Inventory.Tracked(273478) and ns.Inventory.Tracked(7001) and ns.Inventory.Tracked(271096),"inventory")
local function row(zone,slot,have,gain,n,seen,span)
  return {zone=zone,slot=slot,have=have,gain=gain,priority=gain,value=100+gain,
    span=span,source={n=n,seen=seen}}
end
local rows={
  row("B","Back",nil,90,100,2),row("A","Wrists",nil,80,20,6,2),
  row("A","Chest",nil,60,20,9),row("A","Head",nil,50,20,10),
  row("B","Feet",nil,45,20,9),row("B","Ring",nil,35,20,10),
  row("B","Ring",nil,30,20,10),row("A","Neck",nil,20,2,2),
  row("C","Head","Bank",4),row("B","Wrists",nil,3,20,9),
}
local result=B.Run(rows)
check(#result==2 and result[1].rows[1].have=="Bank","use bank first")
check(result[2].zone=="B" and result[2].n==2,"one run, independent slots only")
check(#B.Run(rows,"Back")==0,"skip rare")
check(#B.Run(rows,"Wrists")==0,"skip minor and short")
check(#B.Run(rows,"Neck")==0,"skip weak sample")
check(B.Run(rows,nil,"A")[2].n==1,"remove owned slot")
T.slash("/deb","budget 0")
check(M.ShownPane()=="dungeons" and B.Cap()==0 and B.Skip(e,pick()),"zero budget shortcut")
T.slash("/deb","budget 5")
check(not B.Skip(e,pick()) and B.Cap()==500,"silver cap")
T.slash("/deb","budget -4")
check(B.Cap()==500,"reject bad input")
B.Shop(pick())
B.Shop(pick())
check(S.Count()==1 and S.Row(10940).need==4 and S.Row(10940).short==2,"shopping without duplication")
prices[273478]=fresh(50)
B.Shop(pick())
check(S.Has(273478) and S.Row(273478).need==1,"scroll shopping")
M.Resolve=original
check(#ns.Core.errors==0,"no trapped errors")
T.done("Budget levelling")
