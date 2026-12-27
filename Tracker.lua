-- One crafting objective per realm and faction. Save identity only, never stale counts or prices.
local _,ns=...
local C,M,K=ns.Compat,ns.RM,ns.RM.UIKit
local T={}
ns.Tracker=T
local panel,offset,version,zone,updated=nil,0
local PAGE,W,H=5,340,59

local function goal()
  local db=M.DB()
  return db and db.craftGoals and db.craftGoals[C.RealmFaction()]
end
T.Goal=goal
local function signature(r)
  local ids={}
  for _,g in ipairs(r.reagents) do ids[#ids+1]=g.id.."x"..g.n end
  table.sort(ids)
  return table.concat(ids,",")
end
function T.Matches(r,who,target)
  local g=goal()
  return g and g.product==r.product and g.who==who and g.target==target and
    g.prof==r.prof and g.spell==r.spell and g.signature==signature(r)
end

local function describe(row)
  local id=row.id
  row.name=M.Name(id)
  local where=ns.Where.WhereToFarm(id)
  local spot=where.here or where.nearby[1]
  if spot then row.farm=ns.Where.EntryText(spot)
  elseif where.unplaced[1] then row.farm=where.unplaced[1].name end
  local v=ns.Vendors.Best(id)
  row.vendor=v and ns.Vendors.Text(v)
  row.vendorPrice=v and v.price or ns.Prices.Vendor(id)
  local quote=M.Resolve(id,"buy")
  if quote.kind=="ah" then row.market=quote else row.market=M.Resolve(id,"sell") end
  if not quote.price then
    local price,label,source=ns.Prices.BridgePrice(id)
    if price then
      quote={price=price,label=label,source=source,kind="ah"}
      row.market=quote
    end
  end
  row.source=quote.capped and "Vendor cap" or quote.kind=="vendor" and "Vendor"
    or quote.source=="baseline" and "Baseline" or "AH"
  if not row.trade then row.source="Check binding"
  elseif quote.price then row.cost=quote.price*row.short end
  if row.short==0 then
    row.action=row.bags>=row.n and "In crafter's bags" or "Collect or transfer"
    row.hint=row.where
  else
    row.action="Need "..row.short.." · "..(row.cost and (row.source.." ~"..C.Money(row.cost))
      or row.trade and "No price" or "Check binding")
    row.hint=(quote.kind=="vendor" and row.vendor) or row.farm or row.vendor
      or (row.where~="" and row.where) or (row.market.price and row.market.label) or "No known location"
  end
end

function T.Snapshot()
  local g=goal()
  if not g or C.InCombat() then return end
  local recipe
  for _,r in ipairs(M.byProduct[g.product] or {}) do
    if T.Matches(r,g.who,g.target) then recipe=r; break end
  end
  if not recipe then return nil,"Recipe changed. Track it again." end
  local rows,short,move=ns.Upgrades.Requirements(recipe,g.who)
  if not rows then return nil,"Crafter unavailable. Track it again." end
  local result={known=g.who and ns.Upgrades.Knows(M.DB().alts[g.who],recipe),rows=rows,short=short,move=move,total=0,unknown=0,done=0}
  for _,row in ipairs(rows) do
    describe(row)
    if row.short==0 then result.done=result.done+1
    elseif row.cost then result.total=result.total+row.cost
    else result.unknown=result.unknown+1 end
  end
  if short==0 then
    result.summary=g.who and not result.known and "Materials covered · Check recipe training" or not g.who and "Materials covered · Find a crafter" or
      move and "Materials covered · Collect or transfer" or "All materials in crafter's bags"
  elseif result.total==0 then result.summary="Missing materials · Cost unknown"
  else result.summary="Still needed ~"..C.Money(result.total)..(result.unknown>0 and " + unpriced" or "") end
  return result
end

local function tooltip(b)
  local r=b.material
  if not r then return end
  GameTooltip:SetOwner(b,"ANCHOR_LEFT")
  local function line(t) if t then GameTooltip:AddLine(t,0.9,0.9,0.9,true) end end
  GameTooltip:AddLine(r.name)
  line(r.where~="" and ("Last recorded · "..r.where) or "No usable stock recorded")
  if not r.trade then line("Binding restricted or unknown. Only crafter stock counted.") end
  line(r.farm)
  line(r.vendor)
  if r.vendorPrice then line("Vendor · "..C.Money(r.vendorPrice).." each") end
  local q=r.market
  if q.price then
    line((q.label or "AH").." · "..C.Money(q.price).." each"..(q.ageSeconds and (" · "..M.Ago(q.ageSeconds).." old") or ""))
  end
  line("Click to inspect · Shift-click to search at the Auction House")
  GameTooltip:Show()
end

local function label(parent,x,y,width,style)
  local fs=K.fontString(parent,style or "GameFontHighlight",x,-y)
  fs:SetWidth(width); fs:SetWordWrap(false)
  return fs
end
local function build()
  local p=CreateFrame("Frame",nil,UIParent)
  p:Hide(); p:SetPoint("RIGHT",UIParent,"RIGHT",-28,40)
  p:SetMovable(true); p:SetClampedToScreen(true); p:EnableMouse(true)
  p:RegisterForDrag("LeftButton")
  p:SetScript("OnDragStart",function(b) if not C.InCombat() then b:StartMoving() end end)
  p:SetScript("OnDragStop",function(b) b:StopMovingOrSizing() end)
  if ns.Options then ns.Options.Anchor(p,"trackerPosition") end
  M.UIKit.safeDrag(p)   -- no drag in combat; a drag stops when combat starts
  local bg=p:CreateTexture(nil,"BACKGROUND")
  bg:SetAllPoints(); bg:SetColorTexture(0.07,0.08,0.10,0.96)
  local edge=p:CreateTexture(nil,"ARTWORK")
  edge:SetPoint("TOPLEFT"); edge:SetSize(W,2); edge:SetColorTexture(0.89,0.72,0.34,1)
  p.title=label(p,10,10,W-104,"GameFontNormal")
  p.sub=label(p,10,29,W-20)
  p.progress=p:CreateTexture(nil,"ARTWORK")
  p.progress:SetPoint("TOPLEFT",10,-48); p.progress:SetColorTexture(0.4,0.9,0.5,1)
  local function button(text,x,w,fn)
    local b=CreateFrame("Button",nil,p,"UIPanelButtonTemplate")
    M.UIKit.flatButton(b)
    b:SetPoint("TOPRIGHT",x,-6); b:SetSize(w,22); b:SetText(text); b:SetScript("OnClick",fn)
    return b
  end
  button("Stop",-5,54,function() T.Command("stop") end)
  p.fold=button("-",-60,26,function()
    local g=goal()
    if g and not C.InCombat() then g.folded=not g.folded; T.Refresh() end
  end)
  p.summary=label(p,10,0,W-20,"GameFontNormal")
  p.rows={}
  for i=1,PAGE do
    local b=CreateFrame("Button",nil,p)
    b:SetPoint("TOPLEFT",6,-56-(i-1)*H); b:SetSize(W-12,H-1)
    local stripe=b:CreateTexture(nil,"BACKGROUND")
    stripe:SetAllPoints(); stripe:SetColorTexture(1,1,1,i%2==1 and 0.045 or 0.015)
    b.icon=b:CreateTexture(nil,"ARTWORK"); b.icon:SetSize(30,30); b.icon:SetPoint("TOPLEFT",5,-5)
    b.matName=label(b,42,4,216)
    b.count=label(b,259,4,62); b.count:SetJustifyH("RIGHT")
    b.action=label(b,42,21,278)
    b.hint=label(b,5,39,W-24); K.setColor(b.hint,M.COLORS.MIST)
    b:SetScript("OnEnter",tooltip)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    b:SetScript("OnClick",function()
      if not b.material or C.InCombat() then return end
      if IsShiftKeyDown and IsShiftKeyDown() then
        if not ns.Shopping.SearchAH(b.material.id) then ns.Core.Print("Open the Auction House to search.") end
      else M.Open(b.material.id) end
    end)
    p.rows[i]=b
  end
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel",function(_,d)
    if C.InCombat() or not goal() then return end
    offset=offset+(d<0 and 1 or -1); T.Refresh()
  end)
  local elapsed=0
  p:SetScript("OnUpdate",function(_,dt)
    elapsed=elapsed+dt
    if elapsed<0.5 then return end
    elapsed=0
    if not C.InCombat() and (version~=ns.Cache.Version() or zone~=C.GetZone() or C.Clock()-updated>=ns.Cache.TTL) then
      ns.Core.SafeCall("craft tracker",T.Refresh)
    end
  end)
  return p
end

function T.Refresh()
  if C.InCombat() then return end
  local g=goal()
  if not g or g.paused then if panel then panel:Hide() end; return end
  local data,err=T.Snapshot()
  panel=panel or build()
  local p=panel
  local rows=data and data.rows or {}
  local n=g.folded and 0 or math.min(PAGE,#rows)
  offset=math.max(0,math.min(offset,#rows-n))
  local alts=M.DB().alts
  local crafter=g.who and alts[g.who]
  local target=alts[g.target]
  p.title:SetText(M.Name(g.product))
  local rec=crafter and crafter.skills and crafter.skills[g.prof]
  local future=rec and data and not data.known
  p.sub:SetText((future and "Plan · " or "")..(data and (data.done.."/"..#rows.." mats · ") or "")..
    (crafter and crafter.name or g.prof).." for "..(target and target.name or "?")..
    (#rows>PAGE and not g.folded and " · Scroll" or ""))
  p.fold:SetText(g.folded and "+" or "-")
  p.progress:SetSize(math.max(1,(W-20)*(data and data.done or 0)/math.max(1,#rows)),3)
  p.progress:SetShown(data and data.done>0 or false)
  for i,b in ipairs(p.rows) do
    local r=i<=n and rows[i+offset] or nil
    b.material=r; b:SetShown(r~=nil)
    if r then
      b.icon:SetTexture(K.itemIcon(r.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
      b.matName:SetText(r.name); b.count:SetText((r.n-r.short).."/"..r.n)
      b.action:SetText(r.action); b.hint:SetText(r.hint)
      local color=r.short>0 and M.COLORS.GOLD or r.bags>=r.n and M.COLORS.BRIGHT or {0.4,0.82,1}
      K.setColor(b.count,color); K.setColor(b.action,color)
    end
  end
  p.summary:ClearAllPoints(); p.summary:SetPoint("TOPLEFT",10,-61-n*H)
  p.summary:SetText(data and data.summary or err)
  p:SetSize(W,85+n*H)
  version,zone,updated=ns.Cache.Version(),C.GetZone(),C.Clock()
  p:Show()
end

function T.Pin(r,who,target)
  if C.InCombat() or not r then return end
  if #r.reagents==0 then ns.Core.Print("This recipe has no recorded materials."); return end
  local db=M.DB()
  db.craftGoals=db.craftGoals or {}
  db.craftGoals[C.RealmFaction()]={product=r.product,spell=r.spell,prof=r.prof,
    signature=signature(r),who=who,target=target}
  offset=0
  T.Refresh()
  M.RefreshCurrent()
end
function T.Command(arg)
  if C.InCombat() then return end
  local g=goal()
  if not g then ns.Core.Print("Click Track on an upgrade or right-click a recipe in Materials."); return end
  if arg=="stop" then M.DB().craftGoals[C.RealmFaction()]=nil
  elseif arg=="off" then g.paused=true
  elseif arg=="" or arg=="on" then g.paused=nil; g.folded=false; offset=0
  else ns.Core.Print("/deb track [on|off|stop]"); return end
  T.Refresh()
  M.RefreshCurrent()
end
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent",function() if goal() then ns.Core.SafeCall("craft tracker",T.Refresh) end end)

function T.ResetPosition()
  if panel then panel:ClearAllPoints(); panel:SetPoint("RIGHT",UIParent,"RIGHT",-28,40) end
end
