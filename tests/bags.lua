-- SPDX-License-Identifier: GPL-3.0-or-later
-- The backpack: items in their sections, right-click use, and what is done with whole bags.
assert(loadstring(WOW, "@wow.lua"))()
local PLACES = { { 0, 1, 6948 }, { 0, 2, 118, 3 }, { 0, 3, 2589, 20 }, { 0, 4, 2589, 7 }, { 0, 5, 7073, 2 }, { 0, 6, 1482 }, { 1, 1, 5519, 4 }, { -1, 1, 5396 } }
for _, p in ipairs(PLACES) do put(unpack(p)) end
local ns = LoadAdiBags()
debug.setstacktaint(nil)
noErrors("load")
ToggleAllBags() wait() wait(1)
debug.setstacktaint(nil)
noErrors("open the bags")
local backpack = ns:GetModule("Backpack")
check("backpack open", backpack:IsOpen(), true)
local sections = Sections(ns, "Backpack")
for name, items in pairs({ ["Free space"] = "(empty) x15", Consumable = "Minor Healing Potion x3", Junk = "Broken Fang x2", Quest = "Iron Pike x4",
	Miscellaneous = "Hearthstone x1", ["Trade Goods"] = "Linen Cloth x20, Linen Cloth x7", Weapon = "Shadowfang x1" }) do
	check("section " .. name, sections[name], items)
	sections[name] = nil
end
check("no other section", next(sections), nil)
-- The game names its bank type in every item click; away from a bank it means nothing.
check("use a potion", useBagItem(ns, "Backpack", 0, 2), "bag 0 slot 2 bank 0")
noErrors("use a potion")

-- An item moves: one update for the whole batch, whether or not the game closes the batch.
local updates = 0
ns.RegisterMessage("test", "AdiBags_BagUpdated", function() updates = updates + 1 end)
debug.setstacktaint(nil)
BAGS[0][8], BAGS[0][2] = BAGS[0][2], nil
fire("BAG_UPDATE", 0) fire("BAG_UPDATE", 1) fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") wait()
check("updates for one batch", updates, 1)
check("moved potion used", useBagItem(ns, "Backpack", 0, 8), "bag 0 slot 8 bank 0")
fire("BAG_UPDATE", 0) wait()
check("updates for a batch left open", updates, 2)
wait()
check("no further updates", updates, 2)
noErrors("updates")

-- Opening a bag that is open leaves it open.
OpenBag(0) wait()
check("still open after OpenBag", backpack:IsOpen(), true)

-- An item dropped on the window goes to a free slot.
C_Container.PickupContainerItem(0, 6)
for _, child in ipairs({ backpack:GetFrame():GetChildren() }) do
	if child:GetScript("OnReceiveDrag") and child:GetScript("OnClick") then click(child) end
end
wait()
noErrors("drop on the window")
check("dropped item in a new slot", cursor == nil and BAGS[0][6] == nil, true)

-- An item dropped on a section title is put in that section for good.
C_Container.PickupContainerItem(0, 8)
fire("CURSOR_CHANGED")
for _, section in pairs(backpack:GetFrame().sections) do
	if section.name == "Trade Goods" then drag(section.Header) break end
end
fire("CURSOR_CHANGED") wait() wait(1)
noErrors("drop on a section")
check("potion in the section it was dropped on", (Sections(ns, "Backpack")["Trade Goods"] or ""):find("Minor Healing Potion", 1, true) ~= nil, true)

-- The keyring stays Blizzard's: its button opens and closes it.
debug.setstacktaint(nil)
local function keyring() local f = ns:GetContainerFrame(-1) return f and f:IsShown() or false end
ToggleBag(-1) check("keyring opened", keyring(), true)
ToggleBag(-1) check("keyring closed", keyring(), false)
noErrors("keyring")

-- Emptying a bag never swaps what it holds for something else.
wipe(moved)
for slot = 1, BAGS[0].size do if not BAGS[0][slot] then put(0, slot, 2512, 200) end end
BAGS[1][1], BAGS[1][3] = nil, BAGS[1][1]
put(1, 2, 2589, 5)
fire("BAG_UPDATE", 0) fire("BAG_UPDATE", 1) fire("BAG_UPDATE_DELAYED") wait() wait(1)
local emptied
for _, button in ipairs(backpack:GetFrame().BagSlotPanel.buttons) do if button.bag == 1 then emptied = button end end
backpack:GetFrame().BagSlotPanel:Show()
click(emptied, "RightButton")
for _ = 1, 8 do
	fire("BAG_UPDATE", 0) fire("BAG_UPDATE", 1) fire("BAG_UPDATE_DELAYED") fire("ITEM_LOCK_CHANGED", 0, 1) wait(0.5)
end
noErrors("empty a bag")
for _, m in ipairs(moved) do check("swapped while emptying", m.swapped, false) end
check("cloth stacked", BAGS[0][4].count, 12)
check("quest item left where it was", BAGS[1][3] and BAGS[1][3].id, 5519)
finish("bags")
