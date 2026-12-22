package.path="./tests/?.lua;"..package.path
local T=require("mock_wow")
T.install()
tinsert=table.insert
UISpecialFrames={}
GameTooltip=T.frameObj()
UnitClass=function() return "Mage","MAGE" end
UnitLevel=function() return 19 end
Minimap=T.frameObj()
Minimap.GetWidth=function() return 140 end
Minimap.GetHeight=Minimap.GetWidth
Minimap.GetFrameLevel=function() return 3 end
Minimap.GetCenter=function() return 120,120 end
Minimap.GetEffectiveScale=function() return 2 end
GetCursorPosition=function() return 240,440 end
local opened
Settings.OpenToCategory=function(id) opened=id end
local ns=T.loadAddon(".","DwarfExplorersBible")
local O,M=ns.Options,ns.RM
local s=M.Settings()
local check=T.check
T.fire("PLAYER_LOGIN")
local b=O.button
check(b and b.shown,"minimap default visible")
check(T.settingsCategory==O.category and O.category~=nil,"category")
b.scripts.OnClick(b,"RightButton")
check(opened==O.category:GetID(),"right click")
opened=nil
T.slash("/deb","options")
check(opened==O.category:GetID(),"slash settings")
b.scripts.OnDragStart(b)
b.scripts.OnUpdate(b)
b.scripts.OnDragStop(b)
check(s.mapX==0 and s.mapY==1 and not b.scripts.OnUpdate,"scaled drag")
T.slash("/deb","minimap off")
check(s.showMinimap==false and not b.shown,"hide")
local show=O.checks.showMinimap
show:SetChecked(true)
show.scripts.OnClick(show)
check(b.shown,"show via panel")
local sound=O.checks.recipeSound
sound:SetChecked(false)
sound.scripts.OnClick(sound)
check(not s.recipeSound,"sound off")
T.combat=true
sound:SetChecked(true)
sound.scripts.OnClick(sound)
check(not s.recipeSound and not sound:GetChecked(),"combat guard")
T.combat=false
b.scripts.OnClick(b,"LeftButton")
check(M.Frame():IsShown(),"guide")
UIParent.GetCenter=function() return 500,300 end
M.Frame().GetCenter=function() return 560,377 end
M.Frame().scripts.OnDragStop(M.Frame())
check(s.guidePosition.x==60 and s.guidePosition.y==77,"save position")
IsShiftKeyDown=function() return true end
b.scripts.OnClick(b,"LeftButton")
IsShiftKeyDown=function() return false end
check(M.ShownPane()=="dungeons","budget shortcut")
local function click(text)
  for _,f in ipairs(T.frames) do
    if rawget(f,"text_")==text and f.shown and f.scripts.OnClick then
      f.scripts.OnClick(f,"LeftButton")
      return true
    end
  end
end
check(click("Frost") and s.dungeonProfiles[M.CharKey()]=="Fire","remember build")
check(click("All dungeons") and click("The Deadmines"),"direct dungeon selection")
check(click("All slots") and click("Head"),"slot picker")
check(click("Kenny") and click("Preview · ROGUE"),"class picker")
check(click("Combat") and s.dungeonProfiles.ROGUE=="Assassination","preview build")
T.slash("/deb","budget")
check(s.dungeonProfiles[M.CharKey()]=="Fire","restore player")
T.slash("/deb","resetui")
check(not s.guidePosition and not s.mapX and b.shown and not s.recipeSound,"reset only layout")
T.fire("PLAYER_REGEN_ENABLED")
check(b==O.button and T.settingsCategory==O.category,"single launcher")
check(#ns.Core.errors==0,"no trapped errors")
T.done("Minimap, options and planner shortcuts")
