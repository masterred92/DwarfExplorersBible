# DEB public addon API (version 1)

Optional integration for any Forever addon. Add `DwarfExplorersBible` to your TOC OptionalDeps if desired. Check availability after PLAYER_LOGIN or at the point of use. No hard dependency is required.

```lua
local api = _G.DEB_API
if api and api.version == 1 and api.IsReady() and api.HasItem(itemID) then
    api.OpenItem(itemID)
end
```

Use dot calls, not colon calls. Item arguments accept positive integer IDs, numeric strings or item links. Coverage is currently crafting reagent, product and camp indexes, not every game item.

| Function | Result |
| --- | --- |
| IsReady() | Boolean |
| HasItem(item) | Boolean |
| OpenItem(item) | true on success; false and reason (unavailable or combat) otherwise |
| GetItemSummary(item) | itemID, name, usedIn and producedBy fields; nil if unavailable |
| GetRecipesUsing(item) | Detached array of recipe records |
| GetRecipesProducing(item) | Detached array of recipe records |
| RegisterIntegration(name, options) | Boolean; optional handlesAltClick=true |
| UnregisterIntegration(name) | Boolean |
| GetIntegrations() | Detached map of names to Alt-click ownership requests |

Recipe records are snapshots of current DEB recipe records; consumers should tolerate additional fields. Do not mutate DEB internals. Unknown items return empty recipe arrays.

## Shortcut ownership

Only register handlesAltClick when your addon actually offers an alternative DEB lookup action. Register after DEB loads, and unregister when disabling the integration.

```lua
local api = _G.DEB_API
if api and api.version == 1 then
    api.RegisterIntegration("YourAddon", { handlesAltClick = true })
end
```

In auto mode any registered ownership request suppresses DEB's own Alt-click hook. This does not install a handler in your addon. Your own interface should call OpenItem on user action. Registration lasts for the current UI session. Players can override with /deb integration standalone, restore /deb integration auto, inspect /deb integration status, or toggle the original shortcut with /deb altclick. No saved-variable schema change.

OpenItem refuses combat requests. No network service or external dependency is required.
