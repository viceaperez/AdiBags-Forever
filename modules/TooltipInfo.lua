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

local addonName, addon = ...
local L = addon.L

--<GLOBALS
local _G = _G
local format = _G.format
local GameTooltip = _G.GameTooltip
local LibStub = _G.LibStub
local IsAltKeyDown = _G.IsAltKeyDown
local IsControlKeyDown = _G.IsControlKeyDown
local IsModifierKeyDown = _G.IsModifierKeyDown
local IsShiftKeyDown = _G.IsShiftKeyDown
local TooltipDataProcessor = _G.TooltipDataProcessor
local pairs = _G.pairs
local setmetatable = _G.setmetatable
local tconcat = _G.table.concat
local tinsert = _G.tinsert
local tsort = _G.table.sort
local unpack = _G.unpack
local wipe = _G.wipe
--GLOBALS>

local mod = addon:NewModule('TooltipInfo', 'ABEvent-1.0', 'AceHook-3.0')
mod.uiName = L['Tooltip information']
mod.uiDesc = L['Add more information in tooltips related to items in your bags.']

function mod:OnInitialize()
	self.db = addon.db:RegisterNamespace(self.name, {profile={
		item = 'any',
		container = 'any',
		filter = 'any',
	}})
end

function mod:OnEnable()
	if self.hooked then return end
	self.hooked = true

	-- With LibTipBroker (TipBroker installed) the library draws the lines, in the player's order and style.
	local TipBroker = TooltipDataProcessor and LibStub('LibTipBroker-1.0', true)
	if TipBroker then
		TipBroker:RegisterProvider({
			id = addonName,
			types = { 'item' },
			lines = {
				{ key = 'item', label = L["Item information"] },
				{ key = 'container', label = L["Container information"] },
				{ key = 'filter', label = L["Filtering information"] },
			},
			describe = function(out, _, tooltip)
				if tooltip == GameTooltip and self:IsEnabled() then
					self:Describe(out, tooltip)
				end
			end,
		})
	elseif TooltipDataProcessor then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
			if tooltip == GameTooltip and self:IsEnabled() then
				self:OnTooltipSetItem(tooltip)
			end
		end)
	else
		GameTooltip:HookScript('OnTooltipSetItem', function(tooltip)
			if self:IsEnabled() then
				self:OnTooltipSetItem(tooltip)
			end
		end)
	end
end

function mod:GetOptions()
	local modMeta = { __index = {
		type = "select",
		width = "double",
		values = {
			never = L["Never"],
			shift = L["When shift is held down"],
			ctrl = L["When ctrl is held down"],
			alt = L["When alt is held down"],
			any = L["When any modifier key is held down"],
			always = L["Always"],
		},
	}}
	return {
		item = setmetatable({
			name = L["Show item information..."],
			order = 10,
		}, modMeta),
		container = setmetatable({
			name = L["Show container information..."],
			order = 20,
		}, modMeta),
		filter = setmetatable({
			name = L["Show filtering information..."],
			order = 30,
		}, modMeta),
	}, addon:GetOptionHandler(self)
end

local modifierTests = {
	never = function() end,
	always = function() return true end,
	any = IsModifierKeyDown,
	shift = IsShiftKeyDown,
	ctrl = IsControlKeyDown,
	alt = IsAltKeyDown,
}

local function TestModifier(name)
	return modifierTests[mod.db.profile[name] or "never"]()
end

local t = {}
local GetBagSlotFromId = addon.GetBagSlotFromId

-- Options of the lines: the same tables every time
local ITEM, ITEM_TITLE = { key = 'item' }, { key = 'item', color = { 1, 1, 1 } }
local CONTAINER, CONTAINER_TITLE = { key = 'container' }, { key = 'container', color = { 1, 1, 1 } }
local FILTER, FILTER_TITLE = { key = 'filter' }, { key = 'filter', color = { 1, 1, 1 } }

-- Without LibTipBroker: draws what Describe says straight onto the game's tooltip.
local direct = {}
function direct:Blank() GameTooltip:AddLine(" ") end
function direct:Line(text, opts) GameTooltip:AddLine(text, unpack(opts.color)) end
function direct:Double(left, right) GameTooltip:AddDoubleLine(left, right) end

function mod:OnTooltipSetItem(tooltip)
	local numLines = tooltip:NumLines()
	self:Describe(direct, tooltip)
	if tooltip:NumLines() > numLines then
		tooltip:Show()
	end
end

-- Says which lines the tooltip gets, through out:Blank, out:Line and out:Double
function mod:Describe(out, tooltip)
	local button = tooltip:GetOwner()
	if not button then return end
	local bag, slot, container = button.bag, button.slot, button.container
	if not (bag and slot and container) then return end

	local slotData = container.content[bag][slot]

	local stack = button:GetStack()
	if stack then
		button = stack
	end

	if slotData.link and TestModifier("item") then
		out:Blank()
		out:Line(L["Item information"], ITEM_TITLE)
		out:Double(L["Maximum stack size"], slotData.maxStack, ITEM)
		out:Double(L["AH category"], slotData.class, ITEM)
		out:Double(L["AH subcategory"], slotData.subclass, ITEM)
	end

	if TestModifier("container") then
		out:Blank()
		out:Line(L["Container information"], CONTAINER_TITLE)
		local vBag, vSlot = bag, slot
		if stack then
			wipe(t)
			for slotId in pairs(stack.slots) do
				tinsert(t, format("(%d,%d)", GetBagSlotFromId(slotId)))
			end
			if #t > 1 then
				tsort(t)
				out:Double(L["Virtual stack slots"], tconcat(t, ", "), CONTAINER)
				vBag, vSlot = nil, nil
			end
		end
		if vBag and vSlot then
			out:Double(L["Bag number"], vBag, CONTAINER)
			out:Double(L["Slot number"], vSlot, CONTAINER)
		end
	end

	if TestModifier("filter") then
		out:Blank()
		out:Line(L["Filtering information"], FILTER_TITLE)
		out:Double(L["Filter"], button.filterName or "-", FILTER)
		local section = button:GetSection()
		out:Double(L["Section"], section.name or "-", FILTER)
		out:Double(L["Category"], section.category or "-", FILTER)
	end
end
