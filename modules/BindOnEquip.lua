--[[
AdiBags Forever - a section for gear that is not soulbound yet.
Copyright 2026 Vichaoss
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
local BIND_ON_EQUIP = _G.Enum.ItemBindType.LE_ITEM_BIND_ON_EQUIP
local DoesItemExist = _G.C_Item.DoesItemExist
local GetItemGUID = _G.C_Item.GetItemGUID
local IsBound = _G.C_Item.IsBound
local C_TransmogCollection = _G.C_TransmogCollection
local ipairs = _G.ipairs
local pairs = _G.pairs
local wipe = _G.wipe
--GLOBALS>

-- Above Equipment (60), below quest items, new items and equipment sets
local mod = addon:RegisterFilter('BindOnEquip', 61, 'ABEvent-1.0', 'ABBucket-1.0')
mod.uiName = L['Gear that is not soulbound']
mod.uiDesc = L['Put gear you can still sell or trade (bind on equip, not soulbound yet) in its own section.']

local EQUIPMENT = L['Equipment']
local BOE = L['BoE']
local BOE_NEW_LOOK = L['BoE, new look']

-- Can be equipped, but is not gear
local NOT_GEAR = {
	[''] = true,
	INVTYPE_AMMO = true,
	INVTYPE_BAG = true,
	INVTYPE_NON_EQUIP_IGNORE = true,
	INVTYPE_QUIVER = true,
}

-- What this filter answered last: [slotId] = slot data, and [slotId] = section name
local filtered, answers = {}, {}

function mod:OnInitialize()
	self.db = addon.db:RegisterNamespace(self.moduleName, { profile = { splitNewLooks = true } })
end

function mod:OnEnable()
	-- Gear can become soulbound where it is (enchanting it), and a look can be collected from another item, also away from the bank
	self:RegisterBucketEvent({
		'BAG_UPDATE_DELAYED',
		'PLAYER_INTERACTION_MANAGER_FRAME_SHOW',
		'TRANSMOG_COLLECTION_SOURCE_ADDED',
		'TRANSMOG_COLLECTION_SOURCE_REMOVED',
	}, 0.2, 'Refresh')
end

function mod:OnDisable()
	wipe(filtered)
	wipe(answers)
end

-- Whether the Collections lack the look of an item, from any source. False for items without a look, like rings.
local function IsNewLook(link)
	local lookId, itemSourceId = C_TransmogCollection.GetItemInfo(link)
	if not lookId or C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance(itemSourceId) then return false end
	for _, sourceId in ipairs(C_TransmogCollection.GetAllAppearanceSources(lookId) or {}) do
		if C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance(sourceId) then
			return false
		end
	end
	return true
end

function mod:GetSectionName(slotData)
	if slotData.bindType ~= BIND_ON_EQUIP or NOT_GEAR[slotData.equipSlot or ''] then return end
	local location = slotData.itemLocation
	if not DoesItemExist(location) or IsBound(location) then return end
	return self.db.profile.splitNewLooks and IsNewLook(slotData.link) and BOE_NEW_LOOK or BOE
end

function mod:Filter(slotData)
	local name = self:GetSectionName(slotData)
	filtered[slotData.slotId], answers[slotData.slotId] = name and slotData, name
	if name then
		return name, EQUIPMENT
	end
end

-- Sorts the bags again only if an item that is still in its slot now belongs elsewhere
function mod:Refresh()
	local outdated = false
	for slotId, slotData in pairs(filtered) do
		local location = slotData.itemLocation
		-- The bank's items can only be read at the bank
		if DoesItemExist(location) and GetItemGUID(location) == slotData.guid and self:GetSectionName(slotData) ~= answers[slotId] then
			filtered[slotId], answers[slotId] = nil, nil
			outdated = true
		end
	end
	if outdated then
		self:SendMessage('AdiBags_FiltersChanged')
	end
end

function mod:GetOptions()
	return {
		splitNewLooks = {
			name = L['Separate looks you have not collected'],
			desc = L['Put gear whose look is not in your Collections yet in a section of its own.'],
			type = 'toggle',
			width = 'double',
			order = 10,
		},
	}, addon:GetOptionHandler(self, true)
end
