package.path="./tests/?.lua;"..package.path
local T=require("mock_wow")
T.install()
local ns=T.loadAddon(".","DwarfExplorersBible")
local M=ns.RM
local me=M.Char()
local function add(name,faction,skill)
  local rec={name=name,realm=me.realm,faction=faction,skills={Leatherworking=skill},learned={}}
  M.DB().alts[name]=rec
  ns.Cache.Bump()
  return rec
end
local rogue=add("Rogue",me.faction,150)
add("Enemy","Alliance",300)
local lower=add("Novice",me.faction,10)
local id,bind=2406,2
local function link() return "|Hitem:"..id..":0|h[Pattern]|h" end
GetNumLootItems=function() return 2 end
GetLootSlotLink=link
C_Item={GetItemInfo=function() return "Pattern",link(),2,1,1,"Recipe","Leatherworking",1,"",0,0,9,1,bind end}
local function received(guid)
  T.fire("CHAT_MSG_LOOT",link(),nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,guid or UnitGUID("player"))
end
received()
T.check(#T.sounds==0,"no receipt alone")
T.fire("LOOT_READY")
received("Other")
T.check(#T.sounds==0,"other player and loot preview silent")
received()
T.check(#T.sounds==1 and T.sounds[1][1]=="Interface\\AddOns\\DwarfExplorersBible\\media\\nioce.mp3","uses supplied sound")
T.check(T.prints[#T.prints]:find("Rogue") and not T.prints[#T.prints]:find("Enemy") and not T.prints[#T.prints]:find("Novice"),"eligible alt only")
received()
T.fire("LOOT_CLOSED")
T.fire("LOOT_READY")
received()
T.advance(8)
T.fire("LOOT_READY")
received()
T.check(#T.sounds==1,"stack, repeat and separate corpses play once")
rogue.learned[2307]=true
lower.skills.Leatherworking=65
lower.upgradeSpells={[2158]=true}
T.fire("LOOT_READY")
received()
T.check(#T.sounds==1,"known recipes silent")
id,bind=2407,1
T.fire("LOOT_READY")
received()
T.check(#T.sounds==1,"BoP cannot go to alt")
me.skills.Leatherworking=150
T.combat=true
T.fire("LOOT_READY")
received()
T.check(#T.sounds==1,"combat defers")
T.combat=false
T.fire("PLAYER_REGEN_ENABLED")
T.check(#T.sounds==2,"self may learn BoP")
id=2409
SlashCmdList.KENNYDWARFEXPLORERSBIBLE("recipesound off")
T.fire("LOOT_READY")
received()
T.check(#T.sounds==2,"mute")
SlashCmdList.KENNYDWARFEXPLORERSBIBLE("recipesound on")
bind=nil
T.fire("LOOT_READY")
received()
bind=2
T.advance(1)
T.check(#T.sounds==3 and me.recipeDiscoveries[2169] and rogue.recipeDiscoveries[2169],"late binding check, one sound for two learners")
T.check(#ns.Core.errors==0,"no trapped errors")
T.done("Recipe discovery")
