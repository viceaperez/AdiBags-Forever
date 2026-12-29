-- SPDX-License-Identifier: GPL-3.0-or-later
-- The order of the items in a section stays consistent while items load, and an error in one layout does not reach the next.
assert(loadstring(WOW, "@wow.lua"))()
for slot = 1, 16 do put(0, slot, 7973, slot) end
for slot = 1, 6 do put(1, slot, 7973, slot) end
local ns = LoadAdiBags()
ns.db.profile.virtualStacks.stackable = false
ToggleAllBags() wait() wait(1)
debug.setstacktaint(nil)
noErrors("open")
math.randomseed(1)

local section = ItemButton(ns, "Backpack", 0, 1):GetSection()
local all = {}
for bag, size in pairs({ [0] = 16, [1] = 6 }) do for slot = 1, size do all[#all + 1] = ItemButton(ns, "Backpack", bag, slot) end end

local nextId = 500000
local function item(name, class, subclass, equipSlot) -- a new item each time: the addon remembers the ones it has compared
	nextId = nextId + 1
	ITEMS[nextId] = { name, 1, class, subclass, 1, equipSlot or "", 0 }
	return nextId
end
-- Lays the section out with these items in it; returns their names in the order shown, or nil and the error
local function layout(ids)
	section.buttons, section.count, section.total = {}, #ids, #ids
	for i, id in ipairs(ids) do
		all[i].itemLink = ("|cnIQ1:|Hitem:%d::::::::60:1484:::::::::|h[%s]|h|r"):format(id, ITEMS[id][1])
		section.buttons[all[i]] = true
	end
	local ok, err = pcall(section.FullLayout, section)
	if not ok then return nil, err end
	local shown = {}
	for i, id in ipairs(ids) do shown[section.slots[all[i]]] = ITEMS[id][1] end
	return table.concat(shown, ", ")
end
-- The one order shown whatever order the items come in, or every order seen
local function anyOrder(a, b, c)
	local seen, list = {}, {}
	for _, ids in ipairs({ { a, b, c }, { a, c, b }, { b, a, c }, { b, c, a }, { c, a, b }, { c, b, a } }) do
		local shown = layout(ids) or "error"
		if not seen[shown] then seen[shown] = true list[#list + 1] = shown end
	end
	return table.concat(list, " / ")
end
local function shuffled(ids) for i = #ids, 2, -1 do local j = math.random(i) ids[i], ids[j] = ids[j], ids[i] end return ids end
local function newItems()
	local ids = {}
	for i = 1, #all do ids[i] = item(("Thing %04d"):format(math.random(9999)), 15, i % 2 == 0 and "Junk" or "Other") end
	return ids
end
local TRIALS = 300

-- Equipment and other items together
local mace, idol, bread = item("Mace", 2, "Maces", "INVTYPE_WEAPON"), item("Idol", 4, "Idols", "INVTYPE_RELIC"), item("Bread", 0, "Food")
check("equipment before the rest", anyOrder(mace, idol, bread), "Mace, Idol, Bread")

-- One item still loading: last, then in its place
local zebra, middle, apple = item("Zebra", 15, "Other"), item("Middle", 15, "Other"), item("Apple", 15, "Other")
UNKNOWN_ITEMS = { [middle] = true }
check("loading item last", anyOrder(zebra, middle, apple), "Apple, Zebra, Middle")
UNKNOWN_ITEMS = {}
check("loaded item in its place", anyOrder(zebra, middle, apple), "Apple, Middle, Zebra")

-- Another sorting order forgets the results of the last one
local low, high = item("A low", 15, "Other"), item("B high", 15, "Other")
ITEMS[high][2] = 4
check("default order", layout({ low, high }), "B high, A low")
ns:SetSortingOrder("byName")
check("by name", layout({ low, high }), "A low, B high")
ns:SetSortingOrder("byQualityAndLevel")
check("by quality", layout({ low, high }), "B high, A low")
ns:SetSortingOrder("default")

-- Data arriving in the middle of a sort
local failures, misplaced, firstError = 0, 0, nil
for _ = 1, TRIALS do
	local ids, questions, arrival = newItems(), 0, math.random(100)
	local loading = {}
	for _, id in ipairs(ids) do loading[id] = math.random(2) == 1 end
	UNKNOWN_ITEMS = setmetatable({}, { __index = function(_, id) questions = questions + 1 return questions < arrival and loading[id] end })
	local shown, err = layout(ids)
	if not shown then failures, firstError = failures + 1, firstError or err end
	UNKNOWN_ITEMS = {}
	-- With everything loaded, no answer from before may be left
	local expected = {}
	for i, id in ipairs(ids) do expected[i] = ITEMS[id] end
	sort(expected, function(a, b) if a[4] ~= b[4] then return a[4] < b[4] end return a[1] < b[1] end)
	for i, info in ipairs(expected) do expected[i] = info[1] end
	if layout(ids) ~= table.concat(expected, ", ") then misplaced = misplaced + 1 end
end
check("data arrives during a sort: errors", failures, 0)
if firstError then print("  " .. tostring(firstError)) end
check("data arrives during a sort: misplaced afterwards", misplaced, 0)

-- Data lost after an earlier sort
failures, firstError = 0, nil
for _ = 1, TRIALS do
	local ids = newItems()
	layout(ids)
	for _, id in ipairs(ids) do UNKNOWN_ITEMS[id] = math.random(4) == 1 or nil end
	local shown, err = layout(shuffled(ids))
	if not shown then failures, firstError = failures + 1, firstError or err end
	UNKNOWN_ITEMS = {}
end
check("data lost after a sort: errors", failures, 0)
if firstError then print("  " .. tostring(firstError)) end

-- An error in a layout leaves nothing for the next one
all[1].GetItemLink = function() error("broken button") end
check("broken layout", (layout({ zebra, middle, apple })), nil)
all[1].GetItemLink = nil
local kept = all
all = { kept[4], kept[5] }
check("next layout", layout({ zebra, apple }), "Apple, Zebra")
local used = 0
for _ in pairs(section.slots) do used = used + 1 end
check("next layout: buttons placed", used, 2)
noErrors("sorting")
finish("sorting")
