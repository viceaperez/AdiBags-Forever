-- SPDX-License-Identifier: GPL-3.0-or-later
-- Font colors, theme colors, and the mark on the items of a hovered bag, in combat too.
assert(loadstring(WOW, "@wow.lua"))()
for slot, id in ipairs({ 2589, 118, 1482 }) do put(0, slot, id, 1) end
for slot, id in ipairs({ 118, 2840 }) do put(1, slot, id, 1) end
local ns = LoadAdiBags()
debug.setstacktaint(nil)
ToggleAllBags() wait() wait(1)
debug.setstacktaint(nil)
local frame, theme = ns:GetModule("Backpack"):GetFrame(), ns.db.profile.theme

-- What the game was last told to draw
local drawn = {}
for _, kind in ipairs({ "bagFont", "sectionFont" }) do
	ns.fonts.backpack[kind].SetTextColor = function(_, r, g, b) drawn[kind] = r .. " " .. g .. " " .. b end
end
frame.SetBackdropColor = function(_, r, g, b, a) drawn.background = table.concat({ r, g, b, a }, " ") end

local font = ns.fonts.backpack.bagFont
font:SetSetting({ "color" }, 1, 0, 0)
check("font color, same red", drawn.bagFont, "1 0 0")
drawn.bagFont = nil
font:SetSetting({ "color" }, 1, 0, 0)
check("same font color", drawn.bagFont, nil)

ns:NewTheme("mine") ns:SetTheme("mine")
theme.backpack.color[1], theme.backpack.color[4] = 0.5, 0.25
ns.fonts.backpack.sectionFont:SetSetting({ "color" }, 0, 1, 0)
ns:SaveTheme()
ns:NewTheme("other") ns:SetTheme("other")
theme.backpack.color[1], theme.backpack.color[4] = 0.75, 1
ns.fonts.backpack.sectionFont:SetSetting({ "color" }, 0, 0, 1)
ns:SaveTheme()
wipe(drawn)
ns.fonts.bank.sectionFont.SetTextColor = function(_, r, g, b) drawn.bank = r .. " " .. g .. " " .. b end
ns:SetTheme("mine")
check("theme font, bank not opened yet", drawn.bank, "1 1 1")
check("theme background", drawn.background, "0.5 0 0 0.25")
check("theme section font", drawn.sectionFont, "0 1 0")
check("theme title font", drawn.bagFont, "1 0 0")
check("the other theme keeps its color", theme.themes.other.backpack.color[1], 0.75)
ns:SetTheme("other")
check("back to the other", drawn.background, "0.75 0 0 1")
theme.themes.other.backpack.color = nil
ns:SetTheme("other")
check("theme without a color", drawn.background, "0.75 0 0 1")
noErrors("themes")

local function marks()
	local list = {}
	for slotId, button in pairs(frame.buttons) do
		local real = button:GetRealButton()
		if real and real.BagHighlight and real.BagHighlight:IsShown() then
			local bag, slot = ns.GetBagSlotFromId(slotId)
			list[#list + 1] = bag .. ":" .. slot
		end
	end
	table.sort(list)
	return table.concat(list, " ")
end
frame.BagSlotPanel:Show() wait()
local icon
for _, button in ipairs(frame.BagSlotPanel.buttons) do if button.bag == 1 then icon = button end end
for _, combat in ipairs({ false, true }) do
	inCombat = combat
	local what = combat and "combat: " or ""
	icon:OnEnter()
	check(what .. "marked", marks(), "1:1 1:2")
	icon:OnLeave()
	check(what .. "not marked", marks(), "")
end
inCombat = false
icon:OnEnter()
frame.BagSlotPanel:Hide()
check("panel closed", marks(), "")

-- One button for a stack over both bags
ns.db.profile.virtualStacks.stackable, ns.db.profile.virtualStacks.others = true, true
ns:SendMessage("AdiBags_FiltersChanged") wait() wait(1)
frame.BagSlotPanel:Show() wait()
icon:OnEnter()
check("stack marked", marks():find("1:1", 1, true) ~= nil, true)
icon:OnLeave()
check("stack not marked", marks(), "")
check("blocked", table.concat(blocked, " "), "")
noErrors("highlight")
finish("themes")
