-- SPDX-License-Identifier: GPL-3.0-or-later
-- After the game sorts the bank or the bags, every button shows the item its slot holds now: icon, link, border, level, count and section.
assert(loadstring(WOW, "@wow.lua"))()
local LEVELS = { [1482] = 24, [1121] = 18, [2244] = 56, [12996] = 44 }
Item.CreateFromBagAndSlot = function(_, bag, slot)
	local item = BAGS[bag][slot]
	return { GetCurrentItemLevel = function() return item and LEVELS[item.id] or 1 end }
end
-- Gear, stackable items (one of them twice), junk, a quest item and an empty slot (0)
local CONTENT = { 1482, 2589, 118, 7973, 1121, 0, 5519, 2244, 2840, 2589, 7073, 12996 }
local CONTAINERS = { Bank = 6, Backpack = 0 }
for _, bag in pairs(CONTAINERS) do
	for slot, id in ipairs(CONTENT) do if id > 0 then put(bag, slot, id, ITEMS[id][5] > 1 and slot or 1) end end
end
local ns = LoadAdiBags()
local stacks = ns.db.profile.virtualStacks
local BANKER = Enum.PlayerInteractionType.Banker
local function settle() wait() wait(1) debug.setstacktaint(nil) end

-- The item level text of a button, nil when it shows none
local itemLevel, texts = ns:GetModule("ItemLevel"), nil
for _, fn in ipairs({ itemLevel.UpdateButton_Retail, itemLevel.UpdateButton_Classic }) do
	for i = 1, 20 do
		local name, value = debug.getupvalue(fn, i)
		if name == "texts" then texts = value end
	end
end
check("item level texts found", type(texts), "table")
local function level(button)
	local text = texts[button]
	return text and text:IsShown() and tonumber(text:GetText()) or nil
end

local sectionOf -- item ID to section name, from the first layout
local function look(name, bag, slot)
	local button = ItemButton(ns, name, bag, slot)
	local shown = ns:GetModule(name):GetFrame().buttons[bag * 100 + slot]
	return button, shown:GetSection().name
end
local function checkButtons(what)
	noErrors(what)
	check(what .. ": blocked", table.concat(blocked, " "), "")
	for name, bag in pairs(CONTAINERS) do
		local wrong = { item = 0, link = 0, icon = 0, border = 0, level = 0, count = 0, section = 0 }
		for slot = 1, #CONTENT do
			local item, button, section = BAGS[bag][slot], look(name, bag, slot)
			local id = item and item.id
			local function expect(kind, got, want) if got ~= want then wrong[kind] = wrong[kind] + 1 end end
			local real = button.slot -- with virtual stacks the button may stand for another slot with the same item
			local there = BAGS[button.bag][real]
			expect("item", button:GetItemId(), id)
			expect("item", there and there.id, id)
			expect("link", button:GetItemLink(), C_Container.GetContainerItemLink(bag, slot))
			expect("icon", button.IconTexture:GetTexture(), id and 1000 + id or button.EmptySlotTextureFile)
			if id ~= 5519 then expect("border", button.IconBorder:IsShown() and true or false, id ~= nil and ITEMS[id][2] ~= 1) end
			expect("level", level(button), id and LEVELS[id])
			if not button:GetStack() then expect("count", button.count, item and item.count or 0) end
			expect("section", section, sectionOf[id or 0])
		end
		for kind, n in pairs(wrong) do check(("%s, %s: wrong %s"):format(what, name, kind), n, 0) end
	end
end
-- The game moves the items of a bag one slot on
local function move(bag)
	local items = BAGS[bag]
	local first = items[1]
	for slot = 1, #CONTENT - 1 do items[slot] = items[slot + 1] end
	items[#CONTENT] = first
	fire("BAG_UPDATE", bag) fire("BAG_UPDATE_DELAYED") settle()
end
local function reopen() leaveNPC(BANKER) settle() visitNPC(BANKER) settle() end
-- The S button closes the bags, then asks the game to sort
local function clickSort(name)
	for _, widget in ipairs({ ns:GetModule(name):GetFrame():GetChildren() }) do
		if widget.GetText and widget:GetText() == "S" then return click(widget) end
	end
	error("no sort button in " .. name)
end

for _, stacked in ipairs({ false, true }) do
	local mode = stacked and "stacks" or "no stacks"
	stacks.stackable, stacks.freeSpace = stacked, stacked
	ns:SendMessage("AdiBags_FiltersChanged")
	reopen()
	sectionOf = {}
	reopen()
	for slot, id in ipairs(CONTENT) do
		local item = BAGS[6][slot]
		sectionOf[item and item.id or 0] = select(2, look("Bank", 6, slot))
	end
	checkButtons(mode .. ", open")

	-- The game's own sort, also what other addons call: the windows stay open
	C_Container.SortBank(Enum.BankType.Character) move(6) checkButtons(mode .. ", bank sorted")
	C_Container.SortBank(Enum.BankType.Character) move(6) reopen() checkButtons(mode .. ", bank sorted and reopened")
	C_Container.SortBags() move(0) checkButtons(mode .. ", backpack sorted at the bank")
	clickSort("Bank") move(6) reopen() checkButtons(mode .. ", bank S button")
	clickSort("Backpack") move(0) reopen() checkButtons(mode .. ", backpack S button")
	inCombat = true
	C_Container.SortBank(Enum.BankType.Character) move(6) C_Container.SortBags() move(0) checkButtons(mode .. ", sorted in combat")
	inCombat = false
end
finish("stalebuttons")
