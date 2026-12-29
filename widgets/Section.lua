--[[
AdiBags - Adirelle's bag addon.
Copyright 2010-2021 Adirelle (adirelle@gmail.com)
All rights reserved.

This file is part of AdiBags.

AdiBags is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

AdiBags is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with AdiBags.  If not, see <http://www.gnu.org/licenses/>.
--]]

local addonName = ...
---@class AdiBags: AceAddon
local addon = LibStub('AceAddon-3.0'):GetAddon(addonName)
local L = addon.L

--<GLOBALS
local _G = _G
local ceil = _G.ceil
local CreateFont = _G.CreateFont
local CreateFrame = _G.CreateFrame
local floor = _G.floor
local format = _G.format
local GetItemInfo = _G.C_Item.GetItemInfo
local ipairs = _G.ipairs
local max = _G.max
local min = _G.min
local next = _G.next
local pairs = _G.pairs
local setmetatable = _G.setmetatable
local strjoin = _G.strjoin
local strsplit = _G.strsplit
local tinsert = _G.tinsert
local tostring = _G.tostring
local tsort = _G.table.sort
local unpack = _G.unpack
local wipe = _G.wipe
--GLOBALS>

local BuildSectionKey = addon.BuildSectionKey

local ITEM_SIZE = addon.ITEM_SIZE
local LOOKS = addon.SECTION_LOOKS

function addon:GetSectionLook()
	return self.db.profile.sectionBorders and LOOKS.bordered or LOOKS.spaced
end

--------------------------------------------------------------------------------
-- Section ordering
--------------------------------------------------------------------------------

local categoryOrder = {
	[L["Free space"]] = -100,
	[L["Reagent Free space"]] = -101
}

function addon:SetCategoryOrder(name, order)
	categoryOrder[name] = order
end

function addon:SetCategoryOrders(t)
	for name, order in pairs(t) do
		categoryOrder[name] = order
	end
end

function addon:IterateCategories()
	return pairs(categoryOrder)
end

function addon:GetCategoryOrder(name)
	return categoryOrder[name] or 0
end

--------------------------------------------------------------------------------
-- Initialization and release
--------------------------------------------------------------------------------

local sectionClass, sectionProto = addon:NewClass("Section", "Frame", "ABEvent-1.0")
local sectionPool = addon:CreatePool(sectionClass, "AcquireSection")

function sectionProto:OnCreate()
	self.buttons = {}
	self.slots = {}
	self.freeSlots = {}

	local header = CreateFrame("Button", nil, self)
	header.section = self
	header:EnableMouse(true)
	header:SetText("DUMMY")
	header:GetFontString():SetAllPoints()
	addon.SetupTooltip(header, function(header, tooltip) return self:ShowHeaderTooltip(header, tooltip) end, "ANCHOR_NONE")
	self.Header = header
	self:SendMessage('AdiBags_SectionCreated', self)

	self:SetScript('OnShow', self.OnShow)
	self:SetScript('OnHide', self.OnHide)
end

function sectionProto:OnShow()
	for button in pairs(self.buttons) do
		button:Show()
	end
end

function sectionProto:OnHide()
	for button in pairs(self.buttons) do
		button:Hide()
	end
end

function sectionProto:ToString()
	return format("Section[%q,%q]", tostring(self.name), tostring(self.category))
end

function sectionProto:OnAcquire(container, name, category)
	self:SetParent(container)
	self.look = addon:GetSectionLook()
	self.stretch = 0
	self:UpdateLook()
	self.name = name
	self.category = category or name
	self.key = BuildSectionKey(name, category)
	self:SetSizeInSlots(0, 0)
	self.count = 0
	self.total = 0
	self.height = 0
	self.container = container
	self:RegisterMessage('AdiBags_OrderChanged', 'FullLayout')
	self.Header:SetNormalFontObject(addon.fonts[string.lower(container.name)].sectionFont)
	self:UpdateTitle()
	self:UpdateHeaderScripts()
end

function sectionProto:OnRelease()
	wipe(self.freeSlots)
	wipe(self.slots)
	wipe(self.buttons)
	self.name = nil
	self.category = nil
	self.container = nil
	self.total = 0
	self.height = 0
end

-- "Group (Subgroup)", such as "Trade Goods (Tailoring)"
function sectionProto:GetTitle()
	-- The category of the Recent Items section is the bag's name
	if self.category == self.name or self.category == self.container.name then
		return self.name
	end
	return format("%s (%s)", self.category, self.name)
end

-- A section of few items is narrow: when the whole title does not fit, show the subgroup alone. The tooltip has it all.
function sectionProto:UpdateTitle()
	local header, title = self.Header, self:GetTitle()
	header:SetText(title)
	if title ~= self.name and header:GetFontString():GetUnboundedStringWidth() > self:GetWidth() + self.stretch + self.look.headerOverflow - self.look.padding then
		header:SetText(self.name)
	end
end

function sectionProto:UpdateFont()
	local font
	if self.container.isReagentBank then
		font = addon.fonts.reagentBank.sectionFont
		self.Header:SetNormalFontObject(font)
		font:ApplySettings()
	else
		font = addon.fonts[string.lower(self.container.name)].sectionFont
		self.Header:SetNormalFontObject(font)
		font:ApplySettings()
	end
	self:UpdateTitle()
end

function sectionProto:GetOrder()
	return self.category and categoryOrder[self.category] or 0
end

function sectionProto:GetKey()
	return self.key
end

function sectionProto:IsCollapsed()
	return addon.db.char.collapsedSections[self.key]
end

function sectionProto:SetCollapsed(collapsed)
	collapsed = not not collapsed
	if addon.db.char.collapsedSections[self.key] ~= collapsed then
		addon.db.char.collapsedSections[self.key] = collapsed
		if collapsed then
			self:Hide()
		else
			self:Show()
		end
		self:SendMessage('AdiBags_LayoutChanged')
	end
end

--------------------------------------------------------------------------------
-- Section hooks
--------------------------------------------------------------------------------

local scriptDispatcher = LibStub('CallbackHandler-1.0'):New(addon, 'RegisterSectionHeaderScript', 'UnregisterSectionHeaderScript', 'UnregisterAllSectionHeaderScripts')

local DispatchOnClick = function(...) return scriptDispatcher:Fire('OnClick', ...) end
local DispatchOnReceiveDrag = function(...) return scriptDispatcher:Fire('OnReceiveDrag', ...) end

function sectionProto:ShowHeaderTooltip(header, tooltip)
	local self = header.section
	tooltip:SetPoint("BOTTOMRIGHT", self.container, "TOPRIGHT", 0, 4)
	tooltip:AddLine(self:GetTitle(), 1, 1, 1)
	scriptDispatcher:Fire('OnTooltipUpdate', header, tooltip)
end

local usedScripts = {}

function sectionProto:UpdateHeaderScripts()
	local header = self.Header
	if usedScripts.OnClick and not header:GetScript('OnClick') then
		header:SetScript('OnClick', DispatchOnClick)
		header:RegisterForClicks("AnyUp")
	elseif not usedScripts.OnClick and header:GetScript('OnClick') then
		header:SetScript('OnClick', nil)
		header:RegisterForClicks()
	end
	if usedScripts.OnReceiveDrag and not header:GetScript('OnReceiveDrag') then
		header:SetScript('OnReceiveDrag', DispatchOnReceiveDrag)
	elseif not usedScripts.OnReceiveDrag and header:GetScript('OnReceiveDrag') then
		header:SetScript('OnReceiveDrag', nil)
	end
end

function scriptDispatcher:OnUsed(_, name)
	if name == "OnClick" or name == "OnReceiveDrag" or name == "OnTooltipUpdate" then
		addon:Debug('Used SectionHeaderScript', name)
		usedScripts[name] = true
		for section in sectionPool:IterateActiveObjects() do
			section:UpdateHeaderScripts()
		end
	end
end

function scriptDispatcher:OnUnused(_, name)
	if name == "OnClick" or name == "OnReceiveDrag" or name == "OnTooltipUpdate" then
		addon:Debug('Used SectionHeaderScript', name)
		usedScripts[name] = nil
		for section in sectionPool:IterateActiveObjects() do
			section:UpdateHeaderScripts()
		end
	end
end

--------------------------------------------------------------------------------
-- Button handling
--------------------------------------------------------------------------------

function sectionProto:AddItemButton(slotId, button)
	if self.buttons[button] then
		return
	end
	button:SetSection(self)
	self.count = self.count + 1
	self.buttons[button] = slotId
	if self:IsCollapsed() then
		return button:Hide()
	end
	local index = next(self.freeSlots)
	if not index then
		return button:Hide()
	end
	self:PutButtonAt(button, index)
	button:Show()
end

function sectionProto:RemoveItemButton(button)
	if not self.buttons[button] then
		return
	end
	local index = self.slots[button]
	if index and index <= self.total then
		self.freeSlots[index] = true
	end
	self.count = self.count - 1
	self.slots[button] = nil
	self.buttons[button] = nil
	if button:GetSection() == self then
		button:SetSection(nil)
	end
end

function sectionProto:Clear()
	for button in pairs(self.buttons) do
		button:SetSection(nil)
	end
end

function sectionProto:IsEmpty()
	return self.count == 0
end

--------------------------------------------------------------------------------
-- Iterating
--------------------------------------------------------------------------------

function sectionProto:IterateContainerSlots()
	local button, iter, data
	return function(_, previous)
		while true do
			if not iter then
				button = next(self.buttons, button)
				if not button then
					return
				end
				iter, data, previous = button:IterateSlots()
			end
			local slotId, bag, slot, itemId, count = iter(data, previous)
			if slotId then
				return slotId, bag, slot, itemId, count
			end
			iter, data, previous = nil
		end
	end
end

--------------------------------------------------------------------------------
-- Layout
--------------------------------------------------------------------------------

function sectionProto:PutButtonAt(button, index)
	local oldIndex = self.slots[button]
	if oldIndex ~= index then
		if oldIndex then
			self.freeSlots[oldIndex] = true
		end
		self.slots[button] = index
		self.freeSlots[index] = nil
	end
	if self.width == 0 then return end
	local row, col = floor((index-1) / self.width), (index-1) % self.width
	local look = self.look
	local offset = ITEM_SIZE + look.item
	button:SetPoint("TOPLEFT", self, "TOPLEFT", look.padding + col * offset, - look.header - row * offset)
end

local function CreateBorderLine(self, from, to, setSize)
	local line = self:CreateTexture(nil, "BORDER")
	line:SetColorTexture(0.6, 0.6, 0.6, 0.7)
	line:SetPoint(from, self, from)
	setSize(line, 1, 1) -- never thinner than a pixel, whatever the scale
	line.to = to
	return line
end

-- Header and border, after a change of the look or of the stretch
function sectionProto:UpdateLook()
	local look, header = self.look, self.Header
	header:SetPoint("TOPLEFT", look.padding, 0)
	header:SetPoint("TOPRIGHT", self.stretch + look.headerOverflow, 0)
	header:SetHeight(look.header)
	if look.border and not self.border then
		self.border = {
			top = CreateBorderLine(self, "TOPLEFT", "TOPRIGHT", PixelUtil.SetHeight),
			bottom = CreateBorderLine(self, "BOTTOMLEFT", "BOTTOMRIGHT", PixelUtil.SetHeight),
			left = CreateBorderLine(self, "TOPLEFT", "BOTTOMLEFT", PixelUtil.SetWidth),
			right = CreateBorderLine(self, "TOPRIGHT", "BOTTOMRIGHT", PixelUtil.SetWidth),
		}
	end
	if self.border then
		for side, line in pairs(self.border) do
			line:SetShown(look.border or false)
			line:SetPoint(line.to, self, line.to, side == "left" and 0 or self.stretch, 0)
		end
		self.border.right:SetPoint("TOPRIGHT", self, "TOPRIGHT", self.stretch, 0)
	end
end

-- Extends the title and the border to the right, without making room for more items
function sectionProto:SetStretch(stretch)
	if self.stretch == stretch then return end
	self.stretch = stretch
	self:UpdateLook()
	self:UpdateTitle()
end

function sectionProto:SetSizeInSlots(width, height)
	local look = addon:GetSectionLook()
	if self.width == width and self.height == height and self.look == look then return end
	if self.look ~= look then
		self.look = look
		self:UpdateLook()
	end
	self.width, self.height, self.total = width, height, width * height

	if width == 0 or height == 0 then
		self:SetSize(0.5, 0.5)
	else
		self:SetSize(
			(ITEM_SIZE + look.item) * width - look.item + 2 * look.padding,
			look.header + (ITEM_SIZE + look.item) * height - look.item + look.padding
		)
	end
	if self.container then self:UpdateTitle() end
	self:Debug('SetSizeInSlots', width, height, '=>', self:GetSize())
	return true
end

function sectionProto:Layout()
	-- NOOP
end

local CompareButtons
local buttonOrder = {}
local loadingLinks = {}
function sectionProto:FullLayout()
	if not self:IsVisible() then
		return
	elseif self:IsCollapsed() then
		return self:Hide()
	end

	if self.total < 0 or self.count < 0 then
		return
	end

	wipe(buttonOrder) -- an error in an earlier layout may have left buttons behind
	wipe(loadingLinks)
	for button in pairs(self.buttons) do
		button:Show()
		tinsert(buttonOrder, button)
	end
	tsort(buttonOrder, CompareButtons)

	self:Debug('FullLayout', #buttonOrder, 'buttons')

	local slots, freeSlots = self.slots, self.freeSlots
	wipe(freeSlots)
	wipe(slots)
	for index, button in ipairs(buttonOrder) do
		self:PutButtonAt(button, index)
	end
	for index = self.count + 1, self.total do
		freeSlots[index] = true
	end

	wipe(buttonOrder)
end

--------------------------------------------------------------------------------
-- Item sorting
--------------------------------------------------------------------------------

local EQUIP_LOCS = {
	INVTYPE_AMMO = 0,
	INVTYPE_HEAD = 1,
	INVTYPE_NECK = 2,
	INVTYPE_SHOULDER = 3,
	INVTYPE_BODY = 4,
	INVTYPE_CHEST = 5,
	INVTYPE_ROBE = 5,
	INVTYPE_WAIST = 6,
	INVTYPE_LEGS = 7,
	INVTYPE_FEET = 8,
	INVTYPE_WRIST = 9,
	INVTYPE_HAND = 10,
	INVTYPE_FINGER = 11,
	INVTYPE_TRINKET = 13,
	INVTYPE_CLOAK = 15,
	INVTYPE_WEAPON = 16,
	INVTYPE_SHIELD = 17,
	INVTYPE_2HWEAPON = 16,
	INVTYPE_WEAPONMAINHAND = 16,
	INVTYPE_WEAPONOFFHAND = 17,
	INVTYPE_HOLDABLE = 17,
	INVTYPE_RANGED = 18,
	INVTYPE_THROWN = 18,
	INVTYPE_RANGEDRIGHT = 18,
	INVTYPE_RELIC = 18,
	INVTYPE_TABARD = 19,
	INVTYPE_BAG = 20,
}

-- GetItemInfo with one answer per item for a whole sort, even if the item's data arrives meanwhile
local itemInfoCache = {}
local function GetSortInfo(link)
	local info = itemInfoCache[link]
	if not info then
		if loadingLinks[link] then return end
		info = { GetItemInfo(link) }
		if not info[1] then
			loadingLinks[link] = true
			return
		end
		itemInfoCache[link] = info
	end
	return unpack(info, 1, 9)
end

local sortingFuncs = {

	default = function(linkA, linkB, nameA, nameB)
		local _, _, qualityA, levelA, _, classA, subclassA, _, equipSlotA = GetSortInfo(linkA)
		local _, _, qualityB, levelB, _, classB, subclassB, _, equipSlotB = GetSortInfo(linkB)
		local equipLocA = EQUIP_LOCS[equipSlotA or ""]
		local equipLocB = EQUIP_LOCS[equipSlotB or ""]
		if equipLocA ~= equipLocB then
			if equipLocA and equipLocB then
				return equipLocA < equipLocB
			end
			return equipLocA ~= nil -- equipment first
		elseif classA ~= classB then
			return classA < classB
		elseif subclassA ~= subclassB then
			return subclassA < subclassB
		elseif qualityA ~= qualityB then
			return qualityA > qualityB
		elseif levelA ~= levelB then
			return levelA > levelB
		else
			return nameA < nameB
		end
	end,

	byName = function(linkA, linkB, nameA, nameB)
		return nameA < nameB
	end,

	byQualityAndLevel = function(linkA, linkB, nameA, nameB)
		local _, _, qualityA, levelA = GetSortInfo(linkA)
		local _, _, qualityB, levelB = GetSortInfo(linkB)
		if qualityA ~= qualityB then
			return qualityA > qualityB
		elseif levelA ~= levelB then
			return levelA > levelB
		else
			return nameA < nameB
		end
	end,

}

local currentSortingFunc = sortingFuncs.default

local itemCompareCache = setmetatable({}, {
	__index = function(t, key)
		local linkA, linkB = strsplit(';', key, 2)
		local nameA, nameB = GetSortInfo(linkA), GetSortInfo(linkB)
		if nameA and nameB then
			local result = currentSortingFunc(linkA, linkB, nameA, nameB)
			if not result and not currentSortingFunc(linkB, linkA, nameB, nameA) then
				result = linkA < linkB
			end
			t[key] = result
			return result
		elseif nameA or nameB then
			return nameA ~= nil -- items still loading last
		else
			return linkA < linkB
		end
	end
})

function addon:SetSortingOrder(order)
	local func = sortingFuncs[order]
	if func and func ~= currentSortingFunc then
		self:Debug('SetSortingOrder', order, func)
		currentSortingFunc = func
		wipe(itemCompareCache)
		self:SendMessage('AdiBags_OrderChanged')
	end
end

function CompareButtons(a, b)
	local linkA, linkB = a:GetItemLink(), b:GetItemLink()
	if linkA and linkB then
		if linkA ~= linkB then
			return itemCompareCache[format("%s;%s", linkA, linkB)]
		else
			return a:GetCount() > b:GetCount()
		end
	elseif not linkA and not linkB then
		local famA, famB = a:GetBagFamily(), b:GetBagFamily()
		if famA and famB and famA ~= famB then
			return famA < famB
		end
	end
	return (linkA and 1 or 0) > (linkB and 1 or 0)
end
