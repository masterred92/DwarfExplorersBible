-- Nav.lua: the window's eight tabs (Materials | Shopping | Seeds | Alts | Treasure | Upgrades | Alt Needs) and their slash commands. The window code
-- registers a handler with Nav.RegisterTabHandler(fn(tab)); Nav.ShowTab(tab) records the tab, opens the window and
-- calls every handler. Until a handler is registered, the slash commands open the Materials window and print a
-- one-line summary of the tab in chat.
local _, ns = ...
local C, Core = ns.Compat, ns.Core
local N = {}
ns.Nav = N
local RM = ns.RM

N.TABS = { "materials", "shopping", "seeds", "alts", "treasure", "upgrades", "needs", "dungeons" }
N.TITLES = { materials = "Materials", shopping = "Shopping", seeds = "Seeds", alts = "Alts", treasure = "Treasure", upgrades = "Upgrades", needs = "Alt Needs", dungeons = "Dungeons" }
N.SLASH = { materials = "materials", shop = "shopping", shopping = "shopping", seeds = "seeds", alts = "alts", treasure = "treasure", upgrades = "upgrades", needs = "needs", dungeons = "dungeons", twink = "dungeons", budget = "dungeons" }

local current = "materials"
local handlers = {}

function N.IsTab(tab) return N.TITLES[tab] ~= nil end
function N.CurrentTab() return current end

-- fn(tab, arg) is called on every ShowTab, after the window is open. Returns fn so it can be unregistered.
function N.RegisterTabHandler(fn)
  if type(fn) == "function" then handlers[#handlers + 1] = fn end
  return fn
end

function N.UnregisterTabHandler(fn)
  for i = #handlers, 1, -1 do if handlers[i] == fn then table.remove(handlers, i) end end
end

function N.HasHandlers() return #handlers > 0 end

function N.ShowTab(tab, arg)
  if not N.IsTab(tab) then return false end
  current = tab
  if RM.Open then RM.Open() end
  for _, fn in ipairs(handlers) do Core.SafeCall("tab " .. tab, fn, tab, arg) end
  return true
end

-- One line per tab for chat, used until the window shows the tab itself.
function N.Summary(tab)
  if tab == "shopping" then
    local S = ns.Shopping
    if S.Count() == 0 then return "Shopping list is empty. Add a recipe's missing mats from its row, or /deb shop <item> [count]." end
    local s = S.Sections()
    local groups = #s.vendor.groups
    return ("Shopping: %d item(s) · Vendor %s (%d vendor(s)) · Grab from Alt %d · AH %s%s"):format(S.Count(),
      C.Money(s.vendor.subtotal), groups, #s.alt.rows, C.Money(s.ah.subtotal), s.incomplete and " + unpriced" or "")
  elseif tab == "seeds" then
    local sum = ns.Seeds.Summary()
    return sum.empty and ns.Seeds.EMPTY or sum.text
  elseif tab == "alts" then
    return ns.Alts.Status()
  elseif tab == "treasure" then
    local n, zones = ns.Treasure.Summary()
    return n == 0 and ns.Treasure.EMPTY or ("Treasure: %d container%s remembered, %d zone%s."):format(n, n == 1 and "" or "s", zones, zones == 1 and "" or "s")
  end
  return nil
end

function N.Slash(word, arg)
  local tab = N.SLASH[word]
  arg = arg or ""
  if tab=="needs" and (arg=="on" or arg=="off") then ns.Tracker.Command(arg); return true end
  if tab == "upgrades" and arg ~= "" then return ns.Upgrades.Command(arg) end
  if tab == "shopping" and arg ~= "" then
    local S = ns.Shopping
    local lc = arg:lower()
    if lc == "clear" then Core.Print(("cleared %d item(s) from the shopping list"):format(S.ClearAll())); return true
    elseif lc == "cleardone" or lc == "clear done" then Core.Print(("cleared %d done item(s)"):format(S.ClearDone())); return true end
    local what, n = arg:match("^(.-)%s+(%d+)$")
    local id = RM.ParseItem(what or arg)
    if id then
      local ok = S.AddItem(id, tonumber(n) or 1, "manual")
      Core.Print(ok and ("added %s x%d to the shopping list"):format(RM.Name(id), tonumber(n) or 1) or "shopping list is full (60 items)")
    else
      Core.Print("unknown item '" .. arg .. "'. /deb shop <item> [count] | clear | cleardone")
    end
    return true
  end
  if word=="budget" and ns.Budget then
    if arg~="" then
      if not arg:match("^%d+$") or tonumber(arg)>100000 then
        Core.Print("/deb budget [0-100000 silver]"); return true
      end
      RM.Settings().budgetSilver=tonumber(arg)
    end
    ns.Budget.open=true
  elseif tab=="dungeons" and ns.Dungeons then
    local n=tonumber(arg)
    if arg~="" and (not n or n<1 or n>60 or n~=math.floor(n)) then
      Core.Print("/deb dungeons [1-60]"); return true
    end
    ns.Dungeons.request=n
  end
  N.ShowTab(tab, arg)
  if not N.HasHandlers() then
    local line = N.Summary(tab)
    if line then Core.Print(line) end
  end
  return true
end
