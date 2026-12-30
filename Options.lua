-- Built-in launcher works independently of LibDataBroker.
local addon,ns=...
local M,C=ns.RM,ns.Compat
local O={checks={}}
ns.Options=O
local title="Dwarf Explorer's Bible"
local function place()
  local b,s=O.button,M.Settings()
  if not b or C.InCombat() then return end
  local x,y=tonumber(s.mapX) or -.8,tonumber(s.mapY) or -.6
  b:ClearAllPoints()
  b:SetPoint("CENTER",Minimap,"CENTER",x*(Minimap:GetWidth()/2+5),y*(Minimap:GetHeight()/2+5))
  b:SetShown(s.showMinimap~=false)
end
local function stop(b) b:SetScript("OnUpdate",nil) end
local function move(b)
  if C.InCombat() then stop(b); return end
  local x,y=GetCursorPosition()
  local a,h=Minimap:GetCenter()
  local scale=Minimap:GetEffectiveScale()
  if not (C.SafeNumber(x) and C.SafeNumber(y) and C.SafeNumber(a) and C.SafeNumber(h) and scale and scale>0) then return end
  x,y=x/scale-a,y/scale-h
  local len=math.sqrt(x*x+y*y)
  if len<1 then return end
  local s=M.Settings()
  s.mapX,s.mapY=x/len,y/len
  place()
end
local function launcher()
  if O.button or not Minimap then return end
  local b=CreateFrame("Button",nil,Minimap)
  O.button=b
  b:SetSize(32,32)
  b:SetFrameLevel(Minimap:GetFrameLevel()+8)
  b:RegisterForClicks("LeftButtonUp","RightButtonUp")
  b:RegisterForDrag("LeftButton")
  local icon=b:CreateTexture(nil,"ARTWORK")
  icon:SetTexture("Interface\\AddOns\\"..addon.."\\media\\icon")
  icon:SetSize(21,21); icon:SetPoint("CENTER")
  local edge=b:CreateTexture(nil,"OVERLAY")
  edge:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  edge:SetSize(54,54); edge:SetPoint("TOPLEFT",0,0)
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight","ADD")
  b:SetScript("OnEnter",function(self)
    GameTooltip:SetOwner(self,"ANCHOR_LEFT")
    GameTooltip:AddLine(title)
    GameTooltip:AddLine("Click to toggle · Right-click for settings",1,1,1)
    GameTooltip:AddLine("Shift-click for Budget · Drag to move",1,1,1)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave",function() GameTooltip:Hide() end)
  b:SetScript("OnDragStart",function(self)
    if not C.InCombat() then GameTooltip:Hide(); self:SetScript("OnUpdate",move) end
  end)
  b:SetScript("OnDragStop",stop)
  b:SetScript("OnHide",stop)
  b:SetScript("OnClick",function(_,mouse)
    if C.InCombat() then return end
    GameTooltip:Hide()
    if mouse=="RightButton" then O.Open()
    elseif IsShiftKeyDown and IsShiftKeyDown() then ns.Nav.Slash("budget","")
    else M.Toggle() end
  end)
  place()
end

function O.Anchor(frame,key)
  local pos=M.Settings()[key]
  if type(pos)=="table" and type(pos.x)=="number" and type(pos.y)=="number" then
    frame:ClearAllPoints()
    frame:SetPoint("CENTER",UIParent,"CENTER",pos.x,pos.y)
  end
  frame:SetScript("OnDragStop",function(self)
    self:StopMovingOrSizing()
    local x,y=self:GetCenter()
    local a,b=UIParent:GetCenter()
    if C.SafeNumber(x) and C.SafeNumber(y) and C.SafeNumber(a) and C.SafeNumber(b) then
      M.Settings()[key]={x=x-a,y=y-b}
    end
  end)
end
function O.Reset()
  if C.InCombat() then return end
  local s=M.Settings()
  s.guidePosition,s.trackerPosition,s.mapX,s.mapY=nil,nil,nil,nil
  s.showMinimap=true
  local w=M.Frame()
  if w then w:ClearAllPoints(); w:SetPoint("CENTER",UIParent,"CENTER") end
  ns.Tracker.ResetPosition()
  place()
  O.Sync()
end
function O.Sync()
  local s=M.Settings()
  for key,b in pairs(O.checks) do
    local on=s[key]
    if on==nil then on=true end
    b:SetChecked(on)
  end
  if O.cap then O.cap:SetText((ns.Budget.Cap()/100).." silver") end
  if O.range then O.range:SetText(ns.Upgrades.Range().." levels") end
end
local function panel()
  if O.category or not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
  local p=CreateFrame("Frame",nil,UIParent)
  p:Hide()
  local function label(style,x,y,text)
    local f=p:CreateFontString(nil,"ARTWORK",style)
    f:SetPoint("TOPLEFT",x,-y); f:SetText(text)
    return f
  end
  label("GameFontNormalLarge",18,15,title)
  label("GameFontHighlight",18,42,"Account settings save immediately. Use /deb resetui to recover hidden windows.")
  local function check(key,y,text,apply)
    local b=CreateFrame("CheckButton",nil,p,"UICheckButtonTemplate")
    b:SetSize(26,26); b:SetPoint("TOPLEFT",16,-y)
    label("GameFontHighlight",46,y+6,text)
    b:SetHitRectInsets(0,-285,0,0)
    b:SetScript("OnClick",function(self)
      if not C.InCombat() then
        local on=self:GetChecked() and true or false
        if apply then apply(on) else M.Settings()[key]=on end
        M.RefreshCurrent()
      end
      O.Sync()
    end)
    O.checks[key]=b
  end
  local function button(x,y,w,text,fn)
    local b=CreateFrame("Button",nil,p,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,-y); b:SetSize(w,23); b:SetText(text)
    b:SetScript("OnClick",function()
      if not C.InCombat() then fn(); O.Sync(); M.RefreshCurrent() end
    end)
  end
  label("GameFontNormal",18,73,"Guide and integrations")
  check("showMinimap",94,"Show the minimap button",function(on) M.Settings().showMinimap=on; place() end)
  check("tooltip",120,"Show DEB item tooltips")
  check("altTooltip",146,"Include alt recipe information")
  check("altClick",172,"Enable Alt-click item lookup")
  check("nativeProfit",198,"Show profit in the profession window",function(on)
    M.Settings().nativeProfit=on; ns.Core.SafeCall("native profit",M.RefreshNativeProfit)
  end)
  check("realmShare",224,"Share drop observations with the realm",ns.RealmShare.SetEnabled)
  check("trainerGuide",248,"Open the leveling guide at profession trainers", function(on) M.Settings().trainerGuide = on end)
  check("levelStations",272,"Include camp station recipes in the leveling route", function(on) M.Settings().levelStations = on end)
  label("GameFontNormal",18,302,"Alerts and sounds")
  check("upgradeAlerts",322,"Show crafting upgrade alerts",function(on) ns.Upgrades.Command(on and "on" or "off") end)
  check("recipeSound",348,"Play a sound for a new recipe drop",function(on) ns.RecipeAlerts.Command(on and "on" or "off") end)
  check("tieSound",374,"Play sounds for tied winning rolls",function(on) ns.RollSounds.Command(on and "on" or "off") end)
  label("GameFontNormal",18,410,"Gear planning")
  label("GameFontHighlight",18,436,"Preview crafted upgrades")
  label("GameFontHighlight",18,466,"Budget per enchant")
  O.range=label("GameFontHighlight",260,436,"")
  O.cap=label("GameFontHighlight",260,466,"")
  for _,step in ipairs({-1,1}) do
    local x=step==1 and 365 or 220
    local text=step==1 and "+" or "-"
    button(x,430,30,text,function() M.Settings().upgradeRange=math.min(10,math.max(0,ns.Upgrades.Range()+step)) end)
    button(x,460,30,text,function() M.Settings().budgetSilver=math.min(100000,math.max(0,ns.Budget.Cap()/100+5*step)) end)
  end
  label("GameFontHighlight",18,494,"Use /deb budget 0 for owned supplies only. Enchanter tips are extra.")
  button(18,520,166,"Reset UI positions",O.Reset)
  label("GameFontHighlight",196,525,"Keeps your pins, data and preferences.")
  p:SetScript("OnShow",O.Sync)
  O.category=Settings.RegisterCanvasLayoutCategory(p,title)
  Settings.RegisterAddOnCategory(O.category)
  O.Sync()
end
function O.Open()
  if C.InCombat() then return end
  if O.category and Settings.OpenToCategory then Settings.OpenToCategory(O.category:GetID())
  else ns.Core.Print("Open Options > AddOns > "..title.." or /deb minimap on") end
end
function O.Map(arg)
  if C.InCombat() then return end
  local s=M.Settings()
  if arg=="reset" then s.mapX,s.mapY=nil,nil; s.showMinimap=true
  elseif arg=="on" or arg=="off" then s.showMinimap=arg=="on"
  elseif arg=="" then s.showMinimap=s.showMinimap==false
  else ns.Core.Print("/deb minimap on|off|reset"); return end
  place(); O.Sync()
end
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent",function()
  if not M.Settings() or C.InCombat() then return end
  ns.Core.SafeCall("settings",panel)
  ns.Core.SafeCall("minimap",launcher)
  place()
end)
