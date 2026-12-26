-- SPDX-License-Identifier: GPL-3.0-or-later
-- "Tooltip information": the same lines with and without LibTipBroker, and only one of the two draws them.
assert(loadstring(WOW, "@wow.lua"))()
put(0, 1, 2589, 5) put(0, 2, 2589, 7)
local ns = LoadAdiBags()
debug.setstacktaint(nil)
ToggleAllBags() wait() wait(1)
debug.setstacktaint(nil)
local mod = ns:GetModule("TooltipInfo")
local button = ItemButton(ns, "Backpack", 0, 1)
local other = CreateFrame("Frame", nil, UIParent)

-- The lines AdiBags adds to the game's tooltip while it shows `owner`
local function hover(build, owner)
	GameTooltip:SetOwner(owner)
	build(GameTooltip, {})
	return TooltipLines()
end
local function show(item, container, filter)
	local db = mod.db.profile
	db.item, db.container, db.filter = item, container, filter
end

local hook = tooltipCall
check("without the library AdiBags hooks the tooltip itself", type(hook), "function")
show("any", "any", "any")
check("no lines without a modifier key", hover(hook, button), "")
show("always", "always", "always")
local plain = hover(hook, button)
for _, title in ipairs({ "Item information", "Maximum stack size", "Container information", "Filtering information", "Section" }) do
	check("without the library: " .. title, plain:find(title, 1, true) ~= nil, true)
end
check("nothing on other buttons", hover(hook, other), "")

-- With the library
local provider
local TipBroker = LibStub:NewLibrary("LibTipBroker-1.0", 1)
function TipBroker:RegisterProvider(spec) provider = spec end
local out = {}
function out:Blank() GameTooltip:AddLine(" ") end
function out:Line(text, opts) check("key of " .. text, type(opts.key), "string") GameTooltip:AddLine(text) end
function out:Double(left, right, opts) check("key of " .. left, type(opts.key), "string") GameTooltip:AddDoubleLine(left, right) end
local function describe(tooltip, data) provider.describe(out, data, tooltip) end
tooltipCall, mod.hooked = nil, nil
mod:OnEnable()
check("registers with the library", (provider and provider.id == "AdiBags" and provider.types[1] == "item") and true or false, true)
check("and does not hook the tooltip as well", tooltipCall, nil)
check("the same lines", hover(describe, button), plain)
check("nothing on other buttons with the library", hover(describe, other), "")
show("never", "always", "never")
local one = hover(describe, button)
check("each part has its own setting", (one:find("Container information", 1, true) and not one:find("Item information", 1, true)) and true or false, true)
local registered = provider
mod:Disable() mod:Enable()
check("registers once", provider, registered)
mod:Disable()
check("nothing while the module is off", hover(describe, button), "")
noErrors("tooltip")
finish("tooltip")
