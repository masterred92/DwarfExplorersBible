-- Forever's final winner, not the provisional leader, decides a tied roll.
local addon,ns=...
local M,C=ns.RM,ns.Compat
local base="Interface\\AddOns\\"..addon.."\\media\\"
local files={win="oh-no-no-no-no-laugh.mp3",loss="original-fah.mp3"}
local R={}
ns.RollSounds=R
local seen,order={},{}
local function enabled() return M.Settings() and M.Settings().tieSound~=false end
function R.Command(arg)
  if arg=="on" or arg=="off" then M.Settings().tieSound=arg=="on" end
  ns.Core.Print("Tied loot sounds "..(enabled() and "on" or "off").." · /deb tiesound on|off")
end

local function outcome(drop)
  local winner=C.Safe(drop.winner)
  local rolls=C.Safe(drop.rollInfos)
  if not winner or not rolls or C.Safe(drop.allPassed) then return end
  local n,state=C.SafeNumber(winner.roll),C.SafeNumber(winner.state)
  -- Forever: main-spec Need (0), off-spec Need (1), Greed (3).
  -- Transmog, Pass and NoRoll never qualify. Only compare the winning tier.
  if not n or n<1 or n>100 or (state~=0 and state~=1 and state~=3) then return end
  local won=C.Safe(winner.isSelf)
  if type(won)~="boolean" then return end
  local tied=false
  for _,v in ipairs(rolls) do
    if not C.Safe(v) or C.IsSecret(v.state) then return end
    if C.SafeNumber(v.state)==state then
      local roll=C.SafeNumber(v.roll)
      if not roll or roll>n then return end
      if roll==n and C.Safe(v.isSelf)==(not won) then tied=true end
    end
  end
  if tied then return won and "win" or "loss" end
end
local function update(encounter,key)
  encounter,key=C.SafeNumber(encounter),C.SafeNumber(key)
  if not encounter or not key or not (C_LootHistory and C_LootHistory.GetSortedInfoForDrop) then return end
  local drop=C.Safe(C_LootHistory.GetSortedInfoForDrop(encounter,key))
  if not drop then return end
  local id=encounter.."/"..key.."/"..(C.SafeNumber(drop.startTime) or 0)
  if seen[id] then return end
  local result=outcome(drop)
  if not result then return end
  seen[id]=true
  order[#order+1]=id
  if #order>256 then seen[table.remove(order,1)]=nil end
  if enabled() and PlaySoundFile then PlaySoundFile(base..files[result],"SFX") end
end
local f=CreateFrame("Frame")
f:RegisterEvent("LOOT_HISTORY_UPDATE_DROP")
f:SetScript("OnEvent",function(_,_,encounter,key)
  ns.Core.SafeCall("tied loot roll",update,encounter,key)
end)
