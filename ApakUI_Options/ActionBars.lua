--[[ Action Bars: the look of the game's action buttons (module ApakUI_Actionbars).
Changes show at once; they are only images, so they work in combat too.
--]]

local _, ns = ...
local Core = ApakUI
local Label, Check, Dropdown, Slider, Heading = ns.Label, ns.Check, ns.Dropdown, ns.Slider, ns.Heading

local STYLES = { { 'radius', 'Radius (rounded corners)' }, { 'bevel', 'Bevel (cut corners)' } }
local METALS = { { 'gold', 'Gold (default)' }, { 'silver', 'Silver' } }
local EMPTY = {
	{ 'wings', 'Wings (default)' }, { 'alliance', 'Alliance' }, { 'horde', 'Horde' }, { 'none', 'Transparent' },
}
local STATUES = {
	{ 'wolf', 'Wolf (default)' }, { 'gryphon', 'Gryphon' }, { 'wyvern', 'Wyvern' }, { 'none', 'None' },
}
local FACES = { { 'in', 'Towards the bar (default)' }, { 'out', 'Away from the bar' } }

-- A colour that can be left alone (nil: the art's own). The colour is kept as { r, g, b } in db[key].
local function OptionalColor(frame, label, x, y, db, key, fallback, Changed)
	return ns.ColorButton(frame, label, x, y, function()
		local c, f = db[key], fallback()
		if c and c.r then
			return c.r, c.g, c.b
		end
		return f[1], f[2], f[3]
	end, function(r, g, b)
		db[key] = { r = r, g = g, b = b }
		Changed()
	end, function()
		db[key] = nil
		Changed()
	end)
end

-- A bar with a value of its own does not follow this page: the tooltip says which ones.
local function Used(widget, field)
	return ns.Tip(widget, function()
		return ns.NotUsedBy and ns.NotUsedBy(Core.Actionbars, field)
	end)
end

local function ButtonsTab(frame, db, Changed)
	Label(frame, '|cff999999Dresses the game\'s own action buttons. Their keybinds, cooldowns and clicks are untouched.|r', 16, -6,
		'GameFontHighlightSmall', 270)
	Used(Dropdown(frame, 'Button corners', 16, -36, STYLES, function()
		return db.cornerStyle
	end, function(value)
		db.cornerStyle = value
		Changed()
	end), 'cornerStyle')
	Used(Slider(frame, 'Corner size  |cff999999(px, 0 = square)|r', 16, -92, { 0, 12 }, 1, function()
		return db.cornerSize
	end, function(value)
		db.cornerSize = value
		Changed()
	end), 'cornerSize')
	Used(Dropdown(frame, 'Empty buttons', 16, -146, EMPTY, function()
		return db.empty
	end, function(value)
		db.empty = value
		Changed()
	end), 'empty')
	local outline = OptionalColor(frame, 'Button outline colour', 16, -204, db, 'borderColor', function()
		return Core.Actionbars.RoundColor.ring
	end, Changed)
	ns.Tip(outline, 'The outline turns gold / red / blue while pressed, out of range or without mana. Default: grey (#808080).')
	-- The size is shown in px (the game's own button is 36); it is kept as a % of that, as before.
	local base = Core.Actionbars.BaseSize('main')
	local size = Slider(frame, 'Button size  |cff999999(px, all bars)|r', 300, -40, { math.floor(base / 2), base * 2 }, 1, function()
		return math.floor(base * (db.buttonSize or 100) / 100 + 0.5)
	end, function(value)
		db.buttonSize = value / base * 100
		Changed()
	end)
	ns.Tip(size, 'Sizes change out of combat.')
	Used(size, 'buttonSize')
	Used(Check(frame, 'Solid red / blue over the whole button  |cff999999(out of range / no mana)|r', 300, -150, function()
		return db.unableFill ~= false
	end, function(value)
		db.unableFill = value
		Changed()
	end), 'unableFill')
	local overlay = Slider(frame, 'Overlay opacity  |cff999999(%)|r', 300, -190, { 0, 100 }, 5, function()
		return db.unableFillAlpha or 60
	end, function(value)
		db.unableFillAlpha = value
		Changed()
	end)
	Used(overlay, 'unableFillAlpha')
	ns.EnableWhen(function()
		return db.unableFill ~= false
	end, overlay)
	Used(Check(frame, 'Grey while on cooldown  |cff999999(not the global cooldown)|r', 300, -240, function()
		return db.cooldownGrey ~= false
	end, function(value)
		db.cooldownGrey = value
		Changed()
	end), 'cooldownGrey')
end

local function TextTab(frame, db, Changed)
	Label(frame, '|cff999999Hotkey top right, item count bottom right, macro name at the bottom.|r', 16, -6, 'GameFontHighlightSmall')
	local rows = {
		{ 'showHotkey', 'hotkeySize', 'Hotkeys', 'Hotkey size' },
		{ 'showCount', 'countSize', 'Item counts', 'Count size' },
		{ 'showName', 'nameSize', 'Macro names', 'Name size' },
	}
	for index, row in ipairs(rows) do
		local y = -34 - (index - 1) * 52 -- (each size slider stands next to its own checkbox)
		Used(Check(frame, row[3], 16, y - 12, function()
			return db[row[1]]
		end, function(value)
			db[row[1]] = value
			Changed()
		end), row[1])
		local size = Slider(frame, row[4] .. '  |cff999999(px)|r', 150, y, { 6, 24 }, 1, function()
			return db[row[2]]
		end, function(value)
			db[row[2]] = value
			Changed()
		end)
		Used(size, row[2])
		ns.EnableWhen(function()
			return db[row[1]]
		end, size)
	end
	Used(Dropdown(frame, 'Outline', 16, -198, { { 'outline', 'Outline (default)' }, { 'thick', 'Thick' }, { 'none', 'None' } }, function()
		return db.textOutline
	end, function(value)
		db.textOutline = value
		Changed()
	end), 'textOutline')
end

local function BarsTab(frame, db, Changed)
	-- Global: every bar gets it, also the ones that had a choice of their own.
	Used(Check(frame, 'A panel behind each bar  |cff999999(global)|r', 16, -10, function()
		return db.background
	end, function(value)
		db.background = value
		local AB = Core.Actionbars
		for _, key in ipairs({ 'main', 'bl', 'br', 'right', 'left', 'stance', 'pet' }) do
			AB.Set(key, 'background', nil)
		end
		Changed()
	end), 'background')
	Used(Dropdown(frame, 'Frame corners  |cff999999(global)|r', 300, -6, STYLES, function()
		return db.frameCornerStyle
	end, function(value)
		db.frameCornerStyle = value
		local AB = Core.Actionbars
		for _, key in ipairs({ 'main', 'bl', 'br', 'right', 'left', 'stance', 'pet' }) do
			AB.Set(key, 'frameCornerStyle', nil)
		end
		Changed()
	end), 'frameCornerStyle')
	OptionalColor(frame, 'Frame outline colour', 16, -50, db, 'frameColor', function()
		return Core.Actionbars.RoundColor.ring
	end, Changed)
	Used(Slider(frame, 'Frame corner size  |cff999999(px, 0 = square)|r', 16, -78, { 0, 12 }, 1, function()
		return db.frameCornerSize
	end, function(value)
		db.frameCornerSize = value
		Changed()
	end), 'frameCornerSize')
	Used(Slider(frame, 'Background opacity  |cff999999(%)|r', 300, -78, { 0, 100 }, 5, function()
		return db.backdropAlpha
	end, function(value)
		db.backdropAlpha = value
		Changed()
	end), 'backdropAlpha')
	Used(Slider(frame, 'Frame padding  |cff999999(px, round the buttons)|r', 16, -138, { 0, 24 }, 1, function()
		return db.padding
	end, function(value)
		db.padding = value
		Changed()
	end), 'padding')
	Used(Slider(frame, 'Button spacing  |cff999999(px)|r', 300, -138, { 0, 20 }, 1, function()
		return db.buttonGap
	end, function(value)
		db.buttonGap = value
		Changed()
	end), 'buttonGap')
	Label(frame, "|cff999999Where each bar goes, which way it runs and its size are on its own page, under Action Bars.|r", 16, -216,
		'GameFontHighlightSmall')
end

local STATUE_ANCHORS = {
	{ 'main', 'The main bar (default)' }, { 'bl', 'The bottom left bar' }, { 'br', 'The bottom right bar' },
	{ 'right', 'The right bar' }, { 'left', 'The right bar 2' }, { 'stance', 'The stance bar' }, { 'screen', 'The screen' },
}
local STATUE_PLACES = {
	{ 'left-bottom', 'Left of it, at the bottom' }, { 'left-middle', 'Left of it, in the middle' }, { 'left-top', 'Left of it, at the top' },
	{ 'right-bottom', 'Right of it, at the bottom' }, { 'right-middle', 'Right of it, in the middle' }, { 'right-top', 'Right of it, at the top' },
}

local function StatuesTab(frame, db, Changed)
	Slider(frame, 'Statue scale  |cff999999(%)|r', 16, -10, { 50, 200 }, 5, function()
		return db.sideSize
	end, function(value)
		db.sideSize = value
		Changed()
	end)
	for index, side in ipairs({ 'Left', 'Right' }) do
		local y = -70 - (index - 1) * 210
		local function Key(name)
			return 'side' .. side .. name
		end
		local function OnScreen()
			return db[Key('Anchor')] == 'screen'
		end
		ns.Section(frame, side .. ' side', 16, y, 560)
		Dropdown(frame, 'Statue', 16, y - 24, STATUES, function()
			return db['side' .. side]
		end, function(value)
			db['side' .. side] = value
			Changed()
		end)
		Dropdown(frame, 'Looks', 300, y - 24, FACES, function()
			return db[Key('Face')]
		end, function(value)
			db[Key('Face')] = value
			Changed()
		end)
		local anchored = Dropdown(frame, 'Anchored to', 16, y - 74, STATUE_ANCHORS, function()
			return db[Key('Anchor')] or 'main'
		end, function(value)
			db[Key('Anchor')] = value
			Changed()
			frame:Hide() -- shown again: X and Y show the ones that fit the anchor
			frame:Show()
		end)
		ns.Tip(anchored, 'A bar: the statue stands beside its frame and follows it (size, frame, place); X, Y move it from there. The screen: X, Y are from the bottom centre.')
		local placed = Dropdown(frame, 'Side  |cff999999(of the bar it is anchored to)|r', 300, y - 74, STATUE_PLACES, function()
			return db[Key('Place')] or (side == 'Left' and 'left-bottom' or 'right-bottom')
		end, function(value)
			db[Key('Place')] = value
			Changed()
		end)
		ns.EnableWhen(function()
			return not OnScreen()
		end, placed)
		Slider(frame, side .. ' X offset  |cff999999(px, + = right)|r', 16, y - 124, { -2000, 2000 }, 1, function()
			if OnScreen() then
				return db[Key('PosX')] or 0
			end
			return db[Key('OffX')] or 0
		end, function(value)
			db[OnScreen() and Key('PosX') or Key('OffX')] = value
			Changed()
		end, nil, 100)
		Slider(frame, side .. ' Y offset  |cff999999(px, + = up)|r', 300, y - 124, { -1200, 1200 }, 1, function()
			if OnScreen() then
				return db[Key('PosY')] or 0
			end
			return db[Key('OffY')] or 0
		end, function(value)
			db[OnScreen() and Key('PosY') or Key('OffY')] = value
			Changed()
		end, nil, 100)
	end
end

local function MenuTab(frame, db, Changed)
	local micro, bagging = {}, {} -- (greyed while the part is not dressed)
	Check(frame, 'Dress the micro menu and put it at the bottom right', 16, -10, function()
		return db.micro
	end, function(value)
		db.micro = value -- read when the game loads: nothing changes until /reload
	end, true)
	micro[#micro + 1] = Slider(frame, 'Micro menu scale  |cff999999(%)|r', 16, -44, { 50, 200 }, 5, function()
		return db.microSize
	end, function(value)
		db.microSize = value
		Changed()
	end)
	micro[#micro + 1] = Slider(frame, 'Micro menu X offset  |cff999999(px, + = right)|r', 16, -104, { -600, 0 }, 1, function()
		return db.microX
	end, function(value)
		db.microX = value
		Changed()
	end)
	micro[#micro + 1] = Slider(frame, 'Micro menu Y offset  |cff999999(px, + = up)|r', 16, -164, { 0, 400 }, 1, function()
		return db.microY
	end, function(value)
		db.microY = value
		Changed()
	end)
	micro[#micro + 1] = Slider(frame, 'Button spacing  |cff999999(px)|r', 300, -44, { 0, 30 }, 1, function()
		return db.microGap
	end, function(value)
		db.microGap = value
		Changed()
	end)
	micro[#micro + 1] = Slider(frame, 'Button background darkness  |cff999999(%)|r', 300, -104, { 0, 100 }, 5, function()
		return db.microDark
	end, function(value)
		db.microDark = value
		Changed()
	end)
	Check(frame, 'Dress the bags and put them at the bottom right', 16, -236, function()
		return db.bags
	end, function(value)
		db.bags = value -- read when the game loads: nothing changes until /reload
	end, true)
	bagging[#bagging + 1] = Dropdown(frame, 'Big bag', 16, -266, { { 'B', 'Satchel (default)' }, { 'A', 'Backpack' } }, function()
		return db.bagStyle
	end, function(value)
		db.bagStyle = value
		Changed()
	end)
	bagging[#bagging + 1] = Dropdown(frame, 'Bag frames', 16, -316, METALS, function()
		return db.bagMetal
	end, function(value)
		db.bagMetal = value
		Changed()
	end)
	bagging[#bagging + 1] = Check(frame, 'Show the four small bags  |cff999999(the arrow opens / closes them)|r', 300, -274, function()
		return db.bagsOpen
	end, function(value)
		db.bagsOpen = value
		Changed()
	end)
	bagging[#bagging + 1] = Slider(frame, 'Bags X offset  |cff999999(px, + = right)|r', 16, -376, { -600, 0 }, 1, function()
		return db.bagsX
	end, function(value)
		db.bagsX = value
		Changed()
	end)
	bagging[#bagging + 1] = Slider(frame, 'Bags Y offset  |cff999999(px, + = up)|r', 16, -436, { 0, 400 }, 1, function()
		return db.bagsY
	end, function(value)
		db.bagsY = value
		Changed()
	end)
	bagging[#bagging + 1] = Slider(frame, 'Bags scale  |cff999999(%)|r', 300, -376, { 50, 200 }, 5, function()
		return db.bagsSize
	end, function(value)
		db.bagsSize = value
		Changed()
	end)

	ns.EnableWhen(function()
		return db.micro
	end, unpack(micro))
	ns.EnableWhen(function()
		return db.bags
	end, unpack(bagging))

	-- Two column dividers, one for the micro menu and one for the bags (the automatic one would run through both).
	local function Divider(top, bottom)
		local line = frame:CreateTexture(nil, 'ARTWORK')
		line:SetColorTexture(0.35, 0.35, 0.4, 0.8)
		line:SetPoint('TOPLEFT', 297, top)
		line:SetSize(1, top - bottom)
		return line
	end
	frame.apakColumnRule = Divider(-40, -224) -- the micro menu: from its first row to below its last
	Divider(-266, -490) -- the bags: from the check box to below the last slider (the line is the height of the left column)
end

-- The heading of a page of this file, and the module's settings (nil: it is not there, and the page says so).
local function Start(parent, title)
	Heading(parent, title)
	local AB = Core.Actionbars
	if not (AB and AB.db) then
		Label(parent, 'The Action Bars module is disabled or failed to load.\nTurn it on in General (needs /reload).', 16, -50,
			'GameFontHighlight')
		return
	end
	return AB.db, function()
		AB.ApplySkin()
	end
end

-- Bags & Micromenu: a page of its own, listed under Action Bars after the Encounter Bar (added in EachBar.lua).
function ns.BagsMenuPage(parent)
	local db, Changed = Start(parent, 'Bags & Micromenu')
	if not db then
		return
	end
	local body = CreateFrame('Frame', nil, parent)
	body.apakTab = true
	body:SetPoint('TOPLEFT', 0, -40)
	body:SetPoint('BOTTOMRIGHT')
	MenuTab(body, db, Changed)
end

local function ActionBarsPage(parent)
	local db, Changed = Start(parent, 'Action Bars')
	if not db then
		return
	end
	ns.Tabs(parent, {
		{ 'Buttons', ButtonsTab },
		{ 'Bars', BarsTab },
		{ 'Statues', StatuesTab },
		{ 'Texts', TextTab },
	}, db, Changed)
end

ns.Options:AddPage('actionbars', 'Action Bars', ActionBarsPage)
