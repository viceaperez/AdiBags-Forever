-- SPDX-License-Identifier: GPL-3.0-or-later
-- Gear that is not soulbound has its own section, and another when its look is missing from the Collections.
assert(loadstring(WOW, "@wow.lua"))()
put(0, 1, 1121) put(0, 2, 2244) put(0, 3, 12996) put(0, 4, 4500) put(0, 5, 1482) put(0, 6, 2512, 10) put(0, 7, 2589, 3) put(6, 1, 1121)
-- The bank's items can only be read at the bank
C_Item.DoesItemExist = debug.newsecurefunction(function(loc) return (loc.bagID < 6 or atBank or false) and BAGS[loc.bagID][loc.slotIndex] ~= nil end)
local ns = LoadAdiBags()
debug.setstacktaint(nil)
local filter = ns:GetModule("BindOnEquip")
local function section(slot) return ItemButton(ns, "Backpack", 0, slot):GetSection().name end
local updates = 0
ToggleAllBags() wait() wait(1)
local frame = ns:GetModule("Backpack"):GetFrame()
hooksecurefunc(frame, "RedispatchAllItems", function() updates = updates + 1 end)
local function after(what, act) updates = 0 act() wait() wait(1) noErrors(what) end
local set = debug.newsecurefunction(function(t, k, v) t[k] = v end)

noErrors("open")
check("boots, look not collected", section(1), "BoE, new look")
check("sword, look not collected", section(2), "BoE, new look")
check("ring, no look", section(3), "BoE")
check("bag is not gear", section(4), "Miscellaneous")
check("gear that does not bind on equip", section(5), "Weapon")
check("arrows", section(6), "Ammunition")
check("title", ItemButton(ns, "Backpack", 0, 3):GetSection().category, "Equipment")

after("bags change, nothing else", function() fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") end)
check("nothing to sort again", updates, 0)
after("a look none of them has", function() set(COLLECTED, 5, true) fire("TRANSMOG_COLLECTION_SOURCE_ADDED", 5) end)
check("other look: nothing to sort again", updates, 0)

after("the look of the boots, from another item, in combat", function() set(_G, "inCombat", true) set(COLLECTED, 90001, true) fire("TRANSMOG_COLLECTION_SOURCE_ADDED", 90001) end)
check("boots, look collected", section(1), "BoE")
check("sword, still missing", section(2), "BoE, new look")
check("sorted once", updates, 1)
after("the look is taken away", function() set(COLLECTED, 90001, nil) fire("TRANSMOG_COLLECTION_SOURCE_REMOVED", 90001) end)
check("boots, look missing again", section(1), "BoE, new look")
set(_G, "inCombat", false)

after("the sword becomes soulbound in the bag", function() set(BAGS[0][2], "bound", true) fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") end)
check("sword, soulbound", section(2), "Weapon")
after("no repeat", function() fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") end)
check("soulbound: nothing to sort again", updates, 0)

after("the ring leaves", function() set(BAGS[0], 3, nil) fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") end)
check("item gone: nothing to sort again", updates, 0)
after("the boots leave and cloth takes their place", function() put(0, 1, 2589, 1) fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") end)
check("other item: nothing to sort again", updates, 0)

-- Another filter takes the item: its section no longer depends on this one, so it is not sorted again and again
put(0, 9, 2244)
after("another sword", function() fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") end)
after("kept in a section by hand", function() ns:SendMessage("AdiBags_FiltersChanged") ns:GetModule("FilterOverride"):AssignItems("Mine", "Mine", 2244) end)
debug.setstacktaint(nil)
check("by hand", section(9), "Mine")
after("its look is collected", function() set(COLLECTED, 2244, true) fire("TRANSMOG_COLLECTION_SOURCE_ADDED", 2244) end)
after("bags change", function() fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") end)
check("by hand: nothing to sort again", updates, 0)
set(COLLECTED, 2244, nil)

visitNPC(Enum.PlayerInteractionType.Banker) wait() wait(1)
noErrors("bank")
local function banked() debug.setstacktaint(nil) return ItemButton(ns, "Bank", 6, 1):GetSection().name end
check("bank: boots", banked(), "BoE, new look")
leaveNPC(Enum.PlayerInteractionType.Banker) wait() wait(1)
after("look collected away from the bank", function() set(COLLECTED, 90001, true) fire("TRANSMOG_COLLECTION_SOURCE_ADDED", 90001) end)
visitNPC(Enum.PlayerInteractionType.Banker) wait() wait(1)
noErrors("bank again")
check("bank: boots, look collected", banked(), "BoE")
leaveNPC(Enum.PlayerInteractionType.Banker) wait() wait(1)
set(COLLECTED, 90001, nil)
ToggleAllBags() wait() wait(1)
if not ns:GetModule("Backpack"):IsOpen() then ToggleAllBags() wait() wait(1) end
debug.setstacktaint(nil)

put(0, 3, 1121) put(0, 8, 12996)
after("new gear", function() fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") end)
after("one section", function() filter.db.profile.splitNewLooks = false ns:SendMessage("AdiBags_FiltersChanged") end)
debug.setstacktaint(nil)
check("option off: boots", section(3), "BoE")
after("filter off", function() filter:Disable() ns:UpdateFilters() end)
debug.setstacktaint(nil)
check("filter off: boots", section(3), "Armor")
after("filter off, bags change", function() fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") end)
finish("boe")
