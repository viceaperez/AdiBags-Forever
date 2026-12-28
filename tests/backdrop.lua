-- SPDX-License-Identifier: GPL-3.0-or-later
-- A theme without background and border, on Blizzard's own backdrop code. LibSharedMedia returns nil for "None", and for
-- media of an addon that is not there, because "None" is its default for both.
assert(loadstring(WOW, "@wow.lua"))()
NineSliceUtil = { ApplyLayout = function(f, layout)
	f.Center = f.Center or f:CreateTexture()
	layout.setupPieceVisualsFunction(f, f.Center, { pieceName = "Center" }, layout.Center)
end }
assert(loadstring(BLIZZARD.BACKDROP, "@Blizzard/Backdrop.lua"))()
for slot, id in ipairs({ 2589, 118, 1482 }) do put(0, slot, id, 1) end

local ns = LoadAdiBags()
local LSM = LibStub("LibSharedMedia-3.0")
local media = {}
function LSM:Fetch(kind, key) if kind == "font" then return key end return media[key] end
ToggleAllBags() wait() wait(1)
noErrors("opened without background and border")
local frame = ns:GetModule("Backpack"):GetFrame()
local function count() local n = 0 for _ in pairs(frame.buttons) do n = n + 1 end return n end
local shown = count()
check("items shown", shown > 0, true)
local function named() local n = 0 for _, section in pairs(frame.sections) do if section:IsShown() then n = n + 1 end end return n end
local sections = named()
check("sorted into sections", sections > 1, true)
ToggleAllBags() wait() ToggleAllBags() wait() wait(1)
check("sections after closing and opening again", named(), sections)
check("no backdrop", frame.backdropInfo, nil)

put(0, 4, 2840, 1) fire("BAG_UPDATE", 0) fire("BAG_UPDATE_DELAYED") wait() wait(1)
check("follows new items", frame.buttons[4] ~= nil, true)

local theme = ns.db.profile.theme.backpack
media[theme.background], media[theme.border] = "background file", "border file"
LSM.callbacks:Fire("LibSharedMedia_Registered", "background", theme.background)
check("media registered later", frame.backdropInfo and frame.backdropInfo.bgFile, "background file")
wipe(media)
ns:SendMessage("AdiBags_ThemeChanged")
check("changed to none", frame.backdropInfo and frame.backdropInfo.bgFile, nil)
noErrors("theme changes")
finish("backdrop")
