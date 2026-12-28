-- SPDX-License-Identifier: GPL-3.0-or-later
-- Combat never locks the bags: they open for the first time, change, are used and close in the middle of a fight.
assert(loadstring(WOW, "@wow.lua"))()
put(0, 1, 6948) put(0, 2, 118, 3) put(0, 3, 2589, 20)
local ns = LoadAdiBags()
local backpack, bank = ns:GetModule("Backpack"), ns:GetModule("Bank")
noErrors("load")
debug.setstacktaint(nil)

-- The stand-in does lock a window with a secure button in it, or the checks below would prove nothing.
local window = CreateFrame("Frame", nil, UIParent)
CreateFrame("Button", nil, window, "SecureActionButtonTemplate")
inCombat = true
check("a protected window locks", pcall(window.Hide, window), false)
wipe(blocked)

local function step(name)
	wait() wait(1)
	noErrors(name)
	check(name .. ": blocked", table.concat(blocked, " "), "")
	debug.setstacktaint(nil)
end
ToggleAllBags() step("first opening")
check("opened", backpack:IsOpen(), true)
check("window protected", backpack:GetFrame():IsProtected(), false)
check("use a potion", useBagItem(ns, "Backpack", 0, 2), "bag 0 slot 2 bank 0")

debug.setstacktaint(nil)
put(0, 5, 1482) BAGS[0][2] = nil
fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") step("loot and drink")
check("loot shown", ItemButton(ns, "Backpack", 0, 5):IsVisible(), true) -- in Recent Items, until the bags open again
check("potion gone", Sections(ns, "Backpack").Potion, nil)
check("use the loot", useBagItem(ns, "Backpack", 0, 5), "bag 0 slot 5 bank 0")
fire("BAG_UPDATE_COOLDOWN") fire("PLAYER_EQUIPMENT_CHANGED", 16, false) fire("ITEM_LOCK_CHANGED", 0, 5) step("events")

backpack:Sort(true) step("sort")
check("sorted in combat", sorted[1], "bags")

-- Every kind of item, on buttons that showed other items before, with and without the auto loot key
for round, ids in ipairs({ { 7973, 5519, 1482, 118 }, { 5519, 118, 7973, 1482 } }) do
	for i, id in ipairs(ids) do put(1, i, id) end
	fire("BAG_UPDATE", 1) fire("BAG_UPDATE_DELAYED") step("other items " .. round)
	for i, id in ipairs(ids) do
		check(round .. ": use " .. ITEMS[id][1], useBagItem(ns, "Backpack", 1, i), "bag 1 slot " .. i .. " bank 0")
	end
	for i, id in ipairs(ids) do
		if id == 7973 then
			holdKey("AUTOLOOTTOGGLE")
			check(round .. ": auto loot key", useBagItem(ns, "Backpack", 1, i), "bag 1 slot " .. i .. " bank 0")
			holdKey(nil)
		end
	end
	step("used " .. round)
end

for slot = 1, 4 do BAGS[1][slot] = nil end
fire("BAG_UPDATE", 1) fire("BAG_UPDATE_DELAYED")

ToggleAllBags() step("close")
check("closed", backpack:IsOpen() or false, false)
ToggleAllBags() step("open again")
check("opened again", backpack:IsOpen(), true)
check("loot in its section", Sections(ns, "Backpack").Weapon, "Shadowfang x1")

visitNPC(Enum.PlayerInteractionType.Banker) step("bank")
check("bank opened", bank:IsOpen(), true)
check("bank window protected", bank:GetFrame():IsProtected(), false)
bank:Sort() step("sort the bank")
check("bank sorted in combat", sorted[2], "bank0")
leaveNPC(Enum.PlayerInteractionType.Banker) step("leave the bank")
check("bank closed", bank:IsOpen() or false, false)

finish("combat")
