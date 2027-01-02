-- SPDX-License-Identifier: GPL-3.0-or-later
-- Where the windows are: the same with AdiBags' own placing and with LibFrameBroker, in both position modes and in combat.
assert(loadstring(WOW, "@wow.lua"))()
put(0, 1, 2589, 5) put(0, 2, 2589, 7)

-- Real positions: the shared stand-in answers fixed numbers
local W, H = 1600, 900
local function part(p) return p:find("LEFT") and 0 or p:find("RIGHT") and 1 or 0.5, p:find("BOTTOM") and 0 or p:find("TOP") and 1 or 0.5 end
local function rect(f) -- left, bottom, width, height in UIParent units
	if f == UIParent then return 0, 0, W, H end
	local s, k = State(f), f:GetEffectiveScale()
	local p = s.points[1]
	if not p then return nil end
	local at, to, toPoint, x, y = p[1], p[2], p[3], p[4], p[5]
	if type(to) ~= "table" then to, toPoint, x, y = s.parent or UIParent, at, p[2], p[3] end
	local l, b, w, h = rect(to)
	if not l then return nil end
	local tx, ty = part(toPoint or at)
	local fx, fy = part(at)
	return l + w * tx + ((x or 0) - s.w * fx) * k, b + h * ty + ((y or 0) - s.h * fy) * k, s.w * k, s.h * k
end
local function geometry(kind)
	local m = getmetatable(CreateFrame(kind, nil, UIParent)).__index
	local function add(name, fn)
		m[name] = debug.newsecurefunction(function(f)
			local l, b, w, h = rect(f)
			if l then return fn(l, b, w, h, f:GetEffectiveScale()) end
		end)
	end
	add("GetLeft", function(l, _, _, _, k) return l / k end)
	add("GetRight", function(l, _, w, _, k) return (l + w) / k end)
	add("GetBottom", function(_, b, _, _, k) return b / k end)
	add("GetTop", function(_, b, _, h, k) return (b + h) / k end)
	add("GetCenter", function(l, b, w, h, k) return (l + w / 2) / k, (b + h / 2) / k end)
	local width, height = m.GetWidth, m.GetHeight
	m.GetWidth = debug.newsecurefunction(function(f) return f == UIParent and W or width(f) end)
	m.GetHeight = debug.newsecurefunction(function(f) return f == UIParent and H or height(f) end)
	m.IsForbidden = debug.newsecurefunction(function() return false end)
end
geometry("Frame") geometry("Button")

local function at(f) -- the frame's edges, rounded
	local l, b, w, h = rect(f)
	if not l then return "nowhere" end
	return ("%.0f %.0f %.0f %.0f"):format(l, b, l + w, b + h)
end
-- Drags a title or the anchor so that its window's bottom left corner lands on x, y
local function drag(widget, x, y)
	local target = widget.target
	widget:GetScript("OnMouseDown")(widget, "LeftButton")
	if not widget.moving then return false end
	target:ClearAllPoints()
	target:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / target:GetScale(), y / target:GetScale())
	widget:GetScript("OnMouseUp")(widget, "LeftButton")
	return true
end
local function mode(ns, name)
	ns.db.profile.positionMode = name
	ns:SendMessage("AdiBags_ConfigChanged", "positionMode")
	wait(1)
end

-- One session, which returns everything it saw.
local function session(library)
	for _, file in ipairs(library or {}) do securecallfunction(Elune.addon("OtherAddon", file.src, "@" .. file.name)) end
	UISpecialFrames = UISpecialFrames or {}
	local ns = LoadAdiBags()
	local Frames = LibStub("LibFrameBroker-1.0", true)
	local seen = {}
	local function see(what, f) seen[#seen + 1] = what .. ": " .. at(f) end
	debug.setstacktaint(nil)
	ToggleAllBags() wait() wait(1)
	local bag = ns:GetModule("Backpack"):GetFrame()
	see("first opened", bag)
	check("at its default spot", select(3, rect(bag)) + rect(bag), W - 32)

	for _, corner in ipairs({ { 100, 60 }, { 1200, 60 }, { 100, 700 }, { 1200, 700 } }) do
		drag(bag.Anchor, corner[1], corner[2])
		ns:LayoutBags() -- (as when a bag opens or closes; until then the game's own anchor stays)
		see("dragged", bag)
		local w, h = bag:GetSize()
		bag:SetSize(w + 40, h + 30)
		see("grown", bag)
		bag:SetSize(w, h)
	end
	local spot = ns.db.profile.positions.Backpack
	seen[#seen + 1] = ("saved: %s %.0f %.0f"):format(spot.point, spot.xOffset, spot.yOffset)

	ns.db.profile.scale = 0.5
	ns:SendMessage("AdiBags_ConfigChanged", "scale") wait(1)
	see("scaled", bag)
	drag(bag.Anchor, 300, 200)
	see("dragged when scaled", bag)

	mode(ns, "anchored")
	see("anchored", bag)
	drag(ns.anchor, 200, 300)
	see("anchor dragged", bag) see("anchor", ns.anchor)
	drag(ns.anchor, 1300, 100)
	see("anchor to the right", bag)
	mode(ns, "manual")
	see("manual again", bag)

	inCombat = true
	CloseAllBags() wait() ToggleAllBags() wait() wait(1)
	check("opens in combat", bag:IsVisible() and true or false, true)
	drag(bag.Anchor, 700, 100)
	see("dragged in combat", bag)
	inCombat = false
	check("never protected", bag:IsProtected(), false)

	ns:ResetBagPositions() wait(1)
	see("reset", bag)
	mode(ns, "anchored")
	see("reset, anchored", bag)
	mode(ns, "manual")
	check("nothing blocked", #blocked, 0)
	noErrors(library and "with the library" or "on its own")
	return seen, ns, Frames, bag
end

-- Recorded with the code from before core/Placement.lua (10dfb4f)
local EXPECTED = {
	"first opened: 1220 200 1568 327",
	"dragged: 100 60 448 187",
	"grown: 100 60 488 217",
	"dragged: 1200 60 1548 187",
	"grown: 1160 60 1548 217",
	"dragged: 100 700 448 827",
	"grown: 100 670 488 827",
	"dragged: 1200 700 1548 827",
	"grown: 1160 670 1548 827",
	"saved: TOPRIGHT -52 -73",
	"scaled: 1374 764 1548 827",
	"dragged when scaled: 300 200 474 264",
	"anchored: 1394 200 1568 264",
	"anchor dragged: 200 300 374 364",
	"anchor: 200 300 280 380",
	"anchor to the right: 1206 100 1380 164",
	"manual again: 300 200 474 264",
	"dragged in combat: 700 100 874 164",
	"reset: 1220 200 1568 327",
	"reset, anchored: 1220 200 1568 327",
}
local seen, ns, Frames, bag = session(FBL)
for i = 1, max(#seen, #EXPECTED) do check("same place as ever", seen[i], EXPECTED[i]) end
if RECORD then for _, line in ipairs(seen) do print(("\t%q,"):format(line)) end end
if not FBL then return finish("placement, on its own") end

-- The library was really used
local function ids() local t = {} for _, h in ipairs(Frames:Handles()) do t[#t + 1] = h.id end return table.concat(t, " ") end
check("registered in manual mode", ids(), "AdiBags.Backpack AdiBags.Bank")
mode(ns, "anchored")
check("registered in anchored mode", ids(), "AdiBags.anchor")
mode(ns, "manual")

-- The bank: registered before its window exists, placed when it opens, and its own spot kept
visitNPC(Enum.PlayerInteractionType.Banker) wait() wait(1)
local bank = ns:GetModule("Bank"):GetFrame()
check("bank window known to the library", Frames:Get("AdiBags.Bank"):GetFrame(), bank)
check("bank at its default spot", rect(bank), 32)
drag(bank.Anchor, 400, 500)
check("bank spot saved", ns.db.profile.positions.Bank.xOffset, 400)
check("the backpack stays", ns.db.profile.positions.Backpack.xOffset, -32)
leaveNPC(Enum.PlayerInteractionType.Banker) wait(1)
ToggleAllBags() wait(1)
if not bag:IsVisible() then ToggleAllBags() wait(1) end

-- Another addon hangs a secure button from the bags: the window still opens and closes in combat
local other = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
other:SetPoint("TOPLEFT", Frames:GetAnchor("AdiBags.Backpack"), "TOPRIGHT", 0, 0)
check("not protected by it", bag:IsProtected(), false)
check("the anchor is where the window is", at(Frames:GetAnchor("AdiBags.Backpack")), at(bag))
inCombat = true
CloseAllBags() wait() ToggleAllBags() wait() wait(1)
check("opens in combat with it attached", bag:IsVisible() and true or false, true)
drag(bag.Anchor, 600, 300)
local moved = at(bag)
inCombat = false
fire("PLAYER_REGEN_ENABLED")
check("the attached button catches up after combat", at(Frames:GetAnchor("AdiBags.Backpack")), moved)
check("nothing blocked by it", #blocked, 0)

-- A hub such as FrameBroker keeps its own spot, scale and lock
local kept, locked = {}, nil
Frames:SetArbiter({
	Place = function(_, handle) return kept[handle.id] end,
	Moved = function(_, handle, spot) kept[handle.id] = spot return true end,
	Locked = function() return locked end,
})
local before = CopyTable(ns.db.profile.positions.Backpack)
drag(bag.Anchor, 500, 100)
local there = at(bag)
check("the hub has the spot", kept["AdiBags.Backpack"] ~= nil, true)
check("not AdiBags", ns.db.profile.positions.Backpack.xOffset, before.xOffset)
CloseAllBags() wait() ToggleAllBags() wait() wait(1)
check("opens on the hub's spot", at(bag), there)
ns.db.profile.scale = 0.8
ns:SendMessage("AdiBags_ConfigChanged", "scale") wait(1)
check("AdiBags' scale still works after a drag with the hub", bag:GetScale(), 0.8)
Frames:Get("AdiBags.Backpack"):SetScale(0.6)
ns:LayoutBags()
check("the hub's scale wins", bag:GetScale(), 0.6)
locked = true
check("locked: no drag", drag(bag.Anchor, 10, 10), false)
locked = nil
mode(ns, "anchored")
check("the hub's scale of the other mode is gone", bag:GetScale(), 0.8)
Frames:Get("AdiBags.anchor"):Refresh()
drag(ns.anchor, 300, 300)
local l, b = rect(ns.anchor)
local bl, bb = rect(bag)
check("anchored window follows the anchor", ("%.0f %.0f"):format(bl, bb), ("%.0f %.0f"):format(l, b))
ns:ResetBagPositions() wait(1)
check("a reset clears the hub's spots of both modes", next(kept), nil)
mode(ns, "manual")
check("scale after the reset", bag:GetScale(), 1)

noErrors("with a hub")
finish("placement, with LibFrameBroker")
