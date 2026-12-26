-- SPDX-License-Identifier: GPL-3.0-or-later
-- Trade goods in a section per profession, and as the game groups them when that is off.
assert(loadstring(WOW, "@wow.lua"))()
for slot, id in ipairs({ 2589, 2840, 2770, 2678, 7067, 2934, 5117, 6948, 2835, 12810 }) do put(0, slot, id, 1) end
local ns = LoadAdiBags()
debug.setstacktaint(nil)
local filter = ns:GetModule("ItemCategory")
local function sections(what, want)
	ns:SendMessage("AdiBags_FiltersChanged") wait() wait(1)
	noErrors(what)
	local got = Sections(ns, "Backpack")
	got["Free space"], got.Miscellaneous = nil, nil
	for name, items in pairs(want) do check(what .. ": " .. name, got[name], items) got[name] = nil end
	check(what .. ": no other section", next(got), nil)
end
ToggleAllBags() wait() wait(1)
sections("by profession", { Tailoring = "Linen Cloth x1", Blacksmithing = "Rough Stone x1", -- used most by
	Mining = "Copper Bar x1, Copper Ore x1", Enchanting = "Enchanted Leather x1", -- crafted by one, used by others
	 Cooking = "Mild Spices x1",
	Leatherworking = "Ruined Leather Scraps x1", Elemental = "Elemental Earth x1", Other = "Vibrant Plume x1" })
for _, section in pairs(ns:GetModule("Backpack"):GetFrame().sections) do
	if section.name == "Tailoring" then check("category", section.category, "Trade Goods") end
end
filter.db.profile.splitByProfession = false
sections("off", { ["Trade Goods"] = "Copper Bar x1, Copper Ore x1, Elemental Earth x1, Enchanted Leather x1, Linen Cloth x1, Mild Spices x1, Rough Stone x1, Ruined Leather Scraps x1, Vibrant Plume x1" })
filter.db.profile.splitBySubclass["Trade Goods"] = true
sections("off, by subcategory", { Cloth = "Linen Cloth x1", ["Metal & Stone"] = "Copper Bar x1, Copper Ore x1, Rough Stone x1", Other = "Mild Spices x1, Vibrant Plume x1",
	Elemental = "Elemental Earth x1", Leather = "Enchanted Leather x1, Ruined Leather Scraps x1" })
finish("professions")
