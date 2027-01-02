--[[
AdiBags Forever - what Scrap sells as junk goes to the Junk section.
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

local Scrap = _G.Scrap2
if not Scrap or type(Scrap.GetTag) ~= 'function' then return end

local L = addon.L

--<GLOBALS
local _G = _G
local DoesItemExist = _G.C_Item.DoesItemExist
local GetItemGUID = _G.C_Item.GetItemGUID
local GetItemSubClassInfo = _G.C_Item.GetItemSubClassInfo
local LibStub = _G.LibStub
local pairs = _G.pairs
local wipe = _G.wipe
--GLOBALS>

local JUNK = GetItemSubClassInfo(_G.Enum.ItemClass.Miscellaneous, 0)
local MERCHANT = Scrap.Enum.Merchant
local WildAddon = LibStub('WildAddon-1.1') -- what Scrap sends its signals with

-- Right below Junk (85), above new items (80)
local mod = addon:RegisterFilter('Scrap', 84, 'ABEvent-1.0', 'ABBucket-1.0')
mod.uiName = L['Scrap integration']
mod.uiDesc = L['Put the items Scrap sells as junk, tagged by you or by its own rules, in the "Junk" section. Items on the exclude list of the Junk filter stay out.']

-- What this filter answered last: [slotId] = slot data, and [slotId] = is junk
local filtered, answers = {}, {}

function mod:OnEnable()
	local function refresh() self:Refresh() end
	WildAddon.Register(self, Scrap.Tag .. 'LIST_CHANGED', refresh)
	WildAddon.Register(self, Scrap.Tag .. 'TAGS_CHANGED', refresh)
	-- Scrap's rules compare items with the gear worn and the character's level; its settings load at login
	self:RegisterBucketEvent({ 'PLAYER_EQUIPMENT_CHANGED', 'PLAYER_LEVEL_UP', 'PLAYER_ENTERING_WORLD' }, 0.2, 'Refresh')
end

function mod:OnDisable()
	WildAddon.UnregisterAll(self)
	wipe(filtered)
	wipe(answers)
end

-- Asked per slot: Scrap's rules can tell a soulbound copy from one that is not
local function IsScrapJunk(slotData)
	if not Scrap.List then return false end -- it has not loaded its settings yet
	local location = slotData.itemLocation
	return Scrap:GetTag(slotData.itemId, location and DoesItemExist(location) and location or nil) == MERCHANT
end

function mod:Filter(slotData)
	local isJunk = IsScrapJunk(slotData)
	filtered[slotData.slotId], answers[slotData.slotId] = slotData, isJunk
	if isJunk and not addon:GetModule('Junk').db.profile.exclude[slotData.itemId] then
		return JUNK
	end
end

-- Sorts the bags again only if the answer changed for an item that is still in its slot
function mod:Refresh()
	local outdated = false
	for slotId, slotData in pairs(filtered) do
		local location = slotData.itemLocation
		-- The bank's items can only be read at the bank
		if DoesItemExist(location) and GetItemGUID(location) == slotData.guid and IsScrapJunk(slotData) ~= answers[slotId] then
			filtered[slotId], answers[slotId] = nil, nil
			outdated = true
		end
	end
	if outdated then
		self:SendMessage('AdiBags_FiltersChanged')
	end
end
