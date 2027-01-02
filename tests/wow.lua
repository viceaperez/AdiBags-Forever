-- SPDX-License-Identifier: GPL-3.0-or-later
-- A stand-in for the WoW: Forever client: frames, events, bags and a banker. Blizzard's own bag and bank code runs on it as the
-- game (untainted) and AdiBags as an addon, so a click on an item goes the way it goes in the game.
strlower, strupper, strsub, strlen, strfind, strmatch, format, gsub = string.lower, string.upper, string.sub, string.len,
	string.find, string.match, string.format, string.gsub
tinsert, tremove, sort, floor, ceil, max, min, mod = table.insert, table.remove, table.sort, math.floor, math.ceil, math.max, math.min, math.fmod
abs = math.abs
strtrim = strtrim or function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
strsplittable = strsplittable or function(...) return { strsplit(...) } end
strjoin = strjoin or function(sep, ...) return table.concat({ ... }, sep) end
tostringall = tostringall or function(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end return unpack(t) end
CopyTable = function(t) local c = {} for k, v in pairs(t) do c[k] = type(v) == "table" and CopyTable(v) or v end return c end
tContains = function(t, x) for _, v in pairs(t) do if v == x then return true end end return false end
local real_G = _G
local native = debug.newsecurefunction -- runs as the game: neither the caller's taint nor that of its values gets through

-- A loop that never ends stops the run with its traceback instead of hanging it.
local started = os.clock()
debug.sethook(function()
	if os.clock() - started > 40 then print("STUCK\n" .. debug.traceback("", 2)) os.exit(1) end
end, "", 1e6)

-- Results ---------------------------------------------------------------------------------------------------------------------
local failed, checks, errors, shownErrors = 0, 0, {}, 2
function check(what, got, want)
	checks = checks + 1
	if got ~= want then failed = failed + 1 print(("FAIL %s: got %s, want %s"):format(what, tostring(got), tostring(want))) end
end
function noErrors(what)
	check(what .. ": Lua errors", #errors, 0)
	for i, e in ipairs(errors) do if i <= shownErrors then print("  " .. e) end end
	wipe(errors)
end
function finish(name)
	print(("%s: %d checks, %d failed"):format(name, checks, failed))
	if failed > 0 then os.exit(1) end
end
local function onError(e) errors[#errors + 1] = tostring(e) .. "\n" .. debugstack(2) end
debugstack = debugstack or function() return debug.traceback("", 2) end
function geterrorhandler() return onError end
seterrorhandler(onError) -- what securecallfunction catches
-- Calls fn as the game calls a script: errors are reported and its taint ends with it.
local function dispatch(fn, ...)
	local args, n = { ... }, select("#", ...)
	securecallfunction(xpcall, function() return fn(unpack(args, 1, n)) end, onError)
end

-- Frames ----------------------------------------------------------------------------------------------------------------------
local state = setmetatable({}, { __mode = "k" })
local listeners, timers, dirty = {}, {}, {}
local Region, Texture, FontString, Frame, Button, EditBox, Tooltip, Animation = {}, {}, {}, {}, {}, {}, {}, {}
local TYPES = { Frame = { Frame }, Button = { Button, Frame }, CheckButton = { Button, Frame }, ItemButton = { Button, Frame },
	EditBox = { EditBox, Frame }, GameTooltip = { Tooltip, Frame }, Texture = { Texture }, FontString = { FontString },
	Cooldown = { Frame }, AnimationGroup = { Animation }, Animation = { Animation } }
local metas, KINDS, loading = {}, {}, false
for kind in pairs(TYPES) do KINDS[kind:lower()] = kind end
local function nothing() end
local function S(f) return state[f] or error("not a widget", 3) end

local function new(kind, name, parent, template)
	kind = KINDS[kind:lower()] or kind
	local f = setmetatable({}, metas[kind] or error("unknown widget type " .. tostring(kind)))
	state[f] = { kind = kind, name = name, parent = parent, shown = true, w = 0, h = 0, scale = 1, alpha = 1, id = 0, level = 1,
		scripts = {}, hooks = {}, attributes = {}, children = {}, points = {}, enabled = true }
	if parent then tinsert(S(parent).children, f) end
	if name then _G[name] = f end
	return f
end
local function visible(f) local s = state[f] while s do if not s.shown then return false end if not s.parent then return true end s = state[s.parent] end end
local function run(f, script, ...)
	local s = state[f]
	f = debug.setvaluetaint(f, nil) -- the game hands a script its own frame
	if s.scripts[script] then dispatch(s.scripts[script], f, ...) end
	for _, hook in ipairs(s.hooks[script] or {}) do dispatch(hook, f, ...) end
end
local function eachVisible(f, fn) for _, child in ipairs({ unpack(state[f].children) }) do if state[child].shown then eachVisible(child, fn) end end fn(f) end
local function setShown(f, shown)
	local s = S(f)
	if s.shown == shown then return end
	local was = visible(f)
	s.shown = shown
	if not was and visible(f) then eachVisible(f, function(c) if visible(c) then run(c, "OnShow") end end)
	elseif was then eachVisible(f, function(c) run(c, "OnHide") end) end
end
-- A frame made from a secure template is protected, and so is every frame around it: in combat an addon can't show, hide, move
-- or resize it. A bag window with one inside would lock.
SECURE = { SecureActionButtonTemplate = true, SecureHandlerBaseTemplate = true, SecureFrameTemplate = true, InsecureActionButtonTemplate = true }
local function protected(f)
	if state[f].protected then return true end
	for _, c in ipairs(state[f].children) do if protected(c) then return true end end
	return false
end
local LOCKED = {}
for name in ("Show Hide SetShown SetPoint SetAllPoints ClearAllPoints SetParent SetSize SetWidth SetHeight SetScale SetFrameLevel SetAttribute EnableMouse"):gmatch("%S+") do LOCKED[name] = true end
local function add(class, methods)
	for k, fn in pairs(methods) do
		class[k] = native(LOCKED[k] and function(f, ...)
			if inCombat and state[f] and protected(f) then blocked[#blocked + 1] = k error("ADDON_ACTION_BLOCKED " .. k, 2) end
			return fn(f, ...)
		end or fn)
	end
end
blocked = {}
-- Whether f hangs from the other region, through any of its points
local function dependsOn(f, other, seen)
	if f == other then return true end
	if seen[f] then return false end
	seen[f] = true
	for _, p in ipairs(state[f].points) do
		if type(p[2]) == "table" and state[p[2]] and dependsOn(p[2], other, seen) then return true end
	end
	return false
end
local function noop(class, names) for name in names:gmatch("%S+") do class[name] = native(nothing) end end

add(Region, {
	Show = function(f) setShown(f, true) end, Hide = function(f) setShown(f, false) end,
	SetShown = function(f, shown) setShown(f, not not shown) end,
	IsShown = function(f) return S(f).shown end, IsVisible = function(f) return visible(f) or false end,
	GetName = function(f) return S(f).name end, GetParent = function(f) return S(f).parent end,
	GetObjectType = function(f) return S(f).kind end,
	SetSize = function(f, w, h) local s = S(f) s.w, s.h = w, h run(f, "OnSizeChanged", w, h) end,
	SetWidth = function(f, w) S(f).w = w run(f, "OnSizeChanged", w, S(f).h) end,
	SetHeight = function(f, h) S(f).h = h run(f, "OnSizeChanged", S(f).w, h) end,
	GetWidth = function(f) return S(f).w end, GetHeight = function(f) return S(f).h end,
	GetSize = function(f) return S(f).w, S(f).h end,
	SetScale = function(f, x) S(f).scale = x end, GetScale = function(f) return S(f).scale end,
	GetEffectiveScale = function(f) local x = 1 while f do x = x * S(f).scale f = S(f).parent end return x end,
	SetAlpha = function(f, a) S(f).alpha = a end, GetAlpha = function(f) return S(f).alpha end,
	SetPoint = function(f, point, to, ...)
		local s, i = S(f), 1
		if type(to) == "table" and state[to] and dependsOn(to, f, {}) then
			error(("Action[SetPoint] failed because[Cannot anchor to a region dependent on it]: attempted from: %s:SetPoint."):format(tostring(s.name)), 2)
		end
		while s.points[i] and s.points[i][1] ~= point do i = i + 1 end -- a point set again replaces the old one
		s.points[i] = { point, to, ... }
	end,
	SetAllPoints = function(f, to) S(f).points = { { "TOPLEFT", to }, { "BOTTOMRIGHT", to } } end,
	ClearAllPoints = function(f) S(f).points = {} end,
	GetPoint = function(f) return unpack(S(f).points[1] or {}) end, GetNumPoints = function(f) return #S(f).points end,
	GetCenter = function() return 500, 400 end, GetLeft = function() return 400 end, GetRight = function() return 600 end,
	GetTop = function() return 500 end, GetBottom = function() return 300 end,
	IsMouseOver = function(f) return hovered == f end,
	SetParent = function(f, parent)
		local s, was = S(f), visible(f)
		if s.parent then tDeleteItem(S(s.parent).children, f) end
		s.parent = parent
		if parent then tinsert(S(parent).children, f) end
		if was and not visible(f) then eachVisible(f, function(c) run(c, "OnHide") end)
		elseif not was and visible(f) then eachVisible(f, function(c) if visible(c) then run(c, "OnShow") end end) end
	end,
})
tDeleteItem = function(t, x) for i = #t, 1, -1 do if t[i] == x then tremove(t, i) end end end
noop(Region, "SetDrawLayer SetVertexColor SetDesaturated SetIgnoreParentAlpha")
Region.CreateAnimationGroup = native(function(f) return new("AnimationGroup", nil, f) end)
for _, class in ipairs({ Texture, FontString, Frame }) do for k, v in pairs(Region) do class[k] = v end end
add(Texture, { SetTexture = function(f, t) S(f).texture = t end, GetTexture = function(f) return S(f).texture end })
noop(Texture, "SetTexCoord SetBlendMode SetAtlas AddMaskTexture SetColorTexture SetGradient")
add(FontString, { SetText = function(f, t) S(f).text = t and tostring(t) end, GetText = function(f) return S(f).text end,
	SetFormattedText = function(f, ...) S(f).text = format(...) end, GetStringWidth = function(f) return 7 * #(S(f).text or "") end, GetUnboundedStringWidth = function(f) return 7 * #(S(f).text or "") end,
	GetStringHeight = function() return 12 end, GetFont = function() return "font", 12, "" end })
noop(FontString, "SetFontObject SetJustifyH SetJustifyV SetTextColor SetFont SetShadowColor SetShadowOffset SetWordWrap")
add(Frame, {
	SetScript = function(f, script, fn) S(f).scripts[script] = fn S(f).hooks[script] = nil end,
	GetScript = function(f, script) return S(f).scripts[script] end, HasScript = function() return true end,
	HookScript = function(f, script, fn) local h = S(f).hooks h[script] = h[script] or {} tinsert(h[script], fn) end,
	RegisterEvent = function(f, event)
		if not EVENTS[event] and not loading then error("Frame:RegisterEvent(): Attempt to register unknown event \"" .. tostring(event) .. "\"", 2) end
		listeners[event] = listeners[event] or {}
		if not tContains(listeners[event], f) then tinsert(listeners[event], f) end
	end,
	UnregisterEvent = function(f, event) if listeners[event] then tDeleteItem(listeners[event], f) end end,
	UnregisterAllEvents = function(f) for _, l in pairs(listeners) do tDeleteItem(l, f) end end,
	SetID = function(f, id) S(f).id = id end, GetID = function(f) return S(f).id end,
	SetFrameLevel = function(f, l) S(f).level = l end, GetFrameLevel = function(f) return S(f).level end,
	GetFrameStrata = function() return "MEDIUM" end, IsMovable = function(f) return S(f).movable or false end,
	SetMovable = function(f, m) S(f).movable = m end,
	CreateTexture = function(f, name) return new("Texture", name, f) end,
	CreateFontString = function(f, name) return new("FontString", name, f) end,
	SetAttribute = function(f, k, v) S(f).attributes[k] = v run(f, "OnAttributeChanged", k, v) end,
	GetAttribute = function(f, k) return S(f).attributes[k] end, IsProtected = function(f) return protected(f) end,
	GetChildren = function(f) -- frames only
		local t = {} for _, c in ipairs(S(f).children) do if S(c).level and c.GetFrameLevel then t[#t + 1] = c end end return unpack(t)
	end,
})
noop(Frame, "EnableMouse SetFrameStrata RegisterForDrag SetClampedToScreen StartMoving StopMovingOrSizing SetToplevel Raise " ..
	"SetPropagateKeyboardInput EnableMouseWheel SetHitRectInsets SetResizable SetUserPlaced SetCooldown SetDrawEdge Clear " ..
	"SetPortraitToUnit SetTitle SetBackdrop ApplyBackdrop SetBackdropColor SetBackdropBorderColor")
local function part(name) return function(f) local s = S(f) s[name] = s[name] or new("Texture", nil, f) return s[name] end end
add(Button, {
	RegisterForClicks = nothing, Enable = function(f) S(f).enabled = true end, Disable = function(f) S(f).enabled = false end,
	SetEnabled = function(f, on) S(f).enabled = not not on end, IsEnabled = function(f) return S(f).enabled end,
	GetNormalTexture = part("normal"), GetPushedTexture = part("pushed"), GetHighlightTexture = part("highlight"), GetCheckedTexture = part("checkedTexture"),
	SetNormalTexture = nothing, SetPushedTexture = nothing, SetHighlightTexture = nothing, SetCheckedTexture = nothing, SetNormalFontObject = nothing,
	SetChecked = function(f, on) S(f).checked = not not on end, GetChecked = function(f) return S(f).checked or false end,
	GetFontString = function(f) local s = S(f) s.label = s.label or new("FontString", nil, f) return s.label end,
	SetText = function(f, t) f:GetFontString():SetText(t) end, GetText = function(f) return f:GetFontString():GetText() end,
	Click = function(f, button) click(f, button) end,
})
add(EditBox, { SetText = function(f, t) S(f).text = t end, GetText = function(f) return S(f).text or "" end })
noop(EditBox, "SetAutoFocus ClearFocus SetFocus SetFontObject")
add(Tooltip, { SetOwner = function(f, owner) S(f).owner, S(f).lines = owner, {} end, GetOwner = function(f) return S(f).owner end,
	NumLines = function(f) return #(S(f).lines or {}) end, ClearLines = function(f) S(f).lines = {} end,
	AddLine = function(f, t) tinsert(S(f).lines, t) end, AddDoubleLine = function(f, a, b) tinsert(S(f).lines, tostring(a) .. ": " .. tostring(b)) end,
	SetText = function(f, t) S(f).lines = { t } end, SetInventoryItem = function() return true end, SetBagItem = function() return true end })
function Points(f) return S(f).points end
function MergeTable(to, from) for k, v in pairs(from) do to[k] = v end end
PixelUtil = { SetWidth = function(f, w) f:SetWidth(w) end, SetHeight = function(f, h) f:SetHeight(h) end }
function TooltipLines() return table.concat(S(GameTooltip).lines or {}, "|") end
Animation.SetScript = Frame.SetScript
Animation.CreateAnimation = native(function(f) return new("Animation", nil, f) end)
Animation.IsPlaying = native(function() return false end)
noop(Animation, "Play Stop SetOrder SetDuration SetDegrees SetOrigin SetScale SetFromAlpha SetToAlpha")
for kind, classes in pairs(TYPES) do
	local methods = {}
	for i = #classes, 1, -1 do for k, v in pairs(classes[i]) do methods[k] = v end end
	metas[kind] = { __index = methods }
end

function State(f) return S(f) end
function DevTexts(f, out) -- every shown text under f
	out = out or {}
	for _, c in ipairs(S(f).children) do if S(c).shown then
		if S(c).kind == "FontString" and S(c).text then tinsert(out, S(c).text) end
		DevTexts(c, out)
	end end
	return out
end

local function region(f, kind, key) f[key] = new(kind, nil, f) return f[key] end
TEMPLATES = {
	BackdropTemplate = nothing, MoneyFrameTemplate = nothing, SmallMoneyFrameTemplate = nothing, UIPanelButtonTemplate = nothing, BagSearchBoxTemplate = nothing, SecureActionButtonTemplate = nothing,
	ContainerFrameItemButtonTemplate = function(f)
		for k, v in pairs(ContainerFrameItemButtonMixin) do f[k] = v end
		S(f).shown = false
		for _, key in ipairs({ "icon", "IconBorder", "IconQuestTexture", "UpgradeIcon", "flash", "NewItemTexture", "BattlepayItemTexture",
			"ExtendedSlot", "JunkIcon", "IconOverlay", "IconOverlay2", "ItemContextOverlay", "searchOverlay", "Highlight" }) do region(f, "Texture", key) end
		region(f, "FontString", "Count")
		if S(f).name then
			for _, n in ipairs({ "IconTexture", "NormalTexture" }) do _G[S(f).name .. n] = new("Texture", nil, f) end
			_G[S(f).name .. "Stock"] = new("FontString", nil, f)
		end
		f.Cooldown = new("Cooldown", nil, f)
		f.newitemglowAnim, f.flashAnim = new("AnimationGroup"), new("AnimationGroup")
		for script in ("OnClick OnEnter OnLeave OnHide OnAttributeChanged OnDragStart OnReceiveDrag"):gmatch("%S+") do
			S(f).scripts[script] = ContainerFrameItemButtonMixin[script]
		end
	end,
	BankPanelPurchaseButtonScriptTemplate = function(f)
		for k, v in pairs(BankPanelPurchaseTabButtonMixin) do f[k] = v end
		S(f).scripts.OnClick = BankPanelPurchaseTabButtonMixin.OnClick
	end,
}
CreateFrame = native(function(kind, name, parent, templates)
	local f = new(kind, name, parent)
	if kind == "ItemButton" and not templates then
		for _, key in ipairs({ "icon", "IconBorder", "IconOverlay" }) do region(f, "Texture", key) end
		region(f, "FontString", "Count")
		if name then _G[name .. "Count"] = f.Count end
	end
	for template in (templates or ""):gmatch("[^%s,]+") do 
		if SECURE[template] then S(f).protected = true end
		(TEMPLATES[template] or error("no stand-in for template " .. template))(f)
	end
	return f
end)

UIParent = new("Frame", "UIParent")
S(UIParent).w, S(UIParent).h = 1600, 900
GameTooltip = new("GameTooltip", "GameTooltip", UIParent)

function fire(event, ...)
	assert(EVENTS[event], event)
	for _, f in ipairs({ unpack(listeners[event] or {}) }) do run(f, "OnEvent", event, ...) end
end
-- Lets time pass: frame updates, and timers up to `seconds` ahead.
local clock = 100
function GetTime() return clock end
function wait(seconds)
	for _ = 1, 4 do
		clock = clock + (seconds or 0.05) / 4
		for f, s in pairs(CopyShallow(state)) do if s.scripts.OnUpdate and visible(f) then run(f, "OnUpdate", (seconds or 0.05) / 4) end end
		local due = {}
		for i = #timers, 1, -1 do if timers[i].at <= clock then tinsert(due, 1, tremove(timers, i)) end end
		for _, t in ipairs(due) do dispatch(t.fn) end
	end
end
function CopyShallow(t) local c = {} for k, v in pairs(t) do c[k] = v end return c end
C_Timer = { After = native(function(delay, fn) tinsert(timers, { at = clock + delay, fn = fn }) end) }
click = native(function(f, button) if S(f).enabled then run(f, "OnClick", button or "LeftButton") end end)
drag = native(function(f) run(f, "OnReceiveDrag") end)

-- The client ------------------------------------------------------------------------------------------------------------------
EVENTS = {}
for event in ([[PLAYER_ENTERING_WORLD PLAYER_REGEN_ENABLED PLAYER_REGEN_DISABLED UI_SCALE_CHANGED DISPLAY_SIZE_CHANGED PLAYER_LEAVING_WORLD BAG_UPDATE BAG_UPDATE_DELAYED PLAYERBANKSLOTS_CHANGED BANK_TABS_CHANGED
	BAG_CONTAINER_UPDATE PLAYER_INTERACTION_MANAGER_FRAME_SHOW PLAYER_INTERACTION_MANAGER_FRAME_HIDE BANKFRAME_OPENED BANKFRAME_CLOSED
	EQUIPMENT_SWAP_PENDING EQUIPMENT_SWAP_FINISHED AUCTION_MULTISELL_START AUCTION_MULTISELL_UPDATE AUCTION_MULTISELL_FAILURE
	BAG_UPDATE_COOLDOWN ITEM_LOCK_CHANGED QUEST_ACCEPTED BAG_NEW_ITEMS_UPDATED PLAYER_EQUIPMENT_CHANGED INVENTORY_SEARCH_UPDATE
	UNIT_QUEST_LOG_CHANGED EQUIPMENT_SETS_CHANGED PLAYER_MONEY CURRENCY_DISPLAY_UPDATE ADDON_LOADED PLAYER_LOGOUT PLAYER_LOGIN
	PLAYER_LEVEL_UP CURSOR_CHANGED GET_ITEM_INFO_RECEIVED ADDON_ACTION_BLOCKED ADDON_ACTION_FORBIDDEN
	TRANSMOG_COLLECTION_SOURCE_ADDED TRANSMOG_COLLECTION_SOURCE_REMOVED]]):gmatch("%S+") do EVENTS[event] = true end
WOW_PROJECT_MAINLINE, WOW_PROJECT_CLASSIC, WOW_PROJECT_BURNING_CRUSADE_CLASSIC, WOW_PROJECT_WRATH_CLASSIC, WOW_PROJECT_CATACLYSM_CLASSIC,
	WOW_PROJECT_CAMELOT = 1, 2, 5, 11, 14, 18
WOW_PROJECT_ID = WOW_PROJECT_CAMELOT
Enum = {
	GameRule = {},
	BagIndex = { Keyring = -1, Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5, Characterbanktab = -2 },
	BankType = { Character = 0, Guild = 1, Account = 2 },
	ItemQuality = { Poor = 0, Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Artifact = 6, Heirloom = 7 },
	ItemClass = { Consumable = 0, Container = 1, Weapon = 2, Gem = 3, Armor = 4, Reagent = 5, Projectile = 6, Tradegoods = 7, Recipe = 9,
		Quiver = 11, Questitem = 12, Key = 13, Miscellaneous = 15, Glyph = 16 },
	PlayerInteractionType = { TradePartner = 1, Merchant = 5, Banker = 8, MailInfo = 17, Auctioneer = 21, BlackMarketAuctioneer = 24,
		CharacterBanker = 67, AccountBanker = 68 },
	TooltipDataType = { Item = 0 },
}
for i = 1, 9 do Enum.BagIndex["CharacterBankTab_" .. i], Enum.BagIndex["AccountBankTab_" .. i] = 5 + i, 14 + i end
BACKPACK_CONTAINER, KEYRING_CONTAINER, NUM_BAG_SLOTS, NUM_REAGENTBAG_SLOTS, NUM_TOTAL_EQUIPPED_BAG_SLOTS, NUM_CONTAINER_FRAMES = 0, -1, 4, 1, 5, 6
NUM_CHARACTER_BANK_SLOTS, ITEM_INVENTORY_BANK_BAG_OFFSET = 9, 5
for i, n in ipairs({ "CLASSIC", "BURNING_CRUSADE", "WRATH_OF_THE_LICH_KING", "CATACLYSM", "MISTS_OF_PANDARIA", "WARLORDS_OF_DRAENOR",
	"LEGION", "BATTLE_FOR_AZEROTH", "SHADOWLANDS", "DRAGONFLIGHT", "WAR_WITHIN" }) do _G["LE_EXPANSION_" .. n], _G["EXPANSION_NAME" .. (i - 1)] = i - 1, n end

local CLASSES = { [0] = "Consumable", "Container", "Weapon", "Gem", "Armor", "Reagent", "Projectile", "Trade Goods", nil, "Recipe", nil, "Quiver", "Quest", "Key", nil, "Miscellaneous" }
CLASSES[9], CLASSES[11], CLASSES[12], CLASSES[13], CLASSES[15] = "Recipe", "Quiver", "Quest", "Key", "Miscellaneous"
ITEMS = { -- name, quality, class, subclass, stack, equip slot, sell price, subclass ID
	[6948] = { "Hearthstone", 1, 15, "Junk", 1, "", 0 }, [118] = { "Minor Healing Potion", 1, 0, "Potion", 5, "", 5 },
	[2589] = { "Linen Cloth", 1, 7, "Cloth", 20, "", 13, 5 },
	[2840] = { "Copper Bar", 1, 7, "Metal & Stone", 20, "", 10, 7 }, [2770] = { "Copper Ore", 1, 7, "Metal & Stone", 20, "", 5, 7 },
	[2678] = { "Mild Spices", 1, 7, "Other", 20, "", 2, 11 }, [7067] = { "Elemental Earth", 1, 7, "Elemental", 10, "", 100, 10 },
	[4540] = { "Tough Hunk of Bread", 1, 0, "Food & Drink", 20, "", 1, 5 }, [159] = { "Refreshing Spring Water", 1, 0, "Food & Drink", 20, "", 1, 5 },
	[2454] = { "Elixir of Lion's Strength", 1, 0, "Elixirs", 5, "", 20, 2 }, [2862] = { "Rough Sharpening Stone", 1, 0, "Other", 20, "", 3, 8 },
	[5342] = { "Raptor Punch", 1, 0, "Food & Drink", 5, "", 3, 5 }, [5473] = { "Scorpid Surprise", 1, 0, "Food & Drink", 5, "", 3, 5 }, [4536] = { "Smelling Salts", 1, 0, "Other", 5, "", 3, 8 },
	[2835] = { "Rough Stone", 1, 7, "Metal & Stone", 20, "", 3, 7 }, [12810] = { "Enchanted Leather", 1, 7, "Leather", 20, "", 100, 6 },
	[2934] = { "Ruined Leather Scraps", 1, 7, "Leather", 20, "", 7, 6 }, [5117] = { "Vibrant Plume", 1, 7, "Other", 5, "", 9, 11 }, [7073] = { "Broken Fang", 0, 15, "Junk", 5, "", 6 },
	[1482] = { "Shadowfang", 3, 2, "One-Handed Swords", 1, "INVTYPE_WEAPON", 500 }, [2512] = { "Rough Arrow", 1, 6, "Arrow", 200, "INVTYPE_AMMO", 0 },
	[4496] = { "Small Brown Pouch", 1, 1, "Bag", 1, "INVTYPE_BAG", 125 }, [5396] = { "Key to Searing Gorge", 1, 13, "Key", 1, "", 0 },
	[5519] = { "Iron Pike", 1, 12, "Quest", 20, "", 0 }, [7973] = { "Big-mouth Clam", 1, 15, "Junk", 20, "", 0 },
	-- Bind on equip (the last value)
	[1121] = { "Feet of the Lynx", 3, 4, "Leather", 1, "INVTYPE_FEET", 900, 2, 2 }, [2244] = { "Krol Blade", 4, 2, "One-Handed Swords", 1, "INVTYPE_WEAPON", 9000, 7, 2 },
	[12996] = { "Band of Purification", 3, 4, "Miscellaneous", 1, "INVTYPE_FINGER", 700, 0, 2 }, [4500] = { "Traveler's Backpack", 3, 1, "Bag", 1, "INVTYPE_BAG", 8750, 0, 2 },
}
local function itemId(x) return tonumber(x) or tonumber(tostring(x):match("item:(%d+)")) end
local function link(id) return ("|cnIQ%d:|Hitem:%d::::::::60:1484:::::::::|h[%s]|h|r"):format(ITEMS[id][2], id, ITEMS[id][1]) end
UNKNOWN_ITEMS = {} -- items the client has no data for yet: it answers nil, asks the server and fires GET_ITEM_INFO_RECEIVED
C_Item = {
	GetItemInfo = function(x) local id = itemId(x) local i = ITEMS[id] if not i or UNKNOWN_ITEMS[id] then return end
		return i[1], link(id), i[2], 10, 1, CLASSES[i[3]], i[4], i[5], i[6], 1000 + id, i[7], i[3], i[8] or 0, i[9] or 0, 0, nil, i[3] == 7 end,
	GetItemClassInfo = function(c) return CLASSES[c] end, GetItemSubClassInfo = function(c, s) return c == 15 and s == 0 and "Junk" or "Subclass" .. c .. "." .. s end,
	GetItemFamily = function() return 0 end, GetItemQualityColor = function() return 1, 1, 1, "ffffffff" end,
	GetItemGUID = function(loc) return BAGS[loc.bagID][loc.slotIndex].guid end, DoesItemExist = function(loc) local bag, slot = loc:GetBagAndSlot() return bag ~= nil and BAGS[bag] ~= nil and BAGS[bag][slot] ~= nil end,
	IsCurioItem = function() return false end, IsCosmeticItem = function() return false end, IsCorruptedItem = function() return false end, IsDecorItem = function() return false end, IsRelicItem = function() return false end, GetItemIcon = function() return 1 end, IsLocked = function() return false end, CanBeRefunded = function() return false end,
	IsBound = function(loc) return BAGS[loc.bagID][loc.slotIndex].bound or false end,
	PickupItem = nothing, CanViewItemPowers = function() return false end, GetItemInventoryTypeByID = function() return 0 end,
}
Item = { CreateFromBagAndSlot = function() return { GetCurrentItemLevel = function() return 10 end } end }

-- Looks: item ID to look, each look with its sources; a source has the ID of its item here
LOOKS, COLLECTED = { [1121] = 7, [2244] = 8 }, {}
local LOOK_SOURCES = { [7] = { 1121, 90001 }, [8] = { 2244 } }
C_TransmogCollection = {
	GetItemInfo = function(x) local id = itemId(x) if LOOKS[id] then return LOOKS[id], id end end,
	GetAllAppearanceSources = function(look) return LOOK_SOURCES[look] end,
	PlayerHasTransmogItemModifiedAppearance = function(source) return COLLECTED[source] or false end,
}

-- Bags: BAGS[bag] = { size = n, [slot] = { id =, count =, guid = } }
BAGS = { [-1] = { size = 4 }, [0] = { size = 16 }, [1] = { size = 6 }, [2] = { size = 0 }, [3] = { size = 0 }, [4] = { size = 0 }, [5] = { size = 0 } }
for i = 6, 14 do BAGS[i] = { size = 0 } end
BAGS[6].size, BAGS[7].size = 28, 6
local guid = 0
function put(bag, slot, id, count) guid = guid + 1 BAGS[bag][slot] = { id = id, count = count or 1, guid = "Item-" .. guid } end
put = native(put) -- the game fills the bags, whoever ran before
local function at(bag, slot) return BAGS[bag] and BAGS[bag][slot] end
local function numFree(bag) local n = 0 for i = 1, BAGS[bag].size do if not BAGS[bag][i] then n = n + 1 end end return n end
used, moved, sorted, cursor = {}, {}, {}, nil
-- Protected: an addon may not use an item, and a click it had a hand in is blocked (ADDON_ACTION_FORBIDDEN).
local function useItem(bag, slot, unit, bankType)
	local by = debug.getstacktaint()
	for _, v in ipairs({ bag, slot, bankType }) do by = by or debug.getvaluetaint and debug.getvaluetaint(v) end
	tinsert(used, { bag = bag, slot = slot, bankType = bankType, blockedBy = by })
end
C_Container = {
	GetContainerNumSlots = function(bag) return BAGS[bag] and BAGS[bag].size or 0 end,
	GetContainerNumFreeSlots = function(bag) return BAGS[bag] and numFree(bag) or 0, 0 end,
	GetContainerFreeSlots = function(bag) local t = {} for i = 1, BAGS[bag].size do if not BAGS[bag][i] then t[#t + 1] = i end end return t end,
	GetContainerItemID = function(bag, slot) local i = at(bag, slot) return i and i.id end,
	GetContainerItemLink = function(bag, slot) local i = at(bag, slot) return i and link(i.id) end,
	GetContainerItemInfo = function(bag, slot) local i = at(bag, slot) return i and { iconFileID = 1000 + i.id, stackCount = i.count, isLocked = i.locked or false,
		quality = not UNKNOWN_ITEMS[i.id] and ITEMS[i.id][2] or nil, isFiltered = false, hyperlink = link(i.id), itemID = i.id, hasLoot = i.id == 7973 } end,
	GetContainerItemQuestInfo = function(bag, slot) local i = at(bag, slot) return { isQuestItem = i and ITEMS[i.id][3] == 12 or false } end,
	GetContainerItemCooldown = function() return 0, 0, 1 end, GetContainerItemPurchaseInfo = nothing, IsBattlePayItem = function() return false end,
	ContainerIDToInventoryID = function(bag) return 30 + bag end, ShowContainerSellCursor = nothing, SocketContainerItem = nothing,
	SplitContainerItem = nothing, SortBags = function() tinsert(sorted, "bags") end, SortBank = function(t) tinsert(sorted, "bank" .. t) end,
	PickupContainerItem = function(bag, slot)
		if pickupBlocked and pickupBlocked(bag, slot) then return fire("ADDON_ACTION_BLOCKED", "AdiBags", "PickupContainerItem()") end
		local there = at(bag, slot)
		if cursor and there and there.id == cursor.item.id then there.count = there.count + cursor.item.count BAGS[cursor.bag][cursor.slot], cursor = nil, nil
		elseif cursor then
			BAGS[bag][slot], BAGS[cursor.bag][cursor.slot] = cursor.item, there
			tinsert(moved, { from = cursor.bag, to = bag, swapped = there ~= nil })
			cursor = nil
		elseif there then cursor = { bag = bag, slot = slot, item = there } end
	end,
}
-- The game sorts in combat too (seen in the game for the bags); a test can make it refuse.
for _, name in ipairs({ "SortBags", "SortBank" }) do
	local sort = C_Container[name]
	C_Container[name] = function(...) if sortBlocked then return fire("ADDON_ACTION_BLOCKED", "AdiBags", name .. "()") end return sort(...) end
end
for k, fn in pairs(C_Container) do C_Container[k] = native(fn) end
C_Container.UseContainerItem = useItem
CursorHasItem = native(function() return cursor ~= nil end)
DEFAULT_CHAT_FRAME = { AddMessage = nothing }
ClearCursor = native(function() cursor = nil end)
GetCursorInfo = native(function() if cursor then return "item", cursor.item.id, link(cursor.item.id) end end)
closedBank = 0
tabsBought = 2
CooldownFrame_Set = nothing
C_Bank = {
	CloseBankFrame = function() if atBank then atBank = false closedBank = closedBank + 1 leaveNPC(Enum.PlayerInteractionType.Banker) end end,
	AreAnyBankTypesViewable = function() return true end, CanViewBank = function(t) return t == 0 end, CanUseBank = function(t) return t == 0 end,
	FetchNumPurchasedBankTabs = function() return tabsBought end, FetchMaxNumBankTabs = function() return 9 end,
	FetchPurchasedBankTabData = function() local t = {} for i = 1, tabsBought do t[i] = { ID = 5 + i, bankType = 0, name = "Tab " .. i } end return t end,
	FetchPurchasedBankTabIDs = function() local t = {} for i = 1, tabsBought do t[i] = 5 + i end return t end,
	FetchNextPurchasableBankTabData = function() return { tabCost = 1000, canAfford = true, purchasePromptTitle = "", purchasePromptBody = "" } end,
	ShouldUsePlayerBagsInBank = function() return true end, HasMaxBankTabs = function() return false end, CanPurchaseBankTab = function() return true end,
}
for k, fn in pairs(C_Bank) do C_Bank[k] = native(fn) end

for name in ([[PlaySound MoneyFrame_SetType MoneyFrame_Update SmallMoneyFrame_OnLoad SetItemRef StaticPopup_Show ResetCursor ShowInspectCursor SetCursorHoveredItem ClearCursorHoveredItem GameTooltip_Hide
	GameTooltip_ShowCompareItem MerchantFrame_ResetRefundItem MerchantFrame_SetRefundItem CursorUpdate UpdateContainerFrameAnchors SetCVar
	UIDropDownMenu_AddButton ToggleDropDownMenu PickupBagFromSlot CloseDropDownMenus RegisterUIPanel ContainerFrameItemButton_CalculateItemTooltipAnchors]]):gmatch("%S+") do _G[name] = native(nothing) end
for name in ([[IsAltKeyDown IsShiftKeyDown IsControlKeyDown IsModifierKeyDown IsModifiedClick SpellIsTargeting SpellCanTargetItem
	SpellCanTargetItemID IsInventoryItemLocked PutItemInBag CloseWindows]]):gmatch("%S+") do _G[name] = native(function() return false end) end
-- The key held down for a modified click, such as "AUTOLOOTTOGGLE"
local heldKey
holdKey = native(function(what) heldKey = what end)
IsModifiedClick = native(function(what) return heldKey ~= nil and (what == nil or what == heldKey) end)
GetCVarBool = native(function(name) return name == "showKeyring" end)
GetInventoryItemTexture = native(function(_, slot) return BAGS[slot - 30] and BAGS[slot - 30].size > 0 and 7 or nil end)
SetCursorHoveredItemTradeItem = nothing
GetInventoryItemLink, GetInventoryItemID = native(nothing), native(nothing)
UnitNameUnmodified = native(function() return "Tester" end) C_System = { GetFrameStack = nothing }
UnitName = native(function() return "Tester" end) UnitLevel = native(function() return 60 end) GetRealmName = native(function() return "Realm" end)
UnitClass = native(function() return "Druid", "DRUID" end) UnitRace = native(function() return "Tauren", "Tauren" end)
UnitFactionGroup = native(function() return "Horde", "Horde" end) GetLocale = native(function() return "enUS" end) GetCurrentRegion = native(function() return 1 end)
GetCurrentRegionName = native(function() return "US" end) GetMoney = native(function() return 12345 end)
GetCoinTextureString = native(function(c) return c .. "c" end) BreakUpLargeNumbers = native(tostring)
InCombatLockdown = native(function() return inCombat or false end)
IsLoggedIn = native(function() return true end)
MAX_PLAYER_LEVEL, SOUNDKIT = 60, setmetatable({}, { __index = function(_, k) return k end })
for name, text in pairs({ BANK = "Bank", ERR_NOT_IN_COMBAT = "You can't do that while in combat.", BANK_BAG = "Bank bag", BANK_BAG_PURCHASE = "Buy a bank bag slot", BANKSLOTPURCHASE = "Purchase", COSTS_LABEL = "Cost:",
	CLOSE = "Close", UNKNOWN = "Unknown", ADDON_LOAD_FAILED = "%s failed: %s", INVTYPE_WEAPON = "One-Hand" }) do _G[name] = text end
BAG_ITEM_QUALITY_COLORS, ITEM_QUALITY_COLORS = {}, {}
for i = 0, 8 do BAG_ITEM_QUALITY_COLORS[i], ITEM_QUALITY_COLORS[i] = { r = 1, g = 1, b = 1 }, { r = 1, g = 1, b = 1, hex = "|cffffffff" } end
QuestDifficultyColors = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1 } end })
ITEM_SEARCHBAR_LIST, UISpecialFrames, SlashCmdList, hash_SlashCmdList, StaticPopupDialogs = {}, {}, {}, {}, {}
C_AddOns = { IsAddOnLoaded = function() return false end, LoadAddOn = function() return false, "MISSING" end, GetAddOnMetadata = function() return "test" end, EnableAddOn = nothing }
C_CVar = { SetCVar = nothing, SetCVarBitfield = nothing }
C_EquipmentSet = { GetEquipmentSetIDs = function() return {} end, GetEquipmentSetInfo = nothing, GetItemIDs = nothing, GetItemLocations = nothing }
C_CurrencyInfo = { GetCurrencyListSize = function() return 0 end, GetCurrencyListInfo = nothing, GetBackpackCurrencyInfo = nothing, GetCurrencyInfo = nothing, ExpandCurrencyList = nothing }
C_NewItems = { IsNewItem = function() return false end, RemoveNewItem = nothing }
C_AuctionHouse = { IsSellItemValid = function() return false end }
local function no() return false end
C_AzeriteEmpoweredItem, C_Soulbinds = { IsAzeriteEmpoweredItemByID = no, IsAzeriteEmpoweredItem = no }, { IsItemConduitByItemInfo = no }
C_AzeriteItem, C_TradeSkillUI = { FindActiveAzeriteItem = nothing }, { GetItemReagentQualityInfo = nothing,
	GetTradeSkillDisplayName = function(id) return ({ [165] = "Leatherworking", [185] = "Cooking", [186] = "Mining", [197] = "Tailoring", [164] = "Blacksmithing", [333] = "Enchanting" })[id] or error("no profession " .. tostring(id)) end, GetItemCraftedQualityInfo = nothing,
	GetItemReagentQualityByItemInfo = nothing, GetItemCraftedQualityByItemInfo = nothing }
C_ItemSocketInfo, C_MountJournal = { IsArtifactRelicItem = function() return false end }, { IsItemMountEquipment = function() return false end }
C_PlayerInfo = { CanPlayerUseMountEquipment = function() return false end }
C_Cursor = { GetCursorItem = nothing }
C_GameRules = { IsGameRuleActive = function() return false end }
C_ActionBar = { ShouldShowKeyring = function() return true end }
GetKeyRingSize = native(function() return 4 end)
TooltipUtil = { ShouldDoItemComparison = function() return false end }
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) tooltipCall = fn end }
InputUtil = { IsGamepadUIEnabled = function() return false end }
LinkUtil = { ExtractLink = function(l) return l:match("|H(%a+):(.-)|h(.-)|h") end }
EventRegistry = { TriggerEvent = nothing, RegisterCallback = nothing, RegisterFrameEventAndCallback = nothing }
Settings = { RegisterAddOnCategory = nothing, RegisterCanvasLayoutCategory = function() return {} end, OpenToCategory = nothing }
BackdropTemplateMixin = {}
AddonCompartmentFrame = { RegisterAddon = nothing }
local font = { GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end, GetTextColor = function() return 1, 1, 1, 1 end, GetShadowColor = function() return 0, 0, 0, 0 end,
	GetShadowOffset = function() return 0, 0 end, GetSpacing = function() return 0 end, GetJustifyH = function() return "LEFT" end, GetJustifyV = function() return "TOP" end,
	SetFont = nothing, SetTextColor = nothing, SetFontObject = nothing, CopyFontObject = nothing, SetShadowColor = nothing, SetShadowOffset = nothing }
GameFontHighlightLarge, GameFontNormalLeft, NumberFontNormalLarge, NumberFontNormal = font, font, font, font
CreateFont = function() return setmetatable({}, { __index = font }) end
StackSplitFrame = new("Frame", "StackSplitFrame", UIParent) S(StackSplitFrame).shown = false
for _, name in ipairs({ "MerchantFrame", "MailFrame", "TradeFrame", "GuildBankFrame" }) do S(new("Frame", name, UIParent)).shown = false end

-- Blizzard's code -------------------------------------------------------------------------------------------------------------
-- Names its files read while loading that the tests don't need answer with a do-nothing value; at run time nothing is hidden.
local any = {}
setmetatable(any, { __index = function() return any end, __call = function() return any end, __add = function() return 1 end, __concat = function() return "" end })
local function blizzard(key)
	local lenient, was = { _G, Enum, SOUNDKIT, C_Bank, C_Container, InputUtil }, {}
	for i, t in ipairs(lenient) do was[i] = getmetatable(t) setmetatable(t, { __index = function() return any end }) end
	loading = true
	local ok, err = pcall(assert(loadstring(BLIZZARD[key], "@Blizzard/" .. key .. ".lua")), "Blizzard", {})
	for i, t in ipairs(lenient) do setmetatable(t, was[i]) end
	loading = false
	if not ok then error(err, 0) end
end
blizzard("MIXIN")
blizzard("ITEM_LOCATION")
local bankedItemContext = BAG_ITEM_QUALITY_COLORS
CallbackRegistryMixin = { OnLoad = nothing, GenerateCallbackEvents = function(m, list) m.Event = {} for _, e in ipairs(list) do m.Event[e] = e end end, TriggerEvent = nothing, AddDynamicEventMethod = nothing }
CallbackRegistrantMixin = { OnShow = nothing, OnHide = nothing }
Constants = { InventoryConstants = { NumBagSlots = 4, NumReagentBagSlots = 1 } }
-- A UI panel: Blizzard's manager remembers it, and what it remembers must stay untainted or panels stop opening in combat.
PANELS = {}
function ShowUIPanel(f) f:Show() PANELS.left = f end
function HideUIPanel(f) if f:IsShown() then f:Hide() PANELS.left = nil end end
blizzard("ITEM_BUTTON_SHARED")
blizzard("ITEM_BUTTON")
blizzard("INTERACTION")
blizzard("CONTAINER")
MIXIN_BANK_PANEL, SidePanelTabButtonMixin = nil, {}
blizzard("BANK_TEMPLATES")
blizzard("BANK")
for k, v in pairs(_G) do if v == any then _G[k] = nil end end
ContainerFrame_GetExtendedPriceString = function() return false end
CanOpenPanels = function() return true end
CanAutoSetGamePadCursorControl = function() return false end
SetButtonPulse = nothing
UIErrorsFrame = { AddMessage = nothing, AddExternalErrorMessage = nothing }

local shownBags = {}
function ContainerFrameSettingsManager:IsUsingCombinedBags() return false end
ContainerFrameContainer = { ContainerFrames = {} }
for i = 1, NUM_CONTAINER_FRAMES do
	local f = new("Frame", "ContainerFrame" .. i, UIParent)
	S(f).shown = false
	function f:MatchesBagID(id) return self:GetID() == id end
	function f:IsBackpack() return self:GetID() == 0 end
	function f:CanUseForBagID() return true end
	function f:EnumerateValidItems() return ipairs({}) end
	ContainerFrameContainer.ContainerFrames[i] = f
end
ContainerFrameCombinedBags = new("Frame", "ContainerFrameCombinedBags", UIParent)
S(ContainerFrameCombinedBags).shown = false
function ContainerFrameCombinedBags:IsBagOpen() return nil end
function ContainerFrame_GenerateFrame(frame, size, id) frame.size = size frame:SetID(id) frame:Show() end

BankPanel = new("Frame", "BankPanel")
for k, v in pairs(BankPanelMixin) do BankPanel[k] = v end
-- What the panel draws is not under test; its bank type and tab are.
bankDrawn = 0
function BankPanel:Reset() bankDrawn = bankDrawn + 1 end
function BankPanel:InitializePurchaseTab() end
function BankPanel:CloseAllBankPopups() end
BankPanel.TabSettingsMenu = new("Frame", nil, BankPanel)
FrameUtil = { RegisterFrameForEvents = nothing, UnregisterFrameForEvents = nothing }
ItemButtonUtil = { TriggerEvent = nothing, Event = {}, MarkItemSelectionFromBag = nothing, ClearPendingItemSelectionSource = nothing }
C_Spell = { GetSpellName = function(id) return ({ [430] = "Drink", [433] = "Food" })[id] end, TargetSpellIsEnchanting = function() return false end }
BankFrame = new("Frame", "BankFrame", UIParent)
S(BankFrame).shown = false
for _, m in ipairs({ BankFrameBaseMixin, BankFrameMixin }) do for k, v in pairs(m) do BankFrame[k] = v end end
for _, m in ipairs({ "RefreshBagButtons", "RefreshPageTabs", "GenerateBankTypeTabRow" }) do BankFrame[m] = nothing end -- drawing
BankFrame.BankPanel = BankPanel
BankPanel.MoneyDisplay = { Refresh = nothing }
C_Bank.PurchaseBankTab = function() error("ADDON_ACTION_FORBIDDEN PurchaseBankTab") end
BankPanel:SetParent(BankFrame)
for f, scripts in pairs({ [BankFrame] = { "OnShow", "OnHide", "OnEvent" }, [BankPanel] = { "OnShow", "OnHide" } }) do
	for _, script in ipairs(scripts) do S(f).scripts[script] = f[script] end
end
CreateFramePool = function() return { ReleaseAll = nothing, Acquire = nothing } end
BankFrame:OnLoad()
manager = {}
for k, v in pairs(PlayerInteractionFrameManagerMixin) do manager[k] = v end
BankFrame_Open = BankFrame_Open

function visitNPC(kind)
	if kind == Enum.PlayerInteractionType.Banker then atBank = true fire("BANKFRAME_OPENED") manager:ShowFrame(kind) end
	if kind == Enum.PlayerInteractionType.Merchant then MerchantFrame:Show() end
	fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", kind)
end
function leaveNPC(kind)
	if kind == Enum.PlayerInteractionType.Banker then atBank = false fire("BANKFRAME_CLOSED") securecallfunction(manager.HideFrame, manager, kind) end
	if kind == Enum.PlayerInteractionType.Merchant then MerchantFrame:Hide() end
	fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", kind)
end
visitNPC, leaveNPC = native(visitNPC), native(leaveNPC)
-- Escape: the game's own code hides its special windows and the open panel.
function CloseSpecialWindows() return nil end
function CloseAllWindows() CloseAllBags() if PANELS.left then HideUIPanel(PANELS.left) end CloseSpecialWindows() end

-- The addon -------------------------------------------------------------------------------------------------------------------
local function load(files, addon, ...)
	for _, file in ipairs(files) do dispatch(Elune.addon(addon, file.src, "@" .. file.name), ...) end
end
function LoadAdiBags(saved)
	load(LIBS, "AdiBags")
	Elune.call(Elune.addon("AdiBags", [[
		local LSM = LibStub:NewLibrary("LibSharedMedia-3.0", 1)
		LSM.MediaType = { BACKGROUND = "background", BORDER = "border", FONT = "font" }
		LSM.callbacks = LibStub("CallbackHandler-1.0"):New(LSM)
		function LSM:Fetch(_, key) return key end
		function LSM:HashTable() return {} end
		function LSM:List() return {} end
		function LSM:Register() end
	]]))
	AdiBagsDB = saved
	local ns = {}
	load(FILES, "AdiBags", "AdiBags", ns)
	fire("ADDON_LOADED", "AdiBags")
	fire("PLAYER_LOGIN")
	fire("PLAYER_ENTERING_WORLD")
	wait()
	return ns
end
function LoadConfig() load(CONFIG_LIBS, "AdiBags") load(CONFIG_FILES, "AdiBags", "AdiBags_Config", {}) end
-- What a section holds: { [section name] = { "Item x3", ... } }
function Sections(ns, bagName)
	local out, frame = {}, ns:GetModule(bagName):GetFrame()
	for _, section in pairs(frame.sections) do
		if section.count > 0 then
			out[section.name] = {}
			for button in pairs(section.buttons) do
				local info = button:GetItemId() and ITEMS[button:GetItemId()][1] or "(empty)"
				tinsert(out[section.name], info .. " x" .. button:GetCount())
			end
			sort(out[section.name])
			out[section.name] = table.concat(out[section.name], ", ")
		end
	end
	return out
end
function ItemButton(ns, bagName, bag, slot) return ns:GetModule(bagName):GetFrame().buttons[bag * 100 + slot]:GetRealButton() end
-- The player's click on a bag item: what the game was asked to do, and which addon got it blocked.
function useBagItem(ns, bagName, bag, slot)
	wipe(used)
	click(ItemButton(ns, bagName, bag, slot), "RightButton")
	local u = used[#used]
	if not u then return "nothing used" end
	return ("bag %s slot %s bank %s%s"):format(tostring(u.bag), tostring(u.slot), tostring(u.bankType), u.blockedBy and " BLOCKED by " .. u.blockedBy or "")
end
