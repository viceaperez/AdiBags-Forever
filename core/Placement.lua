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

-- Where the windows are and how the player's spots are kept. Everything that places a window or saves its spot goes
-- through here. AdiBags does it itself, or leaves it to LibFrameBroker when another addon brings it: then FrameBroker
-- can arrange the windows with everybody else's, and other addons can hang frames from them.

local _, addon = ...

--<GLOBALS
local _G = _G
local ipairs = _G.ipairs
local LibStub = _G.LibStub
local pairs = _G.pairs
local wipe = _G.wipe
--GLOBALS>

-- The revision that can keep the screen corner nearest to a window (corner = "NEAREST")
local LIBRARY, REVISION = "LibFrameBroker-1.0", 4

local Placement = {}
addon.Placement = Placement

local function Copy(from, to)
	wipe(to)
	for k, v in pairs(from) do to[k] = v end
end

--------------------------------------------------------------------------------
-- The saved spots: { point, xOffset, yOffset }, from a corner of the screen to the same corner of the window, in
-- UIParent units. They stay in AdiBags' settings either way, so nobody loses a spot by adding or removing the library.
--------------------------------------------------------------------------------

local function Spots() return addon.db.profile.positions end

local function ResetSpot(name)
	Copy(addon.DEFAULT_SETTINGS.profile.positions[name], Spots()[name])
end

--------------------------------------------------------------------------------
-- With LibFrameBroker
--------------------------------------------------------------------------------

-- What is registered in each position mode. Anchored windows hang from the anchor, so only the anchor has a spot.
local FRAMES = {
	manual = { "Backpack", "Bank" },
	anchored = { "anchor" },
}
local handles, usedMode = {}, nil

local function Storage(name)
	return {
		get = function()
			local spot = Spots()[name]
			return { corner = spot.point, x = spot.xOffset, y = spot.yOffset }
		end,
		set = function(spot)
			if spot then
				local saved = Spots()[name]
				saved.point, saved.xOffset, saved.yOffset = spot.corner, spot.x, spot.y
			else
				ResetSpot(name)
			end
		end,
	}
end

-- The frame, or nil while it isn't built
local function Resolve(name)
	if name == "anchor" then return addon.anchor end
	local bag = addon:GetModule(name, true)
	return bag and bag:HasFrame() and bag:GetFrame() or nil
end

local function OnMoved(name)
	local widget = name == "anchor" and addon.anchor
	if widget and widget.OnMoved and not Placement.resetting then widget:OnMoved() end
end

local function Register(library, name)
	local handle = library:Register({
		id = "AdiBags." .. name,
		title = "AdiBags: " .. (addon.L[name == "anchor" and "AdiBags Anchor" or name]),
		resolve = function() return Resolve(name) end,
		storage = Storage(name),
		corner = "NEAREST", -- the windows grow with their contents, away from that corner
		clamp = name == "anchor",
	})
	for _, event in ipairs({ "Moved", "Reset" }) do
		handle:RegisterCallback(event, function() OnMoved(name) end)
	end
	return handle
end

-- Registers the frames of this position mode and lets go of the others.
local function Use(mode)
	if usedMode == mode then return end
	local library, revision = LibStub(LIBRARY, true)
	if not library or revision < REVISION then return end
	usedMode = mode
	for name, handle in pairs(handles) do
		handle:Unregister()
		handles[name] = nil
	end
	for _, name in ipairs(FRAMES[mode]) do
		handles[name] = Register(library, name)
	end
end

--------------------------------------------------------------------------------
-- What the rest of AdiBags calls
--------------------------------------------------------------------------------

-- Before a layout: looks for the library and follows the position mode.
function Placement:Update()
	Use(addon.db.profile.positionMode == "anchored" and "anchored" or "manual")
end

-- Puts the widget's window on its saved spot.
function Placement:Apply(widget)
	local handle = handles[widget.name]
	if handle then return handle:Refresh() end
	local spot = Spots()[widget.name]
	if spot then
		local target = widget.target
		local scale = target:GetScale()
		target:ClearAllPoints()
		target:SetPoint(spot.point, spot.xOffset / scale, spot.yOffset / scale)
	end
end

-- The player dragged the widget's window: keeps the new spot.
function Placement:Moved(widget)
	local handle = handles[widget.name]
	if handle then return handle:Moved() end -- (calls OnMoved, also when the player moves it with FrameBroker)
	local spot = Spots()[widget.name]
	spot.point, spot.xOffset, spot.yOffset = widget:GetPosition()
	if widget.OnMoved then widget:OnMoved() end
end

-- FrameBroker can lock a window in its place.
function Placement:IsLocked(widget)
	local handle = handles[widget.name]
	return handle and handle:IsLocked() or false
end

-- Every window back to its default spot, also those of the other position mode
function Placement:Reset()
	for name in pairs(addon.DEFAULT_SETTINGS.profile.positions) do ResetSpot(name) end
	if not usedMode then return end
	self.resetting = true
	for mode in pairs(FRAMES) do
		Use(mode)
		for _, handle in pairs(handles) do handle:Reset() end
	end
	self.resetting = nil
	self:Update()
end
