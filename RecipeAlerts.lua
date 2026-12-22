-- A loot window is evidence of a drop, not ownership. Require the player's own
-- loot receipt too. Never infer new loot from bag changes, bank scans or login.
local addon,ns=...
local M,C=ns.RM,ns.Compat
local A={}
ns.RecipeAlerts=A
local audio="Interface\\AddOns\\"..addon.."\\media\\nioce.mp3"
local drops,pending={},{}
local retryQueued=false
local function enabled() return M.Settings() and M.Settings().recipeSound~=false end

function A.Command(arg)
  if arg=="on" or arg=="off" then
    M.Settings().recipeSound=arg=="on"
    drops,pending={},{}
  end
  ns.Core.Print("Recipe discovery sound "..(enabled() and "on" or "off").." · /deb recipesound on|off")
end

local function capture()
  if not enabled() or not GetNumLootItems or not GetLootSlotLink then return end
  local now=C.Clock()
  for id,expiry in pairs(drops) do if expiry<now then drops[id]=nil end end
  for i=1,C.SafeNumber(GetNumLootItems()) or 0 do
    local link=C.Safe(GetLootSlotLink(i))
    local id=type(link)=="string" and tonumber(link:match("item:(%d+)"))
    if id and ns.Learn.IsRecipeItem(id) then drops[id]=now+60 end
  end
end

local function binding(id)
  if not (C_Item and C_Item.GetItemInfo) then return end
  local ok,_,_,_,_,_,_,_,_,_,_,_,_,_,bind=pcall(C_Item.GetItemInfo,id)
  if ok then return C.SafeNumber(bind) end
end

local function announce(id,bind)
  local spell,skill=ns.Learn.Teaches(id)
  local recipe=ns.Learn.RecipeOf(spell)
  if not recipe then return end
  local trade=bind==0 or bind==2 or bind==3
  local eligible={}
  for _,ch in ipairs(ns.Alts.Characters()) do
    local rec=ch.rec
    local rank=ch.skills[recipe.prof]
    local known=(rec.upgradeSpells and rec.upgradeSpells[spell]) or ns.Upgrades.Knows(rec,recipe)
    if (ch.isMe or (trade and ch.mailable)) and rank and rank>=skill
      and ns.Alts.CanUseProf(rec,recipe.prof) and not known
      and not (rec.recipeDiscoveries and rec.recipeDiscoveries[spell]) then
      eligible[#eligible+1]=ch
    end
  end
  if #eligible==0 then return end
  local names={}
  -- Mark every eligible learner together, independent of corpse count or loot order.
  for _,ch in ipairs(eligible) do
    local rec=ch.rec
    rec.recipeDiscoveries=rec.recipeDiscoveries or {}
    rec.recipeDiscoveries[spell]=true
    names[#names+1]=ch.name
  end
  ns.Core.Print(ns.Learn.ItemTitle(id).." · Can learn: "..table.concat(names,", "))
  if PlaySoundFile then PlaySoundFile(audio,"SFX") end
end

local function flush()
  if not enabled() or C.InCombat() then return end
  for id,tries in pairs(pending) do
    local bind=binding(id)
    if bind or tries>=4 or not (C_Timer and C_Timer.After) then
      pending[id]=nil
      announce(id,bind)
    else pending[id]=tries+1 end
  end
  if next(pending) and not retryQueued then
    retryQueued=true
    C_Timer.After(0.5,function()
      retryQueued=false
      ns.Core.SafeCall("recipe lookup",flush)
    end)
  end
end

local function receipt(text,guid)
  text,guid=C.Safe(text),C.Safe(guid)
  if not enabled() or type(text)~="string" or type(guid)~="string" or
    not UnitGUID or guid~=C.Safe(UnitGUID("player")) then return end
  for item in text:gmatch("|Hitem:(%d+)") do
    local id=tonumber(item)
    if drops[id] and drops[id]>=C.Clock() then
      drops[id]=nil
      pending[id]=pending[id] or 0
    end
  end
  if next(pending) then flush() end
end
local f=CreateFrame("Frame")
for _,event in ipairs({"LOOT_READY","LOOT_OPENED","LOOT_CLOSED","CHAT_MSG_LOOT","PLAYER_REGEN_ENABLED"}) do
  f:RegisterEvent(event)
end
f:SetScript("OnEvent",function(_,event,...)
  if event=="CHAT_MSG_LOOT" then
    local text,_,_,_,_,_,_,_,_,_,_,guid=...
    ns.Core.SafeCall("recipe loot",receipt,text,guid)
  elseif event=="PLAYER_REGEN_ENABLED" then
    if next(pending) then ns.Core.SafeCall("recipe discovery",flush) end
  elseif event=="LOOT_CLOSED" then
    for id,expiry in pairs(drops) do drops[id]=math.min(expiry,C.Clock()+3) end
  else ns.Core.SafeCall("recipe drops",capture) end
end)
