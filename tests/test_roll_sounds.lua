package.path="./tests/?.lua;"..package.path
local T=require("mock_wow")
T.install()
local ns=T.loadAddon(".","DwarfExplorersBible")
local me={roll=88,state=0,isSelf=true}
local other={roll=88,state=0,isSelf=false}
local drop={currentLeader=other,isTied=true,rollInfos={me,other},startTime=1}
C_LootHistory={GetSortedInfoForDrop=function(encounter,key)
  if encounter==100 and key then return drop end
end}
local function event(key) T.fire("LOOT_HISTORY_UPDATE_DROP",100,key) end
event(1)
T.check(#T.sounds==0,"no provisional result")
drop.winner=me
event(1)
event(1)
T.check(#T.sounds==1 and T.sounds[1][1]:find("oh-no-no-no-no-laugh.mp3",1,true),"win once")
drop.winner=other
drop.isTied=false
event(2)
event(2)
T.check(#T.sounds==2 and T.sounds[2][1]:find("original-fah.mp3",1,true),"loss once after tie resolved")
other.state=3
event(3)
T.check(#T.sounds==2,"different priorities")
other.state=0
drop.winner={roll=99,state=0,isSelf=false}
event(4)
T.check(#T.sounds==2,"lower equal rolls")
drop.winner=other
me.isSelf=false
event(5)
T.check(#T.sounds==2,"spectator")
me.isSelf=true
me.roll=T.secret
event(6)
T.check(#T.sounds==2,"restricted roll ignored")
me.roll=88
SlashCmdList.KENNYDWARFEXPLORERSBIBLE("tiesound off")
event(7)
SlashCmdList.KENNYDWARFEXPLORERSBIBLE("tiesound on")
event(7)
T.check(#T.sounds==2,"muted ties do not replay")
me.state,other.state=3,3
drop.startTime=10
event(1)
T.check(#T.sounds==3,"new Greed tie with reused loot key")
drop.winner=me
event(8)
T.check(#T.sounds==4 and T.sounds[4][1]:find("laugh",1,true),"top Greed tie win")
me.state,other.state=2,2
event(9)
T.check(#T.sounds==4,"Transmog never qualifies")
for _,state in ipairs({0,3}) do
  me.state,other.state=state,state
  drop.rollInfos={me,other,{roll=99,state=state,isSelf=false}}
  drop.winner=other
  event(10+state)
  drop.winner=me
  event(20+state)
  T.check(#T.sounds==4,"higher same-tier roll suppresses stale tie result "..state)
end
drop.rollInfos={me,other,{roll=99,state=3,isSelf=false}}
me.state,other.state=0,0
event(30)
T.check(#T.sounds==5,"a higher Greed roll does not beat tied Need winners")
T.check(#ns.Core.errors==0,"no trapped errors")
T.done("Tied loot sounds")
