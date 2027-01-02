-- SPDX-License-Identifier: GPL-3.0-or-later
-- What Scrap sells as junk is in the Junk section. Scrap's code is not free, so a stand-in with the parts AdiBags uses answers for it.
assert(loadstring(WOW, "@wow.lua"))()
put(0, 1, 2589, 3) put(0, 2, 2840, 2) put(0, 3, 1482) put(0, 4, 1482) put(0, 5, 7073) put(0, 6, 6948)
Elune.call(Elune.addon("Scrap", LIBS[1].src, "@LibStub"))
Elune.call(Elune.addon("Scrap", LIBS[2].src, "@CallbackHandler"))
Elune.call(Elune.addon("Scrap", [[
	local Wild = LibStub:NewLibrary("WildAddon-1.1", 1)
	Wild.Calls = LibStub("CallbackHandler-1.0"):New(Wild, "Register", "Unregister", "UnregisterAll")
	Scrap2 = { Tag = "Scrap2.", Enum = { None = 0, Merchant = 5, Bank = 25 }, rules = {} }
	function Scrap2:GetTag(id, location)
		assert(self.List, "asked before its settings loaded")
		if self.List[id] then return self.List[id] end
		return self.rules[id] and self.rules[id](location) or 0
	end
	function Scrap2:SetTag(id, tag) self.List[id] = tag Wild.Calls:Fire("Scrap2.LIST_CHANGED") end
]], "@Scrap"))
local ns = LoadAdiBags()
debug.setstacktaint(nil)
local junk, filter = ns:GetModule("Junk"), ns:GetModule("Scrap")
check("name", filter.uiName, "Scrap integration")
local function section(slot) return ItemButton(ns, "Backpack", 0, slot):GetSection().name end
local updates = 0
ToggleAllBags() wait() wait(1)
noErrors("open before Scrap has loaded its tags")
hooksecurefunc(ns:GetModule("Backpack"):GetFrame(), "RedispatchAllItems", function() updates = updates + 1 end)
local function after(what, act) updates = 0 act() wait() wait(1) noErrors(what) end
local home = section(1)
check("cloth is not junk", home ~= "Junk", true)

after("Scrap loads", function() Scrap2.List = { [2840] = 5 } fire("PLAYER_ENTERING_WORLD") end)
check("tagged earlier", section(2), "Junk")
after("tagged", function() Scrap2:SetTag(2589, 5) end)
check("tagged as junk", section(1), "Junk")
check("sorted once", updates, 1)
after("tagged for the bank", function() Scrap2:SetTag(2589, 25) end)
check("another tag is not junk", section(1), home)
after("tagged in combat", function() inCombat = true Scrap2:SetTag(2589, 5) end)
check("in combat", section(1), "Junk")
inCombat = false
after("tag removed", function() Scrap2:SetTag(2589, 0) end)
check("tag removed", section(1), home)

-- Scrap's own rules: here, a soulbound sword once better gear is worn
local better = false
Scrap2.rules[1482] = function(location) return better and C_Item.IsBound(location) and 5 end
BAGS[0][4].bound = true
after("better gear", function() better = true fire("PLAYER_EQUIPMENT_CHANGED", 16) end)
check("the soulbound copy", section(4), "Junk")
check("the other copy", section(3) ~= "Junk", true)
after("other gear, same answers", function() fire("PLAYER_EQUIPMENT_CHANGED", 16) end)
check("nothing to sort again", updates, 0)
after("worse gear", function() better = false fire("PLAYER_EQUIPMENT_CHANGED", 16) end)
check("no longer junk", section(4) ~= "Junk", true)

after("never junk", function() junk.db.profile.exclude[2840] = true junk:Update() end)
check("on the exclude list", section(2) ~= "Junk", true)
junk.db.profile.exclude[2840] = nil
after("back off the list", function() junk:Update() end)
check("back off the exclude list", section(2), "Junk")
after("module off", function() filter:Disable() ns:UpdateFilters() Scrap2:SetTag(2589, 5) end)
check("module off", section(2) ~= "Junk", true)
check("module off: Scrap is not followed", section(1), home)
check("poor items are still junk", section(5), "Junk")
after("module on", function() filter:Enable() ns:UpdateFilters() end)
check("module on", section(1), "Junk")
after("Junk filter off", function() junk:Disable() ns:UpdateFilters() end)
check("works without the Junk filter", section(1), "Junk")
check("poor items without it", section(5) ~= "Junk", true)
finish("scrap")
