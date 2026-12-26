-- SPDX-License-Identifier: GPL-3.0-or-later
-- The bank: opened and closed by the game, right-click deposits and withdrawals, and nothing of Blizzard's tainted by it.
assert(loadstring(WOW, "@wow.lua"))()
put(0, 1, 6948) put(0, 2, 118, 3) put(0, 3, 2589, 20) put(6, 1, 1482) put(7, 2, 2589, 5)
local BANKER = Enum.PlayerInteractionType.Banker
local AT_HOME = "bag 0 slot 2 bank 0" -- the game names its bank type everywhere; away from a bank it means nothing
local ns = LoadAdiBags()
local bank, backpack = ns:GetModule("Bank"), ns:GetModule("Backpack")
debug.setstacktaint(nil)
noErrors("load")

local function clean(when)
	debug.setstacktaint(nil)
	for _, field in ipairs({ "bankType", "BankPanel", "GetActiveBankType", "Show", "Hide", "GetRight" }) do
		check(when .. ": BankFrame." .. field .. " tainted by", Elune.taint(BankFrame, field), nil)
		check(when .. ": BankPanel." .. field .. " tainted by", Elune.taint(BankPanel, field), nil)
	end
	check(when .. ": open panel tainted by", Elune.taint(PANELS, "left"), nil)
	check(when .. ": the game's own bank window drawn", BankFrame:IsVisible(), false)
end

for visit = 1, 2 do
	local name = "visit " .. visit
	visitNPC(BANKER) wait() wait(1)
	noErrors(name)
	debug.setstacktaint(nil)
	check(name .. ": bank open", bank:IsOpen(), true)
	check(name .. ": backpack open", backpack:IsOpen(), true)
	clean(name)
	check(name .. ": deposit", useBagItem(ns, "Backpack", 0, 2), "bag 0 slot 2 bank 0")
	check(name .. ": withdraw", useBagItem(ns, "Bank", 6, 1), "bag 6 slot 1 bank 0")
	noErrors(name .. " clicks")
	if visit == 1 then leaveNPC(BANKER) else debug.setstacktaint(nil) CloseAllWindows() end
	wait() wait(1)
	noErrors(name .. " end")
	debug.setstacktaint(nil)
	check(name .. ": bank closed", bank:IsOpen() or false, false)
	check(name .. ": still at the banker", atBank, false)
	check(name .. ": game's bank panel still open", BankFrame:IsShown(), false)
	ToggleAllBags() wait()
	check(name .. ": use a potion afterwards", useBagItem(ns, "Backpack", 0, 2), AT_HOME)
	CloseAllBags() wait()
	clean(name .. " after")
end

-- Closed with the window's own button: the visit ends with it.
visitNPC(BANKER) wait()
debug.setstacktaint(nil)
click(bank:GetFrame().CloseButton) wait()
check("close button: at the banker", atBank, false)
noErrors("close button")

-- A loading screen turns the addon off and on.
fire("PLAYER_LEAVING_WORLD") wait() fire("PLAYER_ENTERING_WORLD") wait()
noErrors("loading screen")
visitNPC(BANKER) wait()
debug.setstacktaint(nil)
check("after a loading screen: deposit", useBagItem(ns, "Backpack", 0, 2), "bag 0 slot 2 bank 0")
clean("after a loading screen")
noErrors("after a loading screen")

finish("bank")
