-- SPDX-License-Identifier: GPL-3.0-or-later
-- The options window: the table is valid and every setting can be read.
assert(loadstring(WOW, "@wow.lua"))()
put(0, 1, 6948)
local ns = LoadAdiBags()
Elune.call(Elune.addon("AdiBags", [[
	LibStub:NewLibrary("AceGUI-3.0", 1).RegisterWidgetType = function() end
	local gui = LibStub("AceGUI-3.0") AceGUIWidgetLSMlists = { font = {}, background = {}, border = {} }
	function gui:GetWidgetVersion() return nil end
	LibStub:NewLibrary("AceConfigDialog-3.0", 1)
	local config = LibStub:NewLibrary("AceConfig-3.0", 1)
	function config:RegisterOptionsTable(name, options) GetOptions = options end
]]))
LoadConfig()
noErrors("load")
check("/adb", SLASH_ACECONSOLE_ADB1, "/adb")
check("/adb does what /adibags does", SlashCmdList.ACECONSOLE_ADB ~= nil and SlashCmdList.ACECONSOLE_ADB == SlashCmdList.ACECONSOLE_ADIBAGS, true)
ns:GetModule("FilterOverride").db.profile.overrides[2589] = "Trade Goods#***"
local options = GetOptions()
local ok, err = pcall(LibStub("AceConfigRegistry-3.0").ValidateOptionsTable, LibStub("AceConfigRegistry-3.0"), options, "AdiBags")
check("options table", ok or err, true)
local read = 0
local function walk(node, path, handler, get)
	handler, get = node.handler or handler, node.get or get
	for key, value in pairs(node.args or {}) do
		local p = { unpack(path) } p[#p + 1] = key
		if value.args then walk(value, p, handler, get)
		elseif value.type ~= "execute" and value.type ~= "header" and value.type ~= "description" then
			local info = { type = value.type, arg = value.arg, option = value, options = options, handler = value.handler or handler, unpack(p) }
			local g = get
			if value.get ~= nil then g = value.get end
			local good, e = pcall(function() if type(g) == "string" then return info.handler[g](info.handler, info) elseif g then return g(info) end end)
			if value.type ~= "multiselect" and g then check("read " .. table.concat(p, "."), good or e, true) read = read + 1 end
		end
	end
end
walk(options, {}, nil, nil)
check("settings read", read > 40, true)
noErrors("options")
finish("options")
