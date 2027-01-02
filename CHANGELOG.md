# Changelog

All changes made by the AdiBags Forever port, relative to upstream AdiBags
(<https://github.com/AdiAddons/AdiBags>, commit `10808e8`, v1.10.29).
Dates are in ISO format.

## v1.0 (unreleased)

Changes by Vichaoss from 2026-12-26 on, on top of DocCr0c's port (the entries under "The port").

- With an addon that brings LibFrameBroker (0.4 or later), such as FrameBroker, the library places the bag and bank windows: they can be arranged with the windows of other addons, and other addons can hang frames from them. Spots stay in AdiBags' own settings; without the library nothing changes.
- Gear that is not soulbound yet has its own section, "BoE", and gear whose look is missing from your Collections another, "BoE, new look". The same look from another item counts as collected. Both follow at once when an item becomes soulbound or a look is collected. Can be turned off under Filters, Gear that is not soulbound. The idea comes from another GPL-3 port, "AdiBagsForever" by Blackiron (v0.1.10); the code is new.
- Items that Scrap (2, the current version) sells as junk go to the Junk section, whether you tagged them or its own rules did, and move as soon as the tag changes. This is a filter of its own, "Scrap integration", listed when Scrap is on; it replaces the code for the old Scrap in the Junk filter. Items on the Junk filter's exclude list stay out.
- With the compact layout on, sections could end up out of place with an error ("Cannot anchor to a region dependent on it") when a change in the bags moved another section to the front.
- Bank: AdiBags no longer replaces the methods of Blizzard's bank window. They ran as addon code inside Blizzard's window manager, which can get later windows or clicks blocked.
- Emptying a bag (right-click its icon) no longer swaps its items for different ones in the other bags.
- Bags redraw once per batch of changes instead of once per changed bag.
- Bags AdiBags does not show, like the keyring, open and close with the game's own function.
- An item dropped on an empty part of the window goes straight to a free slot, without running Blizzard's click code as an addon.
- Dropping an item on a section title reaches the modules that handle it.
- The "Bag Lag Fix" experiment is no longer switched on at random for 1% of players. It is still in the options.
- Trade goods have a section per profession (Tailoring, Blacksmithing, Cooking...): the one that crafts the item or, when none does, the one with the most recipes for it, from the recipes in the game. Elemental goods, which most professions use, stay together. Can be turned off under Filters, Item category.
- Items the game had not loaded yet lost their section and quality border, for example at a vendor, and did not get them back. They now keep what was known and update once the game has loaded them.
- Items loading while a section was being sorted could stop the bags from filling ("invalid order function for sorting"). Each item now counts the same for a whole sort: items still loading go last until their data arrives, equipment goes before other items in a section that mixes them, and ties keep a fixed order. An error in one section no longer leaves its items in the next.
- Sorting the bank, or the bags while at the bank, no longer leaves slots showing the icon, border and item level of the item they held before, under the section of the new one.
- Updating AdiBags while the game runs no longer breaks sections when the update adds a file.
- Consumables have a section per kind: food, drink, potions, elixirs, flasks, scrolls, bandages, weapon buffs (sharpening stones, oils, poisons) and the other groups of the game. Can be turned off under Filters, Item category.
- Section titles read "Group (Subgroup)", such as "Trade Goods (Tailoring)". A section too narrow for that shows the subgroup; its tooltip has the whole title.
- Drop an item on the title of the window ("Backpack" or "Bank") to create a new subcategory of the item's category: type a name and the item moves there for good.
- An action the game blocks, or never finishes, no longer leaves the bags waiting. AdiBags says in chat what was blocked, why and when, and keeps the last 50 in its saved variables (`/adb log` shows the last 10).
- Tooltip information: with TipBroker installed, its lines are drawn by LibTipBroker, so they follow the order and style set there. Nothing changes without it.
- Sections have a thin border instead of empty space around them, so the bags are smaller. "Section borders" in the options goes back to the old look.
- Hovering over a bag in the bag panel (or a tab in the bank panel) marks its items.
- A new font color that shared its red, green or blue value with the old one was ignored. Choosing a theme now applies its background color, and its fonts also reach a bank window that was not opened yet.
- These three come from another GPL-3 port, "AdiBags Forever" on CurseForge (v1.10.29-forever.1).
- A theme with neither a background nor a border left the bag window empty, with a Lua error the first time it was opened, and put every item in one unsorted block when it was opened again. The same happened when both came from an addon that is no longer there.
- "Autofill", next to the background in the options of each bag, stretches the background over the whole window, whatever the insets. Theme changes now also reach the equipped bags panel at once.
- `/adb` is a short form of `/adibags`.
- Combat: nothing waits for combat to end, and the tests check it: opening, closing, updating, using items and sorting.
- Tests that run the addon on Blizzard's own bag and bank code (`npm test`).

## The port

### 2026-12-02

- Imported the full upstream AdiBags history as the base of the port.
- Added `AdiBags_Forever.toc` and `AdiBags_Config_Forever.toc` (`## Interface: 16001`, title "AdiBags Forever"). Removed the Retail, Vanilla, TBC, Wrath and Cata TOC files.
- Removed the upstream deprecation popup.
- Added an English README with credits, installation guide and known limitations.
- Detect WoW: Forever (`WOW_PROJECT_CAMELOT`) and use the retail code paths there.
- Build bag and bank IDs from `Enum.BagIndex`; no reagent bank and no Warband bank on Forever.
- Gear set filter: use `EquipmentManager_GetLocationData` where `EquipmentManager_UnpackLocation` is gone.
- Skip reagent bank buttons, events and sort hooks the client does not have.
- Keep the bank in Blizzard's window until bank tabs are supported (superseded by the bank tab support below).
- Options item lists: use `C_Item.PickupItem`.
- Bank: show the Forever character bank tabs (bag IDs 6 to 14) in the AdiBags bank window again; sort with `C_Container.SortBank`.
- Bank: the bag panel shows the sockets of tabs 2 to 9 and a purchase button based on Blizzard's `BankPanelPurchaseButtonScriptTemplate`; it opens automatically while no tab is purchased.
- Bank Switcher: pass the bank type to `UseContainerItem`, so items move into the bank.
- Added the strings "Bank tabs" and the tab purchase hint (English, German).

### 2026-12-02 (project stopped)

- Project stopped: not published, not maintained. README marks the repository as archived; the bug report form link is removed.

### Upstream issue fixes (2026-12-02)

- Item links: parse links that start with the new quality color code (`|cnIQ4:`) correctly (upstream #1024).
- Battle pets: read the species ID right after `battlepet:`, so caged pets no longer raise a `GetPetInfoBySpeciesID` error (upstream #1025, #1026).
- Masque: register the group callback with `RegisterCallback`; Masque 11.2.6 turned `SetCallback` into a no-op (upstream #1029).
- Trade goods split by expansion: fall back to the client's expansion name for expansions missing from the list (e.g. Midnight) instead of raising a Lua error.
- Renamed the TOC files to `AdiBags_Camelot.toc` and `AdiBags_Config_Camelot.toc`. The Forever client loads `_Camelot` TOC files, and the BigWigs packager detects Forever builds only by this suffix.
- Release packaging: `.pkgmeta` uses `CHANGELOG.md` as the release notes; GitHub workflows package every pushed tag with the BigWigs packager (upload to CurseForge when the project ID and API token are configured) and check the packaging of every push to main without uploading.
- Fixed load errors found in the first in-game test: the reagent bank update table and the "Deposit reagents" option are only built where the reagent bank exists, and the item category options skip item classes the client does not have (no glyphs on Forever).
- Item overlays read the item quality through the `C_Container.GetContainerItemInfo` wrapper; the old code read the 4th return value, which is a table field on Forever.
- `/adibags` enables the bundled options addon `AdiBags_Config` for the character when the client reports it as disabled, then loads it.
- Item level: no level number on arrows and bullets; it overlapped the quiver tag ("Kö").
- Equipment filter: arrows, bullets and quivers go to an own "Ammunition" section instead of a second "Miscellaneous" section.
- Equipment filter: quivers and ammo pouches, which the client reports as bags, also go to the "Ammunition" section.
- Options window title reads "AdiBags Forever <version>".
- Issue forms: the bug report form asks for the AdiBags Forever version, the area (bags, bank, options) and the BugSack error text; the upstream maintainer is no longer auto-assigned. README and release texts note that the bank tab support is not tested in game yet and link the issue tracker and a bug report form for players without a GitHub account.
