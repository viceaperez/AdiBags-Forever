-- SPDX-License-Identifier: GPL-3.0-or-later
-- An item dropped on the title of the window gets a new subcategory of its category, in combat too.
assert(loadstring(WOW, "@wow.lua"))()
local popup
StaticPopup_Show = function(which, text1, text2, data) popup = { which = which, category = text1, link = text2, data = data } return popup end
for slot, id in ipairs({ 2589, 118, 1482, 5519, 6948 }) do put(0, slot, id, 1) end
C_NewItems.IsNewItem = function(_, slot) return slot == 2 end -- the potion is new, so it is under Recent Items
local ns = LoadAdiBags()
debug.setstacktaint(nil)
ns:GetModule("NewItem").db.profile.highlight = "none"
ToggleAllBags() wait() wait(1)
debug.setstacktaint(nil)
local title, filter = ns:GetModule("Backpack"):GetFrame().Anchor, ns:GetModule("FilterOverride")
local overrides = filter.db.profile.overrides

local function drop(slot, how)
	popup = nil
	C_Container.PickupContainerItem(0, slot) fire("CURSOR_CHANGED")
	how(title)
	fire("CURSOR_CHANGED") wait()
	noErrors("drop slot " .. slot)
end
-- What the game does with the dialog: Accept or Enter; true keeps it open
local function answer(text, enter)
	local dialog, hidden = {}, false
	local box = { GetText = function() return text end, GetParent = function() return dialog end }
	function dialog:GetEditBox() return box end
	function dialog:Hide() hidden = true end
	local info = StaticPopupDialogs[popup.which]
	if enter then info.EditBoxOnEnterPressed(box, popup.data) else hidden = not info.OnAccept(dialog, popup.data) end
	wait() wait(1)
	noErrors("answer " .. text)
	return hidden
end

drop(1, drag)
check("cloth: category", popup and popup.category, "Trade Goods")
check("cloth: off the cursor", GetCursorInfo(), nil)
check("no name: stays open", answer("  "), false)
check("no name: nothing saved", overrides[2589], nil)
check("cloth: closes", answer(" First#Aid| "), true)
check("cloth: saved", overrides[2589], "Trade Goods#FirstAid")
check("cloth: shown", Sections(ns, "Backpack").FirstAid, "Linen Cloth x1")

drop(1, drag)
check("again: same category", popup and popup.category, "Trade Goods")
drop(2, click)
check("new potion, by click: its real category", popup and popup.category, "Consumable")
drop(3, drag)
check("sword: category", popup and popup.category, "Equipment")
inCombat = true
drop(4, drag)
check("quest item, in combat: category", popup and popup.category, "Quest")
check("quest item: Enter closes", answer("***", true), true)
check("quest item: shown", Sections(ns, "Backpack")["***"], "Iron Pike x1")
inCombat = false

popup = nil
click(title) click(title, "RightButton")
check("click without an item", popup, nil)
noErrors("click without an item")
filter:Disable() wait()
drop(3, drag)
check("manual filtering off", popup, nil)
ClearCursor()
finish("titledrop")
