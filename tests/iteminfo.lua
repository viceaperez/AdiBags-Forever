-- SPDX-License-Identifier: GPL-3.0-or-later
-- Items the client has no data for: they get their section and border once it arrives, and never lose them again.
assert(loadstring(WOW, "@wow.lua"))()
put(0, 1, 2589, 3) put(0, 2, 1482, 1) put(0, 3, 118, 2) put(0, 4, 5519, 1)
local ns = LoadAdiBags()
debug.setstacktaint(nil)
local function section(slot) return ItemButton(ns, "Backpack", 0, slot):GetSection().name end
local function border(slot) return ItemButton(ns, "Backpack", 0, slot).IconBorder:IsShown() end
local function arrive(id) UNKNOWN_ITEMS[id] = nil fire("GET_ITEM_INFO_RECEIVED", id, true) end

UNKNOWN_ITEMS = { [2589] = true, [1482] = true }
ToggleAllBags() wait() wait(1)
noErrors("open with unknown items")
arrive(2589) arrive(1482) wait() wait(1)
noErrors("data arrives")
check("cloth", section(1), "Tailoring")
check("sword", section(2), "Weapon")
check("sword's border", border(2), true)

UNKNOWN_ITEMS = { [2589] = true, [1482] = true }
fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") wait()
visitNPC(Enum.PlayerInteractionType.Merchant) wait() wait(1)
noErrors("vendor without the data")
check("vendor: cloth", section(1), "Tailoring")
check("vendor: sword", section(2), "Weapon")
arrive(2589) arrive(1482) wait() wait(1)
check("vendor: sword's border", border(2), true)

UNKNOWN_ITEMS = { [1482] = true }
fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") wait()
fire("GET_ITEM_INFO_RECEIVED", 1482, false)
check("item the server does not know", next(ns:GetModule("Backpack"):GetFrame().loadedSlots), nil)

UNKNOWN_ITEMS = { [118] = true }
leaveNPC(Enum.PlayerInteractionType.Merchant) ToggleAllBags() wait()
arrive(118) wait() wait(1)
noErrors("data arrives while closed")
finish("iteminfo")
