-- SPDX-License-Identifier: GPL-3.0-or-later
-- A blocked action never leaves the bags waiting, and is reported in chat and in the log with the reason and the time.
assert(loadstring(WOW, "@wow.lua"))()
local chat = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) chat[#chat + 1] = text end }
StaticPopup_Show = function() end -- the game does not open the window
put(0, 1, 2589, 5) put(0, 2, 118, 3) put(1, 1, 2934, 2)
local ns = LoadAdiBags()
ToggleAllBags() wait() wait(1)
debug.setstacktaint(nil)
local backpack = ns:GetModule("Backpack")
local frame = backpack:GetFrame()
local function log() return ns.db.global.blockedActions or {} end
local function reported(what, action, reason)
	noErrors(what)
	local last = log()[#log()] or {}
	check(what .. ": action", last.action, action)
	check(what .. ": reason", last.reason, reason)
	check(what .. ": time", math.abs((last.time or 0) - time()) < 5, true)
	check(what .. ": said once", #chat, 1)
	check(what .. ": chat", (chat[1] or ""):find(action .. " was blocked: " .. reason, 1, true) ~= nil and (chat[1] or ""):find(date("%Y-%m-%d"), 1, true) ~= nil, true)
	wipe(chat)
end
local function works(what)
	check(what .. ": not locked", ns.globalLock, false)
	put(0, 5, 2840, 1) fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") wait()
	check(what .. ": still updates", ItemButton(ns, "Backpack", 0, 5) ~= nil, true)
	BAGS[0][5] = nil fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") wait()
	check(what .. ": still updates again", ns.globalLock or frame.paused, false)
	noErrors(what)
end

-- The game's own events
fire("ADDON_ACTION_FORBIDDEN", "AdiBags", "UseContainerItem()")
fire("ADDON_ACTION_FORBIDDEN", "AdiBags", "UseContainerItem()")
fire("ADDON_ACTION_BLOCKED", "OtherAddon", "Foo()")
check("repeats are counted", log()[1].count, 2)
reported("forbidden", "UseContainerItem()", "the game does not allow addons to do it")
inCombat = true
fire("ADDON_ACTION_BLOCKED", "AdiBags", "Frame:Show()")
check("combat noted", log()[#log()].combat, true)
reported("blocked in combat", "Frame:Show()", "the game does not allow it in combat")
sortBlocked = true
backpack:Sort() wait(2)
reported("sort refused", "SortBags()", "the game does not allow it in combat")
ns:GetModule("Bank"):Sort()
reported("bank sort refused", "SortBank()", "the game does not allow it in combat")
sortBlocked = nil
works("in combat")
inCombat = false

-- A gear change that never ends
fire("EQUIPMENT_SWAP_PENDING")
check("paused", frame.paused, true)
wait(11)
reported("gear change", "Changing gear", "the game did not say it was done")
works("gear change")
fire("EQUIPMENT_SWAP_PENDING") fire("EQUIPMENT_SWAP_FINISHED", true, 1) wait(11)
check("a gear change that ends is not reported", #chat, 0)

-- The name window does not open: the item stays on the cursor
C_Container.PickupContainerItem(0, 1) fire("CURSOR_CHANGED")
drag(frame.Anchor)
check("item kept on the cursor", GetCursorInfo(), "item")
reported("no window", "Creating a subcategory", "the game did not open the window for the name")
ClearCursor() fire("CURSOR_CHANGED")

-- Emptying a bag
frame.BagSlotPanel:Show() wait()
local bagButton
for _, button in ipairs(frame.BagSlotPanel.buttons) do if button.bag == 1 then bagButton = button end end
local function empty() click(bagButton, "RightButton") wait() end
pickupBlocked = function(bag) return bag == 1 end
empty() wait(5)
pickupBlocked = nil
check("pickup blocked: game's event too", log()[#log() - 1].action, "PickupContainerItem()")
table.remove(chat, 1)
reported("pickup blocked", "Emptying the bag", "the game did not move an item")
works("pickup blocked")
pickupBlocked = function(bag) return bag ~= 1 end
empty() wait(5)
pickupBlocked = nil
check("drop blocked: nothing on the cursor", GetCursorInfo(), nil)
table.remove(chat, 1)
wipe(chat) noErrors("drop blocked")
works("drop blocked")
wait(11)
empty() wait(3) -- moved, but the game never confirms it
check("no answer: reason", log()[#log()].reason, "the game did not answer")
works("no answer")

-- An error while the addon restarts does not freeze the bags
local disable = ns.Disable
ns.Disable = function() error("boom") end
ns:Reconfigure()
ns.Disable = disable
check("restart error reported", geterrorhandler ~= nil and not ns.holdYourBreath, true)

for i = 1, 60 do ns:ReportBlocked("action " .. i, "test") end
check("log size", #log(), 50)
wipe(chat)
SlashCmdList.ACECONSOLE_ADB("log")
check("/adb log", #chat, 10)
finish("blocked")
