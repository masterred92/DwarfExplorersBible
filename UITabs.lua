-- UITabs.lua: the Shopping, Seeds, Alts and Treasure panes of the Guide window (UI Bot's 1.3.0 spec, section 2). UI.lua builds
-- the window and the Materials pane and calls these through M.RegisterPane. Every list is a fixed pool of 40 px slots
-- built once (a section header uses a slot's lower 22 px with a gold rule), so switching tabs, scrolling and every
-- refresh only change text, colours and Show/Hide: no layout ever runs in combat. Text builders are plain functions
-- (M.ShoppingEntries, M.SeedEntries, M.AltEntries) so the tests can read exactly what each slot shows.
local _, ns = ...
local C, M = ns.Compat, ns.RM
local L = M.LAYOUT
local K = M.UIKit
local GOLD, MIST, BRIGHT, SHORT, WHITE = M.COLORS.GOLD, M.COLORS.MIST, M.COLORS.BRIGHT, M.COLORS.SHORT, M.COLORS.WHITE
local hex = M.Hex
local SLATE = M.COLORS.SLATE
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local ROW_W = L.width - 24 - 20

-- Shared list well -------------------------------------------------------------------------------
-- A slot shows either a header (kind "section" / "group") or an item row (kind "item").
local function buildSlots(pane, name, top, n, onClick, onEnter, withCheck, withRemove)
  local fs = K.fontString
  local well = pane:CreateTexture(nil, "BACKGROUND")
  well:SetColorTexture(SLATE.inset[1], SLATE.inset[2], SLATE.inset[3], 0.9); well:SetPoint("TOPLEFT", 12, -(top - 2)); well:SetSize(ROW_W, L.rowH * n + 4)
  local slots = {}
  for i = 1, n do
    local s = CreateFrame("Button", nil, pane)
    s:SetSize(ROW_W, L.rowH); s:SetPoint("TOPLEFT", 12, -top - (i - 1) * L.rowH)
    s.stripe = s:CreateTexture(nil, "BACKGROUND"); s.stripe:SetAllPoints(); s.stripe:SetColorTexture(1, 1, 1, 0.03)
    s.stripe:SetShown(i % 2 == 0)
    s:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    local hl = s:GetHighlightTexture()
    if K.isTable(hl) then hl:SetAlpha(L.hoverAlpha) end
    -- header (lower 22 px of the slot)
    s.hdr = fs(s, "GameFontNormal", 8, -22)
    s.hdr:SetWordWrap(false); s.hdr:SetJustifyH("LEFT"); s.hdr:SetWidth(ROW_W - 16 - 200)
    s.hdrRight = fs(s, "GameFontHighlight", -8, -22, "TOPRIGHT")
    s.hdrRight:SetWidth(198); s.hdrRight:SetWordWrap(false); s.hdrRight:SetJustifyH("RIGHT")
    s.sectionFill = s:CreateTexture(nil, "BACKGROUND"); s.sectionFill:SetPoint("BOTTOMLEFT", 2, 1); s.sectionFill:SetPoint("BOTTOMRIGHT", -2, 1); s.sectionFill:SetHeight(23)
    s.sectionFill:SetColorTexture(SLATE.card[1], SLATE.card[2], SLATE.card[3], 1); s.sectionFill:Hide()
    s.hdrRule = s:CreateTexture(nil, "ARTWORK")
    s.hdrRule:SetColorTexture(SLATE.border[1], SLATE.border[2], SLATE.border[3], 1); s.hdrRule:SetHeight(1)
    s.hdrRule:SetPoint("BOTTOMLEFT", 4, 1); s.hdrRule:SetPoint("BOTTOMRIGHT", -4, 1)
    -- item row
    local x = 4
    s.check, s.remove = false, false   -- parts this list doesn't have
    if withCheck then
      s.check = CreateFrame("CheckButton", nil, s, "UICheckButtonTemplate")
      s.check:SetSize(24, 24); s.check:SetPoint("TOPLEFT", 4, -8)
      s.check:SetScript("OnClick", function(b) if s.entry and s.entry.onCheck then s.entry.onCheck(b:GetChecked()) end end)
      K.tip(s.check, { "Done", "Tick it when you have it. Clear done removes ticked lines." })
      x = 32
    end
    s.icon = s:CreateTexture(nil, "ARTWORK"); s.icon:SetSize(32, 32); s.icon:SetPoint("TOPLEFT", x, -4)
    if s.icon.SetTexCoord then s.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
    local tx = x + 40
    local rightPad = withRemove and 30 or 8
    s.name = fs(s, "GameFontNormal", tx, -5)
    s.name:SetWordWrap(false); s.name:SetJustifyH("LEFT"); s.name:SetWidth(ROW_W - tx - rightPad - 166 - 8)
    s.right1 = fs(s, "GameFontHighlight", -rightPad, -5, "TOPRIGHT")
    s.right1:SetWidth(166); s.right1:SetWordWrap(false); s.right1:SetJustifyH("RIGHT")
    s.line2 = fs(s, "GameFontHighlight", tx, -22)
    s.line2:SetWordWrap(false); s.line2:SetJustifyH("LEFT"); s.line2:SetWidth(ROW_W - tx - rightPad - 136 - 8)
    s.right2 = fs(s, "GameFontHighlight", -rightPad, -22, "TOPRIGHT")
    s.right2:SetWidth(136); s.right2:SetWordWrap(false); s.right2:SetJustifyH("RIGHT"); K.setColor(s.right2, MIST)
    if withRemove then
      s.remove = CreateFrame("Button", nil, s)
      s.remove:SetSize(16, 16); s.remove:SetPoint("TOPRIGHT", -8, -12)
      s.remove:SetNormalTexture("Interface\\Buttons\\UI-MinusButton-Up"); s.remove:SetPushedTexture("Interface\\Buttons\\UI-MinusButton-Down")
      s.remove:SetHighlightTexture("Interface\\Buttons\\UI-PlusButton-Hilight", "ADD")
      s.remove:SetScript("OnClick", function() if s.entry and s.entry.onRemove then s.entry.onRemove() end end)
      K.tip(s.remove, { "Remove", "Takes this line off your shopping list." })
    end
    s:SetScript("OnClick", function(b) if b.entry and onClick then onClick(b.entry, b) end end)
    s:SetScript("OnEnter", function(b)
      if not b.entry then return end
      if b.entry.kind ~= "item" then
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT"); GameTooltip:AddLine(b.entry.text or "")
        if b.entry.right and b.entry.right ~= "" then GameTooltip:AddLine(b.entry.right, 0.85, 0.85, 0.85, true) end
        GameTooltip:Show()
      elseif onEnter then onEnter(b.entry, b) end
    end)
    s:SetScript("OnLeave", function() GameTooltip:Hide() end)
    slots[i] = s
  end
  local scroll = CreateFrame("ScrollFrame", name, pane, "FauxScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 12, -(top - 2)); scroll:SetSize(ROW_W, L.rowH * n + 4)
  local empty = fs(pane, "GameFontHighlight", 24, -(top + 14))
  empty:SetWidth(ROW_W - 24); empty:SetJustifyH("LEFT"); K.setColor(empty, MIST); empty:Hide()
  return { slots = slots, scroll = scroll, empty = empty, offset = 0, n = n, entries = {} }
end

local ITEM_PARTS = { "check", "icon", "name", "right1", "line2", "right2", "remove" }
local HDR_PARTS = { "hdr", "hdrRight", "hdrRule", "sectionFill" }

local function fillSlots(list)
  local n, entries = list.n, list.entries
  if list.scroll and FauxScrollFrame_Update then
    FauxScrollFrame_Update(list.scroll, #entries, n, L.rowH)
    list.offset = FauxScrollFrame_GetOffset(list.scroll)
  end
  if list.scroll then list.scroll:SetShown(#entries > n) end
  list.offset = math.max(0, math.min(list.offset, math.max(0, #entries - n)))
  for i = 1, n do
    local s, e = list.slots[i], entries[i + list.offset]
    s.entry = e
    if not e then s:Hide()
    else
      local header = e.kind ~= "item"
      for _, k in ipairs(HDR_PARTS) do if s[k] then s[k]:SetShown(header) end end
      for _, k in ipairs(ITEM_PARTS) do if s[k] then s[k]:SetShown(not header) end end
      s.stripe:SetShown(not header and i % 2 == 0)
      if header then
        s.hdr:SetText(e.text or ""); K.setColor(s.hdr, e.kind == "group" and MIST or GOLD)
        s.hdrRight:SetText(e.right or "")
        s.hdrRule:SetShown(e.kind == "section"); s.sectionFill:SetShown(e.kind == "section")
      else
        if s.icon.SetTexture then s.icon:SetTexture(e.icon or (e.itemID and K.itemIcon(e.itemID)) or QUESTION) end
        s.name:SetText(e.name or ""); K.setColor(s.name, e.nameColor or WHITE)
        s.right1:SetText(e.right1 or ""); s.line2:SetText(e.line2 or ""); s.right2:SetText(e.right2 or "")
        if list.decorate then list.decorate(s,e) end
        if s.check then s.check:SetChecked(e.checked == true); s.check:SetShown(e.onCheck ~= nil) end
        if s.remove then s.remove:SetShown(e.onRemove ~= nil) end
      end
      s:Show()
    end
  end
  list.empty:SetShown(list.emptyText ~= nil and #entries == 0)
  list.empty:SetText(list.emptyText or "")
end

local function wheel(list, delta)
  local bar = list.scroll and list.scroll.ScrollBar
  if K.isTable(bar) and bar.GetValue and bar.SetValue and bar:GetValue() then bar:SetValue(bar:GetValue() - delta * L.rowH * 3)
  else list.offset = math.max(0, math.min(list.offset - delta * 3, math.max(0, #list.entries - list.n))); fillSlots(list) end
end

local function hookScroll(list)
  list.scroll:SetScript("OnVerticalScroll", function(s, value)
    if FauxScrollFrame_OnVerticalScroll then FauxScrollFrame_OnVerticalScroll(s, value, L.rowH, function() fillSlots(list) end) end
  end)
end

-- A pair of toggle buttons ("All" / "Ready to plant"): the active one keeps its highlight lit.
local function toggles(pane, defs, y, onPick)
  local out, right = {}, -14
  for i = #defs, 1, -1 do
    local d = defs[i]
    local b = CreateFrame("Button", nil, pane, "UIPanelButtonTemplate")
    K.flatButton(b)
    b:SetSize(d.w, 22); b:SetPoint("TOPRIGHT", right, -y); b:SetText(d.text)
    b:SetScript("OnClick", function() onPick(d.key) end)
    K.tip(b, { d.text, d.help })
    out[d.key] = b
    right = right - d.w - 6
  end
  return out
end
local function paintToggles(btns, key)
  for k, b in pairs(btns) do if k == key then b:LockHighlight() else b:UnlockHighlight() end end
end

-- Shopping --------------------------------------------------------------------------------------
local function altLine(row)
  local I = ns.Inventory
  for _, h in ipairs(I and I.Count(row.itemID).holders or {}) do
    if h.mailable then return ("On %s: %d bags, %d bank  ·  grab %d"):format(h.name, h.bags, h.bank, row.fromAlt) end
  end
  return "On an alt  ·  grab " .. row.fromAlt
end

local function ageText(sec) return sec and ("price " .. M.Ago(sec) .. " old") or "" end

-- What the Shopping tab shows, top to bottom: { kind = "section"|"group"|"item", text, right, itemID, name, right1,
-- line2, right2, checked, category, row }. Sections in order: Vendor (one group per merchant), Grab from Alt, AH,
-- Have enough, Done; empty sections are left out.
function M.ShoppingEntries(zone)
  local S = ns.Shopping
  local out = {}
  if not S or S.Count() == 0 then return out end
  local secs = S.Sections(zone)
  local function item(row, e)
    e.kind, e.itemID, e.name, e.row, e.category, e.checked = "item", row.itemID, row.name, row, row.category, row.done
    out[#out + 1] = e
  end
  if #secs.vendor.groups > 0 then
    out[#out + 1] = { kind = "section", text = "Vendor", right = "Vendor total: " .. C.Money(secs.vendor.subtotal) }
    for _, g in ipairs(secs.vendor.groups) do
      local label = g.key == "forever" and "Vendor (visit merchant to remember NPC)"
        or ("%s (%s)"):format(g.npc, g.subzone and (g.subzone .. ", " .. g.zone) or g.zone)
      out[#out + 1] = { kind = "group", text = label, right = "subtotal " .. C.Money(g.subtotal) }
      for _, row in ipairs(g.rows) do
        local unit = row.unitPrice and C.Money(row.unitPrice) or "?"
        item(row, { right1 = row.estCost and C.Money(row.estCost) or "|cffaaaaaano price|r",
          line2 = ("Need %d × %s = %s"):format(row.buy, unit, row.estCost and C.Money(row.estCost) or "?")
            .. (row.have > 0 and ("  (have %d)"):format(row.have) or "") })
      end
    end
  end
  if #secs.alt.rows > 0 then
    out[#out + 1] = { kind = "section", text = "Grab from Alt", right = "saves buying them" }
    for _, row in ipairs(secs.alt.rows) do item(row, { right1 = hex(BRIGHT) .. "on your alt|r", line2 = altLine(row) }) end
  end
  if #secs.ah.rows > 0 then
    out[#out + 1] = { kind = "section", text = "AH",
      right = "~" .. C.Money(secs.ah.subtotal) .. (secs.ah.incomplete and " + unpriced" or "") }
    for _, row in ipairs(secs.ah.rows) do
      item(row, { right1 = row.estCost and ("~" .. C.Money(row.estCost)) or "|cffaaaaaano price yet|r",
        line2 = S.NeedText(row), right2 = row.estCost and (row.ageSeconds and ageText(row.ageSeconds) or "age unknown") or "" })
    end
  end
  if #secs.have.rows > 0 then
    out[#out + 1] = { kind = "section", text = "Have enough", right = "" }
    for _, row in ipairs(secs.have.rows) do item(row, { right1 = hex(BRIGHT) .. "have enough|r", line2 = S.NeedText(row) }) end
  end
  if #secs.done.rows > 0 then
    out[#out + 1] = { kind = "section", text = "Done", right = "" }
    for _, row in ipairs(secs.done.rows) do item(row, { right1 = "done", line2 = S.NeedText(row), nameColor = { 0.6, 0.6, 0.6 } }) end
  end
  return out
end

-- "Missing for: Bolt of Linen Cloth, Copper Mace" (what the lines were added for).
function M.ShoppingFor()
  local S = ns.Shopping
  local db = M.DB()
  if not (S and db and db.shopping) or S.Count() == 0 then return "Shopping list" end
  local seen, names = {}, {}
  for _, id in ipairs(db.shopping.order) do
    local e = db.shopping.items[id]
    for part in tostring(e and e.from or ""):gmatch("[^,]+") do
      part = part:gsub("^%s+", ""):gsub("%s+$", "")
      if part ~= "manual" and part ~= "" and not seen[part] then seen[part] = true; names[#names + 1] = part end
    end
  end
  return #names > 0 and ("Missing for: " .. table.concat(names, ", ")) or "Missing for: your own list"
end

function M.ShoppingTotal()
  local S = ns.Shopping
  if not S or S.Count() == 0 then return "" end
  local secs = S.Sections()
  return "Total ~" .. C.Money(secs.total) .. (secs.incomplete and " + unpriced" or "")
end

M.SHOP_EMPTY = "Your shopping list is empty. Click + on any recipe in Materials to add missing mats."

local shop = {}
local function shopClick(e)
  local S = ns.Shopping
  if not S.AHOpen() then return end
  local ok, why = S.SearchAH(e.itemID)
  if not ok and why == "combat" and ns.Core then ns.Core.Print("the Auction House search waits until combat ends") end
end
local function shopTip(e, s)
  local row = e.row
  GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
  GameTooltip:AddLine(row.name)
  GameTooltip:AddLine(ns.Shopping.NeedText(row), 0.85, 0.85, 0.85, true)
  if row.from and row.from ~= "manual" then GameTooltip:AddLine("For: " .. row.from, 0.7, 0.7, 0.7, true) end
  if row.vendor and row.vendor.npc then GameTooltip:AddLine(ns.Vendors.Text(row.vendor), 1, 0.82, 0) end
  for _, h in ipairs(row.altHolders) do GameTooltip:AddLine(("%s has %d"):format(h.name, h.n), 0.6, 0.8, 0.6) end
  if row.priceLabel then GameTooltip:AddLine("Price from " .. row.priceLabel .. (row.ageSeconds and (", " .. M.Ago(row.ageSeconds) .. " old") or (row.category == "ah" and ", age unknown" or "")), MIST[1], MIST[2], MIST[3], true) end
  local spread = row.spread and M.SpreadText and M.SpreadText(row.spread)
  if spread then GameTooltip:AddLine(spread, 0.6, 0.8, 0.8, true) end
  GameTooltip:AddLine(ns.Shopping.AHOpen() and "Click: search it at the Auction House." or "Open the Auction House, then click to search it.", 0.4, 0.8, 1, true)
  GameTooltip:Show()
end

-- The short line under "Missing for": leaves room on the right for "Total ~999g 99s 99c + unpriced".
M.SHOP_STATUS = { open = "Click a row to search it at the AH.", closed = "Open the Auction House to click-search rows." }
M.SHOP_STATUS_W = 352
local function shopRefresh()
  local S = ns.Shopping
  if not shop.list then return end
  shop.forText:SetText(M.ShoppingFor())
  shop.status:SetText(S.Count() > 0 and (S.AHOpen() and M.SHOP_STATUS.open or M.SHOP_STATUS.closed) or "")
  shop.total:SetText(M.ShoppingTotal())
  local entries = M.ShoppingEntries()
  for _, e in ipairs(entries) do
    if e.kind == "item" then
      local id = e.itemID
      e.onCheck = function(on) S.SetDone(id, on); shopRefresh() end
      e.onRemove = function() S.Remove(id); shopRefresh() end
    end
  end
  shop.list.entries = entries
  shop.list.emptyText = M.SHOP_EMPTY
  shop.clearDone:SetEnabled(S.Count() > 0)
  shop.clearAll:SetEnabled(S.Count() > 0)
  fillSlots(shop.list)
end
M.ShoppingRefresh = shopRefresh

M.RegisterPane("shopping", {
  build = function(pane)
    local fs = K.fontString
    shop.pane = pane
    shop.forText = fs(pane, "GameFontNormal", 14, -(L.navTop + 4))
    shop.forText:SetWordWrap(false); shop.forText:SetJustifyH("LEFT"); shop.forText:SetWidth(L.width - 28 - 200 - 12)
    local all = CreateFrame("Button", nil, pane, "UIPanelButtonTemplate")
    K.flatButton(all)
    all:SetSize(96, 22); all:SetPoint("TOPRIGHT", -14, -L.navTop); all:SetText("Clear all")
    all.armed = false
    -- Clear all asks once: the first click arms it for 4 seconds ("Click again"), the second clears.
    all:SetScript("OnClick", function(b)
      if b.armed then
        b.armed = false; b:SetText("Clear all")
        ns.Shopping.ClearAll(); shopRefresh()
      else
        b.armed = true; b:SetText("Click again")
        if C_Timer and C_Timer.After then C_Timer.After(4, function() if b.armed then b.armed = false; b:SetText("Clear all") end end) end
      end
    end)
    K.tip(all, { "Clear all", "Empties the whole list. Click twice to be sure." })
    local done = CreateFrame("Button", nil, pane, "UIPanelButtonTemplate")
    K.flatButton(done)
    done:SetSize(96, 22); done:SetPoint("RIGHT", all, "LEFT", -6, 0); done:SetText("Clear done")
    done:SetScript("OnClick", function() ns.Shopping.ClearDone(); shopRefresh() end)
    K.tip(done, { "Clear done", "Removes the lines you ticked." })
    shop.clearAll, shop.clearDone = all, done
    shop.status = fs(pane, "GameFontHighlight", 14, -(L.navTop + 30))
    shop.status:SetWordWrap(false); shop.status:SetJustifyH("LEFT"); shop.status:SetWidth(M.SHOP_STATUS_W); K.setColor(shop.status, MIST)
    shop.total = fs(pane, "GameFontHighlight", -16, -(L.navTop + 30), "TOPRIGHT")
    shop.list = buildSlots(pane, "KennyDwarfExplorersBibleShopScroll", L.listTop, L.listRows, shopClick, shopTip, true, true)
    hookScroll(shop.list)
  end,
  refresh = shopRefresh,
  wheel = function(d) if shop.list then wheel(shop.list, d) end end,
})

-- Seeds -----------------------------------------------------------------------------------------
M.SEED_FILTERS = { "all", "ready" }
local seeds = { filter = "all" }

-- A short status for the row's right side (the full hint is in the tooltip).
function M.SeedShortHint(r)
  if r.canPlant then return "Ready to plant" end
  if r.canHybridize then return "Ready to hybridize" end
  if r.kind ~= "seed" then return r.bags > 0 and "In your bags" or "In your bank" end
  if r.bags == 0 then return "In your bank" end
  if r.hint and r.hint:find("Greenhouse", 1, true) then return "Needs a Greenhouse" end
  return ""
end

-- { kind = "item", itemID, name ("Commonplace Herb Seeds (bags 3, bank 1)"), line2 = role, right1 = value, right2 = hint, row }
function M.SeedEntries(filter)
  local SE = ns.Seeds
  local out = {}
  for _, r in ipairs(SE and SE.Rows(filter) or {}) do
    local value = r.value and ("~" .. C.Money(r.value)) or (r.kind == "seed" and "|cffaaaaaano crop price|r" or "")
    local hint = M.SeedShortHint(r)
    if r.ready and hint ~= "" then hint = hex(BRIGHT) .. hint .. "|r" end
    out[#out + 1] = { kind = "item", itemID = r.itemID, row = r,
      name = ("%s |cffffffff(bags %d, bank %d)|r"):format(r.name, r.bags, r.bank),
      nameColor = GOLD, line2 = r.role ~= "" and r.role or "Seed", right1 = value, right2 = hint }
  end
  return out
end

local function seedTip(e, s)
  local r = e.row
  GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
  GameTooltip:AddLine(r.name)
  if r.role ~= "" then GameTooltip:AddLine(r.role, 0.85, 0.85, 0.85, true) end
  if r.hint then GameTooltip:AddLine(r.hint, r.ready and BRIGHT[1] or 0.7, r.ready and BRIGHT[2] or 0.7, r.ready and BRIGHT[3] or 0.7, true) end
  local slots = ns.Seeds.BagSlots(r.itemID)
  if #slots > 0 then
    local where = {}
    for i, sl in ipairs(slots) do if i <= 4 then where[#where + 1] = ("bag %d slot %d"):format(sl.bag + 1, sl.slot) end end
    GameTooltip:AddLine("In your bags: " .. table.concat(where, ", ") .. (#slots > 4 and "..." or ""), 0.7, 0.7, 0.7, true)
  end
  if r.recipes and r.recipes > 0 then GameTooltip:AddLine(("Used in %d recipe%s. Click to see them."):format(r.recipes, r.recipes == 1 and "" or "s"), 0.4, 0.8, 1, true) end
  GameTooltip:AddLine("DEB never uses or plants anything: use it from your bags yourself.", 0.6, 0.6, 0.6, true)
  GameTooltip:Show()
end
local function seedClick(e) if e.row.recipes and e.row.recipes > 0 then M.Open(e.itemID) end end

local function seedRefresh()
  if not seeds.list then return end
  local SE = ns.Seeds
  local sum = SE.Summary()
  seeds.summary:SetText(sum.empty and "" or sum.text)
  seeds.list.entries = M.SeedEntries(seeds.filter)
  seeds.list.emptyText = (sum.empty or seeds.filter == "all") and SE.EMPTY or "Nothing is ready to plant right now. Click All to see every seed."
  paintToggles(seeds.toggles, seeds.filter)
  fillSlots(seeds.list)
end
function M.SetSeedFilter(f) seeds.filter = f == "ready" and "ready" or "all"; seedRefresh() end
function M.SeedFilter() return seeds.filter end

M.RegisterPane("seeds", {
  build = function(pane)
    local fs = K.fontString
    seeds.summary = fs(pane, "GameFontHighlight", 14, -(L.navTop + 4))
    seeds.summary:SetWordWrap(false); seeds.summary:SetWidth(L.width - 28 - 220)
    seeds.toggles = toggles(pane, {
      { key = "all", text = "All", w = 70, help = "Every seed, Greenhouse and Hybridizer you have." },
      { key = "ready", text = "Ready to plant", w = 124, help = "Only what you can use right now (the Greenhouse or Hybridizer is in your bags)." },
    }, L.navTop, M.SetSeedFilter)
    local note = fs(pane, "GameFontHighlight", 14, -(L.navTop + 30))
    note:SetWordWrap(false); note:SetWidth(L.width - 28); K.setColor(note, MIST)
    note:SetText("What each seed grows into is as reported by Icy Veins. Crop value uses your price source.")
    seeds.list = buildSlots(pane, "KennyDwarfExplorersBibleSeedScroll", L.listTop, L.seedRows, seedClick, seedTip, false, false)
    hookScroll(seeds.list)
  end,
  refresh = seedRefresh,
  wheel = function(d) if seeds.list then wheel(seeds.list, d) end end,
})

-- Alts ------------------------------------------------------------------------------------------
local alts = { mode = "roster", filter = "" }

-- The recipe "Who can craft" looks at: a crafted item typed in the filter box, else the row you picked in Materials,
-- else the Materials item itself when something makes it. Returns recipe or nil.
function M.CraftTarget(filter)
  filter = (filter or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if filter ~= "" then
    for _, id in ipairs(M.Search(filter, 50)) do if M.byProduct[id] then return M.byProduct[id][1] end end
    return nil
  end
  local st = M.State()
  if st.selected then return st.selected.r end
  if st.id and M.byProduct[st.id] then return M.byProduct[st.id][1] end
  if st.id and st.list[1] then return st.list[1].r end
  return nil
end

M.ALTS_EMPTY = "Log in on your other characters once and open their professions or bank so DEB can remember them."

-- { kind = "item", itemID, name, line2, right1, key } for the mode ("roster" | "craft" | "mats"), plus a context line.
function M.AltEntries(mode, filter)
  local A = ns.Alts
  local out = {}
  if not A then return out, "" end
  if mode == "roster" or mode == nil or mode == "" then
    local rows, gold = A.Roster(filter)
    for _, row in ipairs(rows) do
      local level = row.level and tostring(row.level) or "?"
      local rested = row.rested and " · rested" or ""
      out[#out + 1] = { kind = "item", name = ("%s  ·  %s"):format(row.name, level), nameColor = row.color,
        line2 = row.legacy ~= "" and (row.profs .. "  ·  " .. row.legacy) or row.profs, right1 = row.gold, right2 = row.seen .. rested, key = row.key, roster = true,
        zone = row.zone, isMe = row.isMe, charName = row.name, legacy = row.legacy }
    end
    return out, ("Realm gold: %s  ·  %s  ·  Click a character to filter Materials by their professions."):format(A.GoldText(gold), A.LegacySummary())
  end
  if mode == "mats" then
    for _, row in ipairs(A.WhoHasMats(filter)) do
      local parts = {}
      for _, h in ipairs(row.holders) do
        parts[#parts + 1] = ("%s %d%s"):format(h.name, h.bags + h.bank, (h.bags == 0 and h.bank > 0) and " (bank)" or "")
      end
      out[#out + 1] = { kind = "item", itemID = row.itemID, name = ("%s |cffffffff— %d total|r"):format(row.name, row.total),
        nameColor = GOLD, line2 = table.concat(parts, ", "), open = row.itemID }
    end
    return out, A.Status() .. "  ·  Click a row to open it in Materials."
  end
  local r = M.CraftTarget(filter)
  if not r then return out, "Pick a crafted item in Materials, or type one in the box." end
  for _, row in ipairs(A.WhoCanCraft(r)) do
    local need = r.skill and r.skill > 0 and row.skill and row.skill < r.skill
    local line2
    if need then line2 = hex(SHORT) .. ("Skill %d, needs %d"):format(row.skill, r.skill) .. "|r"
    elseif row.knows then line2 = hex(BRIGHT) .. "Can craft it" .. "|r"
    else line2 = ("Skill %s: can learn it"):format(row.skill and tostring(row.skill) or "?") end
    out[#out + 1] = { kind = "item", itemID = r.product, name = A.CraftText(row) .. (row.knows and (" " .. M.READY) or ""),
      nameColor = row.knows and GOLD or WHITE, line2 = line2, right1 = row.isMe and "|cffaaaaaa(you)|r" or "", key = row.key }
  end
  return out, ("Who can craft: %s (%s)"):format(M.Name(r.product), r.prof .. ((r.skill or 0) > 0 and (" " .. r.skill) or ""))
end

local function altsRefresh()
  if not alts.list then return end
  local A = ns.Alts
  local entries, context = M.AltEntries(alts.mode, alts.filter)
  if alts.mode ~= "roster" and (not A or #A.Characters() <= 1) then entries, context = {}, "" end
  alts.context:SetText(context or "")
  K.setColor(alts.context, (alts.mode == "craft" or alts.mode == "roster") and GOLD or MIST)
  alts.list.entries = entries
  if alts.mode == "roster" then
    alts.list.emptyText = (alts.filter ~= "" and "No character matches that filter." or "No characters recorded yet.")
  elseif not A or #A.Characters() <= 1 then alts.list.emptyText = M.ALTS_EMPTY
  elseif alts.mode == "craft" then
    local r = M.CraftTarget(alts.filter)
    alts.list.emptyText = r and ("None of your characters has %s yet."):format(r.prof) or "Pick a crafted item in Materials, or type one in the box."
  else alts.list.emptyText = (alts.filter ~= "" and "No mats match that filter." or "No mats seen on your characters yet.") end
  paintToggles(alts.toggles, alts.mode)
  fillSlots(alts.list)
end
function M.SetAltsMode(mode)
  if mode == "mats" or mode == "craft" or mode == "roster" then alts.mode = mode else alts.mode = "roster" end
  altsRefresh()
end
function M.SetAltsFilter(text) alts.filter = text or ""; altsRefresh() end
function M.AltsMode() return alts.mode end

local function altsClick(e)
  if e.open then ns.Nav.ShowTab("materials"); M.Navigate(e.open, true)
  elseif e.roster and e.key then
    if e.isMe then M.SetFilterAlt(nil) else M.SetFilterAlt(e.key) end
    M.Settings().filterMine = true
    ns.Nav.ShowTab("materials")
    if ns.Core then ns.Core.Print(e.isMe and "recipe filter: this character's professions" or ("recipe filter: " .. (e.charName or e.name) .. "'s professions")) end
  end
end
local function altsTip(e, s)
  GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
  GameTooltip:AddLine(e.name)
  if e.line2 then GameTooltip:AddLine(e.line2, 0.85, 0.85, 0.85, true) end
  if e.zone then GameTooltip:AddLine(e.zone, 0.7, 0.7, 0.7) end
  if e.roster and e.legacy and e.legacy ~= "" then GameTooltip:AddLine("Legacy: " .. e.legacy, 0.6, 0.8, 0.6, true) end
  if e.roster then GameTooltip:AddLine("Click: show this character's professions in Materials.", 0.4, 0.8, 1, true) end
  if e.open then GameTooltip:AddLine("Click: open it in Materials.", 0.4, 0.8, 1, true) end
  GameTooltip:Show()
end

M.RegisterPane("alts", {
  build = function(pane)
    local fs = K.fontString
    local box = CreateFrame("EditBox", "KennyDwarfExplorersBibleAltFilter", pane, "SearchBoxTemplate")
    box:SetSize(L.searchW, 22); box:SetPoint("TOPLEFT", 20, -L.navTop); box:SetAutoFocus(false)
    if K.isTable(box.Instructions) then box.Instructions:SetFontObject("GameFontDisable"); box.Instructions:SetText("Filter alt or item...") end
    box:HookScript("OnTextChanged", function(b) M.SetAltsFilter(b:GetText()) end)
    box:SetScript("OnEnterPressed", function(b) b:ClearFocus() end)
    alts.box = box
    alts.toggles = toggles(pane, {
      { key = "roster", text = "Roster", w = 78, help = "Every character on this realm: level, professions, Legacy milestones, gold, rested, last seen." },
      { key = "craft", text = "Who can craft", w = 118, help = "Your characters with the profession for the item picked in Materials (or typed in the box)." },
      { key = "mats", text = "Who has mats", w = 118, help = "Crafting mats on all your characters, most first." },
    }, L.navTop, M.SetAltsMode)
    alts.context = fs(pane, "GameFontNormal", 14, -(L.navTop + 30))
    alts.context:SetWordWrap(false); alts.context:SetJustifyH("LEFT"); alts.context:SetWidth(L.width - 28)
    alts.list = buildSlots(pane, "KennyDwarfExplorersBibleAltScroll", L.listTop, L.listRows, altsClick, altsTip, false, false)
    hookScroll(alts.list)
  end,
  refresh = altsRefresh,
  wheel = function(d) if alts.list then wheel(alts.list, d) end end,
})

-- Treasure --------------------------------------------------------------------------------------
local treasure = {}

-- { kind = "section", text = zone | "Opened from your bags" } then one item row per container: name, "N opened", the
-- top three things seen inside ("Copper Bar 4/10": seen in 4 of 10 openings), subzones or the lock's skill, row = entry.
function M.TreasureEntries(zone)
  local T = ns.Treasure
  local out = {}
  for _, g in ipairs(T and T.Groups(zone) or {}) do
    out[#out + 1] = { kind = "section", text = g.title, right = g.title == zone and "you are here" or "" }
    for _, e in ipairs(g.entries) do
      local top = {}
      for i, c in ipairs(T.Contents(e)) do
        if i > 3 then break end
        top[#top + 1] = ("%s %d/%d"):format(M.Name(c.id), c.seen, e.n)
      end
      local subs = {}
      for sub in pairs(e.subs) do subs[#subs + 1] = sub end
      table.sort(subs, function(a, b) if e.subs[a] ~= e.subs[b] then return e.subs[a] > e.subs[b] end return a < b end)
      local lock = e.kind == "i" and T.Lock(e.id)
      out[#out + 1] = { kind = "item", row = e, name = e.name, itemID = e.kind == "i" and e.id or nil,
        icon = e.kind == "o" and T.GENERIC_ICON or nil, right1 = ("%d opened"):format(e.n),
        line2 = #top > 0 and table.concat(top, ", ") or "nothing seen inside yet",
        right2 = lock and lock > 0 and ("Lockpicking " .. lock) or (subs[1] and (subs[1] .. (#subs > 1 and (" +" .. (#subs - 1)) or "")) or "") }
    end
  end
  return out
end

local function treasureTip(e, s)
  local r, T = e.row, ns.Treasure
  GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
  GameTooltip:AddLine(r.name)
  GameTooltip:AddLine(("Opened %d time%s%s."):format(r.n, r.n == 1 and "" or "s", r.zone ~= "" and (" in " .. r.zone) or ""), 0.85, 0.85, 0.85, true)
  local subs = {}
  for sub in pairs(r.subs) do subs[#subs + 1] = sub end
  table.sort(subs)
  if #subs > 0 then GameTooltip:AddLine("Seen at: " .. table.concat(subs, ", "), MIST[1], MIST[2], MIST[3], true) end
  local lock = r.kind == "i" and T.Lock(r.id)
  if lock and lock > 0 then GameTooltip:AddLine("Needs Lockpicking " .. lock, 0.85, 0.85, 0.85) end
  for i, c in ipairs(T.Contents(r)) do
    if i > 10 then break end
    GameTooltip:AddLine(("%s: %d of %d"):format(M.Name(c.id), c.seen, r.n), 0.7, 0.85, 0.7)
  end
  if r.kind == "i" then
    for i, line in ipairs(ns.Learn.DropLines(r.id)) do if i <= 3 then GameTooltip:AddLine(line, 0.7, 0.7, 0.7, true) end end
    for i, row in ipairs(ns.Fishing.CatchesOf(r.id)) do if i <= 2 then GameTooltip:AddLine("Fished up: " .. ns.Fishing.Text(row), 0.7, 0.7, 0.7, true) end end
  end
  GameTooltip:Show()
end

local function treasureRefresh()
  if not treasure.list then return end
  local T = ns.Treasure
  local n, zones = T.Summary()
  treasure.summary:SetText(n > 0 and ("%d container%s in %d zone%s you've opened"):format(n, n == 1 and "" or "s", zones, zones == 1 and "" or "s") or "")
  treasure.list.entries = M.TreasureEntries((ns.Where.PlayerZone()))
  treasure.list.emptyText = T.EMPTY
  fillSlots(treasure.list)
end

M.RegisterPane("treasure", {
  build = function(pane)
    local fs = K.fontString
    treasure.summary = fs(pane, "GameFontHighlight", 14, -(L.navTop + 4))
    treasure.summary:SetWordWrap(false); treasure.summary:SetWidth(L.width - 28)
    local note = fs(pane, "GameFontHighlight", 14, -(L.navTop + 30))
    note:SetWordWrap(false); note:SetWidth(L.width - 28); K.setColor(note, MIST)
    note:SetText("Built from what you and your group opened: 4/10 means seen in 4 of 10 openings.")
    treasure.list = buildSlots(pane, "KennyDwarfExplorersBibleTreasureScroll", L.listTop, L.listRows, nil, treasureTip, false, false)
    hookScroll(treasure.list)
  end,
  refresh = treasureRefresh,
  wheel = function(d) if treasure.list then wheel(treasure.list, d) end end,
})

function M.PaneLists() return { shopping = shop.list, seeds = seeds.list, alts = alts.list, treasure = treasure.list } end

-- Crafting Advisor
local U=ns.Upgrades
local gear={filter="known",slot="All slots"}
local transferColor={0.40,0.82,1}
-- Only measure and query stats for the visible rows. Keep the summary when names overflow.
local function fit(fs,base,detail)
  fs:SetText(base..detail)
  if fs.IsTruncated and fs:IsTruncated() then fs:SetText(base); return false end
  return true
end
local function decorateGear(s,e)
  s.track:SetText(ns.Tracker.Matches(e.r,e.who,gear.key) and "Stop" or "Track")
  local diff=U.Diff(e,true)
  if diff~="" and not fit(s.right1,e.right1," · "..diff) then
    local first=diff:match("^[^,]+")
    fit(s.right1,e.right1," · "..first..(first~=diff and " …" or ""))
  end
  K.setColor(s.right2,e.short>0 and SHORT or not e.who and MIST or e.move and transferColor or BRIGHT)
  if e.short==0 then return end
  local names={}
  for _,g in ipairs(e.mats) do
    if g.short>0 then names[#names+1]=g.short.."x "..M.Name(g.id) end
  end
  if not fit(s.right2,e.right2," "..table.concat(names,", ")) and #names>1 then
    fit(s.right2,e.right2," "..names[1].." …")
  end
end
local function gearTip(e,b)
  GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
  if GameTooltip.SetHyperlink and e.link then GameTooltip:SetHyperlink(e.link) else GameTooltip:AddLine(e.name) end
  local function line(s) GameTooltip:AddLine(s,0.85,0.85,0.85,true) end
  line(e.line2.." · "..e.right1)
  line(e.old and ("Replacing "..e.old.name.." (ilvl "..e.old.ilvl..")") or "Currently empty")
  line(U.Diff(e))
  if e.seen then line("Crafter last seen "..M.Ago(C.Now()-e.seen).." ago")
  else line("Tradable recipe output. No known crafter recorded.") end
  local cost,complete=0,true
  for _,g in ipairs(e.mats) do
    line(g.n.." "..M.Name(g.id).." · "..(g.short>0 and ("missing "..g.short) or "covered"))
    if g.where~="" then line(g.where) end
    if not g.trade then line("Binding unknown or restricted. Only crafter stock counted.") end
    local p=M.BuyPrice(g.id)
    if p then cost=cost+p*g.short elseif g.short>0 then complete=false end
  end
  line(complete and ("Estimated missing materials ~"..C.Money(cost)) or "Missing material prices incomplete")
  local tools=M.Tools(e.r)
  if tools then line("Tools · "..table.concat(tools,", ")) end
  line("Potential upgrade only. Verify training, equip requirements and saved bank counts.")
  line("Click for recipe · Shift-click to plan one craft in Shopping")
  line(gear.hidden and "Right-click to restore for this character." or "Right-click to hide this item for this character.")
  GameTooltip:Show()
end
local function gearClick(e)
  if C.InCombat() then return end
  if IsShiftKeyDown and IsShiftKeyDown() then U.Shop(e); return end
  M.Open(e.itemID)
  M.State().mode,M.State().advisor="made",e.r
  M.Refresh()
end
local function targets()
  local chars,pos={},1
  for _,ch in ipairs(ns.Alts.Characters()) do
    if ch.isMe or ch.mailable then
      chars[#chars+1]=ch
      if ch.key==gear.key then pos=#chars end
    end
  end
  return chars,pos
end
local function matchesGear(e)
  if gear.slot~="All slots" and gear.slot~=e.slot then return false end
  if gear.hidden then return true end
  if gear.filter=="soon" then return e.soon end
  if e.soon then return false end
  if gear.filter=="ready" then return e.rank==1 end
  if gear.filter=="missing" then return e.who and e.short>0 end
  if gear.filter=="other" then return not e.who end
  return e.who
end
local function refreshGear()
  if not gear.list then return end
  local chars,pos=targets()
  local ch=chars[pos]
  if not ch then return end
  gear.key=ch.key
  gear.target:SetText(ch.name.." · "..(ch.rec.level or "?").." >")
  gear.alert:SetText(M.Settings().upgradeAlerts==false and "Alerts off" or "Alerts on")
  U.Load()
  local rows,status=U.Rows(ch.key,nil,nil,gear.hidden)
  gear.hiddenButton:SetText(gear.hidden and "Return" or "Hidden")
  local entries={}
  for _,e in ipairs(rows) do
    if matchesGear(e) then
      e.nameColor=e.rank==1 and BRIGHT or GOLD
      entries[#entries+1]=e
    end
  end
  gear.summary:SetText(#entries..(gear.hidden and " hidden" or #entries==1 and " option" or " options").." · "..status..
    (gear.filter=="soon" and not gear.hidden and " · +"..U.Range().." lv" or ""))
  gear.list.entries=entries
  gear.list.emptyText=gear.hidden and "No hidden upgrades match this slot. Click Return to exit."
    or gear.slot~="All slots" and "No matches for this slot. Choose All slots or try another filter."
    or "No matches yet. Open professions and banks on your alts, or check Other players. Use Retry for uncached items."
  paintToggles(gear.buttons,gear.hidden and "hidden" or gear.filter)
  fillSlots(gear.list)
end
local function resetGear()
  if FauxScrollFrame_SetOffset then FauxScrollFrame_SetOffset(gear.list.scroll,0) end
  gear.menu:Hide()
  gear.list.offset=0
  refreshGear()
end
M.RegisterPane("upgrades",{
  build=function(pane)
    local function button(x,y,w,label,help,fn)
      local b=CreateFrame("Button",nil,pane,"UIPanelButtonTemplate")
      K.flatButton(b)
      b:SetSize(w,22); b:SetPoint("TOPLEFT",x,-y); b:SetText(label)
      b:SetScript("OnClick",fn); K.tip(b,{label,help})
      return b
    end
    gear.target=button(14,L.navTop,151,"Character","Cycle characters on this realm and faction.",function()
      local chars,pos=targets()
      if #chars>0 then gear.key=chars[pos%#chars+1].key; resetGear() end
    end)
    gear.buttons=toggles(pane,{
      {key="known",text="Known",w=75,help="Current upgrades known by you or your alts."},
      {key="ready",text="Ready",w=70,help="All materials recorded in the crafter's bags. Check tools and cooldowns."},
      {key="missing",text="Missing",w=76,help="Known recipes missing materials."},
      {key="other",text="Other players",w=114,help="Tradable crafts with no recorded crafter."},
      {key="soon",text="Upcoming",w=94,help="Future levels. Set the range with /deb upgrades 0-10."},
    },L.navTop,function(k) gear.filter=k; gear.hidden=false; resetGear() end)
    gear.menu=CreateFrame("Frame",nil,pane)
    gear.menu:SetFrameStrata("DIALOG")
    gear.menu:SetSize(432,104); gear.menu:SetPoint("TOPLEFT",14,-L.listTop)
    gear.menu:EnableMouse(true)
    local bg=gear.menu:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(SLATE.card[1],SLATE.card[2],SLATE.card[3],1)
    gear.menu:Hide()
    pane:HookScript("OnHide",function() gear.menu:Hide() end)
    gear.slotButton=button(14,L.navTop+25,110,gear.slot,"Filter by equipment slot.",function()
      gear.menu:SetShown(not gear.menu:IsShown())
    end)
    for i,label in ipairs({"All slots","Head","Neck","Shoulders","Back","Chest","Wrists","Hands",
      "Waist","Legs","Feet","Ring","Trinket","Main hand","Off hand","Ranged"}) do
      local choice=CreateFrame("Button",nil,gear.menu,"UIPanelButtonTemplate")
      K.flatButton(choice)
      choice:SetSize(106,24); choice:SetPoint("TOPLEFT",1+108*((i-1)%4),-1-26*math.floor((i-1)/4))
      choice:SetText(label)
      choice:SetScript("OnClick",function() gear.slot=label; gear.slotButton:SetText(label); resetGear() end)
    end
    gear.hiddenButton=button(128,L.navTop+25,80,"Hidden","View hidden items for this character. Right-click one to restore it.",function()
      gear.hidden=not gear.hidden; resetGear()
    end)
    local hint=K.fontString(pane,"GameFontHighlight",221,-(L.navTop+30))
    hint:SetText("Right-click an item to hide or restore")
    K.setColor(hint,MIST)
    gear.summary=K.fontString(pane,"GameFontHighlight",14,-(L.navTop+54))
    gear.summary:SetWidth(620); gear.summary:SetJustifyH("LEFT"); gear.summary:SetWordWrap(false)
    gear.alert=button(471,L.navTop+25,99,"Alerts","Toggle chat suggestions.",function()
      U.Command(M.Settings().upgradeAlerts==false and "on" or "off"); refreshGear()
    end)
    button(576,L.navTop+25,70,"Retry","Refresh equipment and retry missing item data.",function()
      U.Snapshot(); U.Load(true); resetGear()
    end)
    gear.list=buildSlots(pane,"KennyDwarfExplorersBibleGearScroll",L.listTop+26,L.listRows-1,gearClick,gearTip,false,false)
    gear.list.decorate=decorateGear
    for _,s in ipairs(gear.list.slots) do
      s.name:SetWidth(ROW_W-60-288)
      s.line2:SetWidth(ROW_W-60-288)
      for i,field in ipairs({s.right1,s.right2}) do
        field:ClearAllPoints(); field:SetPoint("TOPRIGHT",-66,i==1 and -5 or -22)
        field:SetWidth(230)
      end
      s.track=CreateFrame("Button",nil,s,"UIPanelButtonTemplate")
      K.flatButton(s.track)
      s.track:SetSize(56,22); s.track:SetPoint("RIGHT",-4,0)
      K.tip(s.track,{"Track materials","Pin this craft across your faction on this realm. Replaces your current target. Stop clears it."})
      s.track:SetScript("OnClick",function()
        local e=s.entry
        if not e then return end
        if ns.Tracker.Matches(e.r,e.who,gear.key) then ns.Tracker.Command("stop")
        else ns.Tracker.Pin(e.r,e.who,gear.key) end
      end)
      s:RegisterForClicks("LeftButtonUp","RightButtonUp")
      s:SetScript("OnClick",function(b,mouse)
        if not b.entry or C.InCombat() then return end
        if mouse=="RightButton" then
          U.SetHidden(gear.key,b.entry.itemID,not gear.hidden)
          if GameTooltip then GameTooltip:Hide() end
          refreshGear()
        else gearClick(b.entry) end
      end)
    end
    hookScroll(gear.list)
  end,
  refresh=refreshGear,
  wheel=function(d) if gear.list then wheel(gear.list,d) end end,
})

-- Alt Needs is a planning view. An unlearned pattern must never trigger a craft alert.
local needs={mode="gear",ahead=0}
local function makers()
  local list,crafts={},{}
  for _,r in ipairs(M.recipes) do crafts[r.prof]=true end
  for _,ch in ipairs(ns.Alts.Characters()) do
    if ch.isMe or ch.mailable then
      for prof,skill in pairs(ch.skills) do
        if crafts[prof] and type(skill)=="number" and ns.Alts.CanUseProf(ch.rec,prof) then
          list[#list+1]={name=ch.name,key=ch.key,prof=prof,skill=skill,rec=ch.rec,isMe=ch.isMe}
        end
      end
    end
  end
  table.sort(list,function(a,b)
    if a.isMe~=b.isMe then return b.isMe end
    if a.name~=b.name then return a.name<b.name end
    return a.prof<b.prof
  end)
  return list
end

local function pattern(r)
  local best
  for _,id in ipairs(ns.Learn.ItemsFor(r.spell)) do
    local _,req=ns.Learn.Teaches(id)
    if req and req>0 and (not best or req<best) then best=req end
  end
  return best and ("Pattern · skill "..best) or "Check training"
end

local function skillRows(maker)
  local out={}
  for _,r in ipairs(M.recipes) do
    if r.prof==maker.prof and #r.reagents>0 and U.Knows(maker.rec,r) and not M.IsHidden(r.product) then
      local chance=ns.Planner.SkillChance(r,maker.skill)
      if chance and chance>0 then
        local cost=0
        for _,g in ipairs(r.reagents) do
          local price=M.BuyPrice(g.id)
          if not price then cost=nil; break end
          cost=cost+price*g.n
        end
        local per=cost and math.floor(cost/chance+0.5)
        out[#out+1]={kind="item",r=r,itemID=r.product,name=M.Name(r.product),per=per,chance=chance,
          line2=("~%d%% skill-up · Yellow %d · Grey %d"):format(math.floor(chance*100+0.5),r.skill,r.grey),
          right1=per and ("~"..C.Money(per).."/point") or "Price incomplete",right2="Known recipe"}
      end
    end
  end
  table.sort(out,function(a,b)
    if (a.per or math.huge)~=(b.per or math.huge) then return (a.per or math.huge)<(b.per or math.huge) end
    if a.chance~=b.chance then return a.chance>b.chance end
    return a.itemID<b.itemID
  end)
  return out
end
local function refreshNeeds()
  local list=needs.list
  if not list or C.InCombat() then return end
  local chars=targets()
  local options=makers()
  local saved=ns.Tracker.Goal()
  local target,maker=chars[1],options[1]
  for _,ch in ipairs(chars) do
    if ch.key==(needs.targetKey or (saved and saved.target)) then target=ch end
  end
  for _,v in ipairs(options) do
    if v.key==(needs.makerKey or (saved and saved.who)) and v.prof==(needs.prof or (saved and saved.prof)) then maker=v end
  end
  needs.toggle:SetText(saved and not saved.paused and "Tracker on" or "Tracker off")
  needs.title:SetText(saved and ("Tracked · "..M.Name(saved.product)) or "Choose a craft to track")
  needs.modeButton:SetText(needs.mode=="gear" and "Gear" or "Skill-ups")
  needs.recipient:SetText(target and ("For "..target.name.." >") or "Recipient")
  needs.crafter:SetText(maker and (maker.name.." · "..maker.prof.." "..maker.skill.." >") or "Open professions on alts")
  needs.level:SetText("+"..needs.ahead.." lv")
  needs.level:SetShown(needs.mode=="gear")
  needs.recipient:SetShown(needs.mode=="gear")
  list.entries={}
  list.emptyText="Open a crafting profession on your alt to record skills and recipes."
  needs.status:SetText("")
  if maker and target then
    needs.targetKey,needs.makerKey,needs.prof=target.key,maker.key,maker.prof
    local level=maker.rec.level
    local cap=maker.rec.skillsMax and maker.rec.skillsMax[maker.prof]
    local gate=maker.prof=="Leatherworking" and maker.skill>=125 and maker.skill<=150 and (not cap or cap==150) and
      (level and level<20 and " · Expert at level 20" or " · Check Expert training") or (cap and maker.skill>=cap and " · At cap" or "")
    local prefix=maker.name.." Lv "..(level or "?")..gate
    if needs.mode=="gear" then
      U.Load()
      local rows,status=U.Rows(target.key,needs.ahead,false,false,maker)
      for _,e in ipairs(rows) do
        e.line2=e.slot.." · "..(e.learned and "Known recipe" or pattern(e.r))
        e.nameColor=e.learned and BRIGHT or GOLD
        if not e.learned and e.short==0 then e.right2="Mats covered" end
      end
      list.entries=rows
      list.emptyText="No matching upgrades. Try a different crafter, recipient or level range."
      needs.status:SetText(prefix.." · "..target.name.." through Lv "..((target.rec.level or 0)+needs.ahead).." · "..status)
    else
      list.entries=skillRows(maker)
      needs.status:SetText(prefix.." · Estimated cost per point after training.")
      list.emptyText="No recorded skill-ups. Open the unfiltered profession window or learn a new recipe."
    end
    for _,e in ipairs(list.entries) do
      e.forKey=needs.mode=="gear" and target.key or maker.key
      e.makerKey=maker.key
      if ns.Tracker.Matches(e.r,e.makerKey,e.forKey) then e.name="> "..e.name end
    end
  end
  fillSlots(list)
end
local function resetNeeds()
  if FauxScrollFrame_SetOffset then FauxScrollFrame_SetOffset(needs.list.scroll,0) end
  needs.list.offset=0
  refreshNeeds()
end
local function needTip(e,b)
  if C.InCombat() then return end
  GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
  GameTooltip:AddLine(M.Name(e.itemID))
  GameTooltip:AddLine(e.line2)
  local mats=U.Requirements(e.r,e.makerKey)
  for _,g in ipairs(mats or {}) do
    GameTooltip:AddLine(("%s · %d/%d"):format(M.Name(g.id),g.n-g.short,g.n),1,1,1)
    if g.where~="" then GameTooltip:AddLine(g.where,0.7,0.8,1,true) end
  end
  if not e.learned and not e.chance then
    GameTooltip:AddLine("Planned only. Check the recipe and profession rank before crafting.",1,0.8,0.2,true)
    if e.r.spell then ns.Learn.AddRecipeLines(GameTooltip,e.r) end
  end
  GameTooltip:AddLine("Click to replace your tracked craft.")
  GameTooltip:Show()
end
M.RegisterPane("needs",{
  build=function(pane)
    local function button(x,y,w,title,help,fn)
      local b=CreateFrame("Button",nil,pane,"UIPanelButtonTemplate")
      K.flatButton(b)
      b:SetPoint("TOPLEFT",x,-y); b:SetSize(w,22); b:SetText(title)
      K.tip(b,{title,help})
      b:SetScript("OnClick",function() if not C.InCombat() then fn() end end)
      return b
    end
    needs.crafter=button(14,72,239,"Crafter","Cycle characters and professions.",function()
      local options=makers()
      for i,v in ipairs(options) do
        if v.key==needs.makerKey and v.prof==needs.prof then
          local nextMaker=options[i%#options+1]
          needs.makerKey,needs.prof=nextMaker.key,nextMaker.prof
          break
        end
      end
      resetNeeds()
    end)
    needs.recipient=button(257,72,131,"Recipient","Cycle characters who will wear the gear.",function()
      local chars=targets()
      for i,ch in ipairs(chars) do
        if ch.key==needs.targetKey then needs.targetKey=chars[i%#chars+1].key; break end
      end
      resetNeeds()
    end)
    needs.level=button(392,72,62,"Levels","Include gear for the recipient's next 0–10 levels.",function()
      needs.ahead=(needs.ahead+1)%11; resetNeeds()
    end)
    needs.modeButton=button(458,72,80,"Gear","Switch between gear planning and known profession skill-ups.",function()
      needs.mode=needs.mode=="gear" and "skills" or "gear"; resetNeeds()
    end)
    needs.toggle=button(542,72,104,"Tracker","Show or hide your checklist without clearing it.",function()
      local g=ns.Tracker.Goal()
      ns.Tracker.Command(g and not g.paused and "off" or "on")
    end)
    needs.status=K.fontString(pane,"GameFontHighlight",14,-100)
    needs.title=K.fontString(pane,"GameFontNormal",14,-119)
    for _,f in ipairs({needs.status,needs.title}) do f:SetWidth(628); f:SetWordWrap(false) end
    needs.list=buildSlots(pane,"KennyDwarfExplorersBibleNeedsScroll",144,12,function(e)
      ns.Tracker.Pin(e.r,e.makerKey,e.forKey)
    end,needTip,false,false)
    hookScroll(needs.list)
  end,
  refresh=refreshNeeds,
  wheel=function(d) if needs.list then wheel(needs.list,d) end end,
})

-- Dungeon gear uses the same fixed-height list and palette as the other panes.
if ns.Dungeons then
  local P=ns.Dungeons
  local d={mode="Levelling",filter="Upgrades",slot="All slots",zone="All dungeons"}
  local function cycle(options,current,step)
    for i,v in ipairs(options) do
      if v==current then return options[(i-1+step)%#options+1] end
    end
    return options[1]
  end
  local function characters()
    local options,chars={},{}
    for _,ch in ipairs(ns.Alts.Characters()) do
      if (ch.isMe or ch.mailable) and P.profiles[ch.rec.class] then
        options[#options+1]=ch.key
        chars[ch.key]=ch
      end
    end
    for _,class in ipairs(P.classes) do
      options[#options+1]=class
      chars[class]={name=class,rec={class=class,level=19}}
    end
    return options,chars
  end
  local B=ns.Budget
  local function budget()
    d.mode,d.filter,d.zone,d.slot,d.level="Levelling","Budget","All dungeons","All slots",nil
  end
  local function tip(e,b)
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    if GameTooltip.SetHyperlink and e.link then GameTooltip:SetHyperlink(e.link) else GameTooltip:AddLine(e.name) end
    local function line(t) GameTooltip:AddLine(t,.9,.84,.66,true) end
    line(e.zone.." · "..e.line2)
    local s=e.source
    if s.seen then
      line(("Community sample · %d/%d opened%s"):format(s.seen,s.n,
        s.n>=20 and (" (~%.1f%%)"):format(100*s.seen/s.n) or " · small sample"))
    end
    if s.entry==0 then line("Entrance level unconfirmed.") end
    if e.old then line("Compared with "..e.old.name); line(U.Diff(e)) end
    if e.gain then line(("%+.1f weighted points · %s · %s"):format(e.gain,d.profile,d.mode)) end
    if e.check then line(e.check) end
    local r=e.nextItem
    if P.Status():find("uncached") then line("Partial data. Longevity bonus paused until Retry succeeds.") end
    if r then line((e.span==0 and "Alternative" or "Next known upgrade").." · L"..r.level.." "..r.name.." · "..r.zone)
    else line("No known 10% step up. Lifespan unknown.") end
    local pick,target=B.Options(e,d.rec,d.profile,d.mode)
    if pick then
      local skip=B.Skip(e,pick)
      if d.filter=="Budget" and skip then line(skip)
      else
        line((pick.cost and "Lowest known · " or "Simple option · ")..B.Describe(pick))
        if not pick.scroll then line(pick.parts) end
        if d.filter~="Budget" and target and target~=pick then line("Build option · "..B.Describe(target)) end
        if d.filter=="Budget" and d.rec==M.Char() and pick.cost and pick.cost>0 then
          line("Shift-click to add this enchant to Shopping.")
        end
        line("Estimates exclude tips. Verify prices, stock and enchant requirements.")
      end
    end
    line("Estimate only. Check procs, training, quest access and group difficulty.")
    line(d.pins[e.itemID] and "Click to unpin." or "Click to pin for this character or preview.")
    GameTooltip:Show()
  end
  local function refresh()
    if not d.list or C.InCombat() then return end
    local options,chars=characters()
    if not chars[d.key] then d.key=options[1] end
    local ch=chars[d.key]
    d.rec=ch.rec

    if B.open or P.request then d.menu:Hide() end
    if B.open then
      if d.key~=M.CharKey() and chars[M.CharKey()] then
        d.key=M.CharKey()
        ch=chars[d.key]
        d.rec=ch.rec
        d.profile=nil
      end
      budget()
      B.open=nil
    end
    local profiles=P.profiles[d.rec.class]
    local saved=M.Settings().dungeonProfiles or {}
    d.profile=profiles[1]
    for _,name in ipairs(profiles) do
      if name==saved[d.key] then d.profile=name end
    end
    if P.request then
      if d.filter=="Budget" then d.filter="Upgrades" end
      d.level=P.request; P.request=nil
    end
    local level=d.level or d.rec.level or 1
    if d.mode=="PvP" and not d.level then level=math.min(60,math.max(19,math.floor(level/10)*10+9)) end
    d.target:SetText(ch.name)
    d.build:SetText(d.profile)
    d.activity:SetText(d.mode)
    d.cap:SetText((d.level and "L" or "Auto ")..level)
    d.view:SetText(d.filter)
    d.where:SetText(d.zone)
    d.part:SetText(d.slot)
    local settings=M.Settings()
    settings.dungeonPins=settings.dungeonPins or {}
    settings.dungeonPins[d.key]=settings.dungeonPins[d.key] or {}
    d.pins=settings.dungeonPins[d.key]
    P.Load()
    local rows,status=P.Plan(d.rec,d.profile,d.mode,level,nil,nil,d.filter=="Budget")
    local slot=d.slot~="All slots" and d.slot or nil
    local zone=d.zone~="All dungeons" and d.zone or nil
    local cheap=d.filter=="Budget"
    local groups=cheap and B.Run(rows,slot,zone) or P.Groups(rows,d.filter,slot,d.pins,zone)
    local entries={}
    for _,g in ipairs(groups) do
      local title=cheap and not g.rows[1].have and ("Run next · "..g.zone) or g.zone
      entries[#entries+1]={kind="section",text=title,right=g.n.." upgrade slots · "..#g.rows.." items"}
      for _,e in ipairs(g.rows) do
        if cheap then
          local q=B.Options(e,d.rec,d.profile,d.mode)
          local skip=B.Skip(e,q)
          e.line2=e.slot.." · "..e.source.boss.." · "..(skip or B.Describe(q))
        end
        if d.pins[e.itemID] then e.name="* "..e.name end
        e.nameColor=d.pins[e.itemID] and GOLD or e.have and MIST or BRIGHT
        entries[#entries+1]=e
      end
    end
    if cheap then
      d.summary:SetText("Balling on a Budget · "..(B.Cap()/100).."s per enchant · "..status.." · Tips extra")
    else d.summary:SetText(#groups.." dungeons · "..status.." · "..d.rec.class.." · Estimates, not guaranteed BiS") end
    d.list.entries=entries
    d.list.emptyText=status:find("^Loading") and "Checking equipment and dungeon sources..."
      or (d.filter=="Pinned" and "No pins match. Click an item in Upgrades or All to pin it, then choose My pins.")
      or (cheap and "No clear budget upgrade. Keep levelling or try All for other options.")
      or "No results yet. Try All, clear the slot or increase the target level."
    fillSlots(d.list)
  end
  local function reset()
    d.menu:Hide()
    if FauxScrollFrame_SetOffset then FauxScrollFrame_SetOffset(d.list.scroll,0) end
    d.list.offset=0
    refresh()
  end
  M.RegisterPane("dungeons",{
    build=function(pane)
      local function button(x,y,w,label,help,fn)
        local b=CreateFrame("Button",nil,pane,"UIPanelButtonTemplate")
        K.flatButton(b)
        b:SetPoint("TOPLEFT",x,-y); b:SetSize(w,22); b:SetText(label)
        b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b:SetScript("OnClick",function(_,mouse)
          if C.InCombat() then return end
          if fn(mouse=="RightButton" and -1 or 1) then return end
          reset()
        end)
        K.tip(b,{label,help})
        return b
      end
      -- Shared picker, paginated for characters and newly observed zones.
      local menu=CreateFrame("Frame",nil,pane)
      d.menu=menu
      menu:Hide(); menu:EnableMouse(true)
      menu:SetFrameStrata("DIALOG")
      menu:SetSize(632,372); menu:SetPoint("TOPLEFT",14,-121)
      local bg=menu:CreateTexture(nil,"BACKGROUND")
      bg:SetAllPoints(); bg:SetColorTexture(SLATE.card[1],SLATE.card[2],SLATE.card[3],1)
      pane:HookScript("OnHide",function() menu:Hide() end)
      local cells,page,choices,field={},1,{},nil
      local function paint()
        for i,b in ipairs(cells) do
          local v=choices[(page-1)*24+i]
          b:SetShown(v~=nil)
          if v then b:SetText((v.key==d[field] and "* " or "")..v.name) end
        end
      end
      local function menuButton(x,y,w,label,fn)
        local b=CreateFrame("Button",nil,menu,"UIPanelButtonTemplate")
        K.flatButton(b)
        b:SetSize(w,24); b:SetPoint("TOPLEFT",x,-y)
        b:SetText(label); b:SetScript("OnClick",fn)
        return b
      end
      for i=1,24 do
        cells[i]=menuButton(8+309*((i-1)%2),8+27*math.floor((i-1)/2),307,"",function()
          if C.InCombat() then return end
          local choice=choices[(page-1)*24+i]
          if not choice then return end
          d[field]=choice.key
          if field=="key" then d.level=nil end
          reset()
        end)
      end
      local prev=menuButton(8,338,100,"Previous",function()
        page=page>1 and page-1 or math.ceil(#choices/24); paint()
      end)
      local more=menuButton(110,338,100,"Next",function()
        page=page%math.ceil(#choices/24)+1; paint()
      end)
      menuButton(524,338,100,"Close",function() menu:Hide() end)
      local function choose(key,values,chars)
        if field==key and menu:IsShown() then menu:Hide(); return true end
        field,page,choices=key,1,{}
        for i,value in ipairs(values) do
          local ch=chars and chars[value]
          local name=value
          if ch then
            name=ch.key and (ch.name.." · "..ch.rec.class.." · L"..(ch.rec.level or "?")) or ("Preview · "..value)
          end
          choices[i]={key=value,name=name}
          if value==d[key] then page=math.ceil(i/24) end
        end
        more:SetShown(#choices>24); prev:SetShown(#choices>24)
        paint(); menu:Show()
        return true
      end
      d.target=button(14,72,129,"Character","Choose a character or class preview. Right-click for the previous character.",function(step)
        if step==1 then return choose("key",characters()) end
        d.key=cycle(characters(),d.key,step)
        d.level=nil
      end)
      d.build=button(145,72,136,"Build","Choose a role or specialisation.",function(step)
        d.profile=cycle(P.profiles[d.rec.class],d.profile,step)
        local settings=M.Settings()
        settings.dungeonProfiles=settings.dungeonProfiles or {}
        settings.dungeonProfiles[d.key]=d.profile
      end)
      d.activity=button(283,72,99,"Activity","PvP values survival. Levelling rewards longer use. PvE favours role stats.",function(step)
        if d.filter=="Budget" then d.filter="Upgrades" end
        d.mode=cycle({"Levelling","PvE","PvP"},d.mode,step)
      end)
      d.cap=button(384,72,81,"Level","Auto follows your level or PvP bracket. Use /deb twink 24 for an exact level.",function(step)
        local cap=cycle({0,19,29,39,49,59,60},d.level or 0,step)
        d.level=cap~=0 and cap or nil
      end)
      d.view=button(467,72,107,"View","Top slots selects one upgrade per slot. All includes unscored effects.",function(step)
        d.filter=cycle({"Upgrades","Top slots","All","Owned","Pinned","Budget"},d.filter,step)
        if d.filter=="Budget" then budget() end
      end)
      button(576,72,69,"Retry","Refresh equipment and reload item data.",function() U.Snapshot(); P.Load(true) end)
      d.where=button(14,97,198,"Dungeon","Choose a dungeon or click a heading to focus it.",function(step)
        local zones={}
        for z in pairs(ns.DungeonData) do zones[#zones+1]=z end
        for _,v in pairs(M.Settings().dungeonFinds or {}) do
          if not ns.DungeonData[v.zone] then
            local found=false
            for _,z in ipairs(zones) do if z==v.zone then found=true end end
            if not found then zones[#zones+1]=v.zone end
          end
        end
        table.sort(zones)
        table.insert(zones,1,"All dungeons")
        if step==1 then return choose("zone",zones) end
        d.zone=cycle(zones,d.zone,step)
      end)
      d.part=button(214,97,102,"Slot","Choose an equipment slot.",function(step)
        local slots={"All slots","Head","Neck","Shoulders","Back","Chest","Wrists","Hands",
          "Waist","Legs","Feet","Ring","Trinket","Main hand","Off hand","Ranged"}
        if step==1 then return choose("slot",slots) end
        d.slot=cycle(slots,d.slot,step)
      end)
      button(318,97,99,"Clear filters","Show upgrades for all slots and dungeons.",function()
        d.zone,d.slot,d.filter="All dungeons","All slots","Upgrades"
      end)
      button(419,97,77,"My pins","Show saved targets within the level and class restrictions.",function()
        d.zone,d.slot,d.filter="All dungeons","All slots","Pinned"
      end)
      button(498,97,147,"Balling on a Budget","Level with owned gear and one dungeon. Set a per-enchant cap with /deb budget 25 (silver).",budget)
      d.summary=K.fontString(pane,"GameFontHighlight",14,-124)
      d.summary:SetWidth(628); d.summary:SetJustifyH("LEFT"); d.summary:SetWordWrap(false)
      d.list=buildSlots(pane,"KennyDwarfExplorersBibleDungeonScroll",144,12,function(e)
        if C.InCombat() then return end
        if e.itemID then
          if d.filter=="Budget" and IsShiftKeyDown and IsShiftKeyDown() then
            local q=B.Options(e,d.rec,d.profile,d.mode)
            if d.rec==M.Char() and not B.Skip(e,q) then B.Shop(q) end
            return
          end
          d.pins[e.itemID]=not d.pins[e.itemID] or nil
          refresh()
        else
          if d.filter=="Budget" then return end
          d.zone=d.zone==e.text and "All dungeons" or e.text
          reset()
        end
      end,tip,false,false)
      hookScroll(d.list)
    end,
    refresh=refresh,
    wheel=function(delta) if d.list then wheel(d.list,delta) end end,
  })
end
