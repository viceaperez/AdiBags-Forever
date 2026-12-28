-- SPDX-License-Identifier: GPL-3.0-or-later
-- Consumables in a section per kind, and section titles as "Group (Subgroup)" when they fit.
assert(loadstring(WOW, "@wow.lua"))()
for slot, id in ipairs({ 4540, 5473, 159, 5342, 2454, 2862, 4536, 118, 6948 }) do put(0, slot, id, 1) end
for slot = 10, 16 do put(0, slot, 2589, 20) end
local ns = LoadAdiBags()
ns.db.profile.sectionBorders = false -- the test font is wide: the whole title fits only here
debug.setstacktaint(nil)
local filter = ns:GetModule("ItemCategory")
local function sections(what, want)
	ns:SendMessage("AdiBags_FiltersChanged") wait() wait(1)
	noErrors(what)
	local got = Sections(ns, "Backpack")
	got["Free space"], got.Miscellaneous, got.Tailoring = nil, nil, nil
	for name, items in pairs(want) do check(what .. ": " .. name, got[name], items) got[name] = nil end
	check(what .. ": no other section", next(got), nil)
end
local function title(name)
	for _, section in pairs(ns:GetModule("Backpack"):GetFrame().sections) do
		if section.name == name then return section.Header:GetText(), section:GetTitle(), section end
	end
end
ToggleAllBags() wait() wait(1)
sections("by kind", { Food = "Scorpid Surprise x1, Tough Hunk of Bread x1", Drink = "Raptor Punch x1, Refreshing Spring Water x1", Elixirs = "Elixir of Lion's Strength x1",
	["Weapon buffs"] = "Rough Sharpening Stone x1", Other = "Smelling Salts x1", Potion = "Minor Healing Potion x1" })
check("wide section", title("Tailoring"), "Trade Goods (Tailoring)")
check("narrow section", title("Elixirs"), "Elixirs")
check("narrow section, tooltip", select(2, title("Elixirs")), "Consumable (Elixirs)")
check("no subgroup", title("Free space"), "Free space")
check("recent items", ns:GetModule("Backpack"):GetFrame().ToSortSection:GetTitle(), "Recent Items")
local _, _, tailoring = title("Tailoring")
tailoring:SetSizeInSlots(1, 7)
check("section made narrower", title("Tailoring"), "Tailoring")
tailoring:SetSizeInSlots(7, 1)
check("section made wider", title("Tailoring"), "Trade Goods (Tailoring)")
filter.db.profile.splitConsumables = false
sections("off", { Consumable = "Elixir of Lion's Strength x1, Minor Healing Potion x1, Raptor Punch x1, Refreshing Spring Water x1, Rough Sharpening Stone x1, Scorpid Surprise x1, Smelling Salts x1, Tough Hunk of Bread x1" })
finish("consumables")
