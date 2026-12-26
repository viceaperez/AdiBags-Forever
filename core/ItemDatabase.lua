--[[
AdiBags - Adirelle's bag addon.
Copyright 2010-2023 Adirelle (adirelle@gmail.com)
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

--<GLOBALS
local _G = _G
local GetItemInfo = _G.C_Item.GetItemInfo
local TRADE_GOODS = _G.Enum.ItemClass.Tradegoods
local CONSUMABLE = _G.Enum.ItemClass.Consumable
local UNKNOWN = _G.UNKNOWN
--GLOBALS>

local addonName, addon = ...
local L = addon.L

---@cast addon +AdiBags

---@class ItemDatabase
local ItemDatabase = {}

-- Get an AdiBags @ItemInfo table for the given item link or id.
---@param linkOrID string|number The link or item id to get @ItemInfo for.
---@return ItemInfo
function ItemDatabase:GetItem(linkOrID)
  local itemName, itemLink, itemQuality,
  itemLevel, itemMinLevel, itemType, itemSubType,
  itemStackCount, itemEquipLoc, itemTexture,
  sellPrice, classID, subclassID, bindType, expacID,
  setID, isCraftingReagent = GetItemInfo(linkOrID)

  return {
    itemName = itemName,
    itemLink = itemLink,
    itemQuality = itemQuality,
    itemLevel = itemLevel,
    itemMinLevel = itemMinLevel,
    itemType = itemType,
    itemSubType = itemSubType,
    itemStackCount = itemStackCount,
    itemEquipLoc = itemEquipLoc,
    itemTexture = itemTexture,
    sellPrice = sellPrice,
    classID = classID,
    subclassID = subclassID,
    bindType = bindType,
    expacID = expacID,
    setID = setID,
    isCraftingReagent = isCraftingReagent,
  }
end

function ItemDatabase:ReagentData(slotData)
  if not slotData.isCraftingReagent then return false end
  if not slotData.classID == TRADE_GOODS then return false end
  return {
    -- Fall back to the client's EXPANSION_NAME<n> for expansions missing from
    -- EXPANSION_MAP (e.g. Midnight on the WoW: Forever client).
    expacName = addon.EXPANSION_MAP[slotData.expacID]
      or (slotData.expacID and _G["EXPANSION_NAME" .. slotData.expacID]),
    subclassName = addon.TRADESKILL_MAP[slotData.subclassID] or UNKNOWN,
  }
end

-- ItemData.lua is missing when AdiBags was updated while the game ran: the game finds new files only when it starts.
local TRADE_GOOD_PROFESSIONS = addon.TRADE_GOOD_PROFESSIONS or {}
local CONSUMABLE_KINDS = addon.CONSUMABLE_KINDS or {}

-- Trade good subclasses that belong to one profession (skill line IDs). Elemental goods stay a group of their own: every
-- profession uses them. What the recipes tell about an item (ItemData.lua) comes first.
local SUBCLASS_PROFESSIONS = {
  [1] = 202,  -- Parts: Engineering
  [2] = 202,  -- Explosives: Engineering
  [5] = 197,  -- Cloth: Tailoring
  [6] = 165,  -- Leather: Leatherworking
  [8] = 185,  -- Cooking
  [9] = 171,  -- Herb: Alchemy
  [12] = 333, -- Enchanting
}
local professionNames = {}

-- The name of the profession that crafts a trade good or, when none does, uses it most. Nil when the recipes tell neither.
function ItemDatabase:ProfessionName(slotData)
  if slotData.classID ~= TRADE_GOODS then return end
  local profession = TRADE_GOOD_PROFESSIONS[slotData.itemId] or SUBCLASS_PROFESSIONS[slotData.subclassID]
  if not profession then return end
  if not professionNames[profession] then
    professionNames[profession] = C_TradeSkillUI.GetTradeSkillDisplayName(profession)
  end
  return professionNames[profession]
end

local FOOD_SPELL, DRINK_SPELL = 433, 430 -- "Food" and "Drink", in the language of the game
local FOOD_AND_DRINK = 5
local KIND_SUBCLASSES = { Potions = 1, Elixirs = 2, Bandages = 7 }

-- The kind of a consumable: the game's own group, but with food and drink apart, and with the food, potions, sharpening stones
-- and so on that the game files under "Other" where they belong.
function ItemDatabase:ConsumableKind(slotData)
  if slotData.classID ~= CONSUMABLE then return end
  local kind = CONSUMABLE_KINDS[slotData.itemId] or (slotData.subclassID == FOOD_AND_DRINK and "Food")
  if kind == "Food" or kind == "Drink" then
    return C_Spell.GetSpellName(kind == "Food" and FOOD_SPELL or DRINK_SPELL) or slotData.subclass
  elseif KIND_SUBCLASSES[kind] then
    return C_Item.GetItemSubClassInfo(CONSUMABLE, KIND_SUBCLASSES[kind]) or slotData.subclass
  end
  return kind and L[kind] or slotData.subclass
end

addon.ItemDatabase = ItemDatabase