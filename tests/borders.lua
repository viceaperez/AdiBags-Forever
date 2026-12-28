-- SPDX-License-Identifier: GPL-3.0-or-later
-- Section borders: the bags get smaller, items keep their size and never overlap, borders meet, and the old look comes back.
assert(loadstring(WOW, "@wow.lua"))()
for slot, id in ipairs({ 2589, 118, 1482, 5519, 6948, 2934, 2840, 2589, 118, 1482 }) do put(0, slot, id, 1) end
for slot, id in ipairs({ 6948, 5519, 2840, 2934, 1482 }) do put(1, slot, id, 1) end
local ns = LoadAdiBags()
debug.setstacktaint(nil)
local profile = ns.db.profile
profile.compactLayout = true
ToggleAllBags() wait() wait(1)
debug.setstacktaint(nil)
local frame = ns:GetModule("Backpack"):GetFrame()

-- The latest anchor per point, as the game keeps it
local function anchor(f, point)
	local found
	for _, p in ipairs(Points(f)) do if p[1] == point then found = p end end
	return found
end
local function offset(p) return p[#p - 1], p[#p] end
-- Left and top of a section inside the content, by following the anchors
local function place(section)
	local _, to, toPoint, x, y = unpack(anchor(section, "TOPLEFT"))
	if to == frame.Content then return toPoint, x end
	local left, top = place(to)
	return left + (toPoint == "TOPRIGHT" and to:GetWidth() or 0) + x, top + (toPoint == "BOTTOMLEFT" and to:GetHeight() or 0) - y
end
local function boxes()
	local list = {}
	for _, section in pairs(frame.sections) do
		if section:IsShown() then
			local x, y = place(section)
			list[#list + 1] = { s = section, x = x, y = y, w = section:GetWidth() + section.stretch, h = section:GetHeight() }
		end
	end
	return list
end
-- `shared`: how much of their edge two sections may have in common
local function checkLayout(what, shared)
	local list = boxes()
	check(what .. ": sections", #list > 4, true)
	local overlaps, outside = 0, 0
	for i, a in ipairs(list) do
		for j = i + 1, #list do
			local b = list[j]
			if math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x) > shared and math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y) > shared then overlaps = overlaps + 1 end
		end
		if a.x + a.w > frame.Content:GetWidth() + 0.01 or a.y + a.h > frame.Content:GetHeight() + 8 then outside = outside + 1 end
		local width, height = a.s:GetSize()
		for button in pairs(a.s.buttons) do
			local x, y = offset(anchor(button, "TOPLEFT"))
			if x < 0 or x + button:GetWidth() > width or -y + button:GetHeight() > height then outside = outside + 1 end
			check(what .. ": item size", button:GetWidth(), 37)
		end
	end
	check(what .. ": overlapping sections", overlaps, 0)
	check(what .. ": outside", outside, 0)
	noErrors(what)
	return frame:GetWidth() * frame:GetHeight()
end
local function set(on)
	profile.sectionBorders = on
	ns:SendMessage("AdiBags_LayoutChanged") wait() wait(1)
end

check("on by default", profile.sectionBorders, true)
local bordered = checkLayout("borders", 1)
local right = {}
for _, box in ipairs(boxes()) do
	check("border shown", box.s.border.top:IsShown(), true)
	right[box.x + box.w] = true
end
local before = {}
for _, box in ipairs(boxes()) do before[box.s.key] = table.concat({ box.x, box.y, box.w, box.h }, " ") end

set(false)
local spaced = checkLayout("empty space", 0)
check("smaller with borders", bordered < spaced, true)
for _, box in ipairs(boxes()) do
	check("no border", box.s.border.top:IsShown(), false)
	check("no stretch", box.s.stretch, 0)
end

set(true)
check("same size again", checkLayout("borders again", 1), bordered)
for _, box in ipairs(boxes()) do check("same place again", table.concat({ box.x, box.y, box.w, box.h }, " "), before[box.s.key]) end

-- New items change the layout and the Recent Items line, in combat too
inCombat = true
put(1, 6, 118, 1) put(1, 7, 2589, 1)
fire("BAG_UPDATE", 1) fire("BAG_UPDATE_DELAYED") wait()
local recent = frame.ToSortSection
check("recent items reach the edge", recent:GetWidth() + recent.stretch, math.max(frame.Content:GetWidth(), frame.minWidth))
check("recent items border", recent.border.top:IsShown(), true)
ToggleAllBags() ToggleAllBags() wait() wait(1)
checkLayout("after loot", 1)
check("blocked", table.concat(blocked, " "), "")
finish("borders")
