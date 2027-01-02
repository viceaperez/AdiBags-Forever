-- SPDX-License-Identifier: GPL-3.0-or-later
-- Laying the sections out again when the window is open and their order changes, as the compact layout does to fill its rows.
assert(loadstring(WOW, "@wow.lua"))()
put(0, 1, 2840) put(0, 2, 2840) put(0, 3, 1482) put(0, 4, 4540) put(0, 5, 4540) put(0, 6, 4540)
local ns = LoadAdiBags({ profiles = { Default = { compactLayout = true, columnWidth = { Backpack = 6 } } } })
debug.setstacktaint(nil)
local frame = ns:GetModule("Backpack"):GetFrame()
local function section(slot) return ItemButton(ns, "Backpack", 0, slot):GetSection() end
local function after(what, act) act() wait() wait(1) noErrors(what) end
-- Every section in the window hangs, one from the other, from its content area
local function placed(what)
	local loose = 0
	for _, s in pairs(frame.sections) do
		if s:IsShown() and s.count > 0 then
			local at, steps = s, 0
			while at and at ~= frame.Content and steps < 100 do at, steps = select(2, at:GetPoint()), steps + 1 end
			if at ~= frame.Content or s:GetNumPoints() ~= 1 then loose = loose + 1 end
		end
	end
	check(what .. ": sections out of place", loose, 0)
end
after("open", function() ToggleAllBags() end)
placed("open")
-- Metals (2 wide), then the food (3) because it fits better than the weapon (1)
check("food next to the metals", select(2, section(4):GetPoint()) == section(1), true)
check("weapon next to the food", select(2, section(3):GetPoint()) == section(4), true)

local junk = ns:GetModule("Junk")
after("the first section empties", function() junk.db.profile.include[2840] = true junk:Update() end)
check("metals are junk", section(1).name, "Junk")
check("food next to the weapon", select(2, section(4):GetPoint()) == section(3), true)
placed("the first section empties")
after("and fills again", function() junk.db.profile.include[2840] = nil junk:Update() end)
placed("and fills again")

-- Many changes in a row, always the same ones
local ids, seed = {}, 7
for id in pairs(ITEMS) do tinsert(ids, id) end
sort(ids)
local function pick(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
after("many changes", function()
	for _ = 1, 150 do
		for _ = 1, 3 do
			local slot = pick(16)
			if pick(3) == 1 then BAGS[0][slot] = nil else put(0, slot, ids[pick(#ids)]) end
		end
		fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") ns:SendMessage("AdiBags_FiltersChanged") wait() wait(1)
	end
end)
placed("many changes")
finish("layout")
