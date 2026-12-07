--[[ Progress Bars: the experience / reputation / honor bar and the artifact power bar (module ApakUI_Progress).
Three tabs: General (one bar, the game's own bars, colours) and one for each bar (size, place, look, text). Every
change is drawn at once. --]]

local _, ns = ...
local Core = ApakUI
local Label, Check, Dropdown, Slider, Heading, Button = ns.Label, ns.Check, ns.Dropdown, ns.Slider, ns.Heading, ns.Button

local POINTS = ns.Points('TOP')
local COLORS = {
	{ 'xp', 'Experience' }, { 'xpBonus', 'Rested experience' }, { 'honor', 'Honor' }, { 'honorBonus', 'Honor bonus' },
	{ 'artifact', 'Artifact power' },
}
local PARTS = {
	{ 'label', 'Show labels' }, { 'value', 'Show current value' }, { 'max', 'Show maximum value' },
	{ 'bonus', 'Show rest / bonus' }, { 'remaining', 'Show remaining' }, { 'percent', 'Show percentage' },
}

-- A colour: a button that opens the game's picker and the colour beside it.
local function ColorRow(frame, PB, key, label, x, y)
	local function Paint(r, g, b)
		local color = PB.db.colors[key]
		color.r, color.g, color.b = r, g, b
		PB.Apply()
	end
	frame.swatches[key] = ns.ColorButton(frame, label, x, y, function()
		local color = PB.db.colors[key]
		return color.r, color.g, color.b
	end, Paint, function()
		local default = PB.Defaults.colors[key]
		Paint(default.r, default.g, default.b)
	end)
end

local function GeneralTab(frame, PB)
	frame.swatches = {}
	Check(frame, 'One bar  |cff999999(the artifact power joins the experience bar; the second bar goes away)|r', 16, -6, function()
		return PB.db.oneBar
	end, function(value)
		PB.db.oneBar = value
		PB.Rebuild()
	end)
	Check(frame, "Hide the game's own bars", 16, -32, function()
		return PB.db.hideGame
	end, function(value)
		PB.db.hideGame = value
	end, true)
	ns.Section(frame, 'Colours', 16, -76)
	for index, color in ipairs(COLORS) do
		ColorRow(frame, PB, color[1], color[2], 16, -100 - (index - 1) * 32)
	end
	Button(frame, 'Reset the colours', 16, -270, function()
		for key, default in pairs(PB.Defaults.colors) do
			local color = PB.db.colors[key]
			color.r, color.g, color.b, color.a = default.r, default.g, default.b, default.a
			frame.swatches[key].Paint()
		end
		PB.Apply()
	end)
	Label(frame, '|cff999999A click on a bar shows the next thing (experience, reputation, honor, artifact power).\n'
		.. '"Unlock frames" (top right) lets you drag a bar.|r', 16, -320, 'GameFontHighlightSmall', 560)
end

local function BarTab(frame, PB, key)
	local function Db()
		return PB.db.bars[key]
	end
	local function Get(field)
		return function()
			return Db()[field]
		end
	end
	local function Set(field)
		return function(value)
			Db()[field] = value
			PB.Apply()
		end
	end

	Check(frame, 'Segments  |cff999999(20 segments, or one plain bar)|r', 16, -6, function()
		return Db().segments > 1
	end, function(value)
		Db().segments = value and 20 or 1
		PB.Apply()
	end)
	Slider(frame, 'Width', 16, -36, { 50, 4096 }, 1, Get('width'), Set('width'))
	Slider(frame, 'Height', 16, -92, { 1, 100 }, 1, Get('height'), Set('height'))
	local segmentGap = Slider(frame, 'Segment spacing', 16, -148, { 0, 20 }, 1, Get('spacing'), Set('spacing'))
	ns.EnableWhen(function()
		return Db().segments > 1
	end, segmentGap)
	Slider(frame, 'Padding', 16, -204, { 0, 20 }, 1, Get('padding'), Set('padding'))
	Slider(frame, 'Scale', 16, -260, { 0.25, 3 }, 0.05, Get('scale'), Set('scale'), true)
	Slider(frame, 'Opacity', 16, -316, { 0, 1 }, 0.05, Get('opacity'), Set('opacity'), true)
	Slider(frame, 'Faded opacity  |cff999999(mouse not over it)|r', 16, -372, { 0, 1 }, 0.05, Get('fade'), Set('fade'), true)

	-- The right column: where the bar stands, then the extra options.
	ns.Section(frame, 'Position', 300, -6)
	Dropdown(frame, 'Screen point', 300, -30, POINTS, Get('point'), Set('point'))
	Slider(frame, 'X offset  |cff999999(px, + = right)|r', 300, -100, { -4000, 4000 }, 1, Get('x'), Set('x'), nil, 100)
	Slider(frame, 'Y offset  |cff999999(px, + = up)|r', 300, -156, { -4000, 4000 }, 1, Get('y'), Set('y'), nil, 100)
	ns.Section(frame, 'Extra options', 300, -230)
	local y = -256
	Check(frame, 'Always show the text', 300, y, Get('alwaysText'), Set('alwaysText'))
	y = y - 26
	Check(frame, 'Shorten the numbers  |cff999999(1.2M)|r', 300, y, Get('compress'), Set('compress'))
	y = y - 26
	if key == 'exp' then
		Check(frame, 'Switch by itself  |cff999999(to the one in use)|r', 300, y, Get('auto'), Set('auto'))
		y = y - 26
	end
	ns.Section(frame, 'In the text', 300, y - 8)
	for index, part in ipairs(PARTS) do
		Check(frame, part[2], 300, y - 26 - (index - 1) * 26, function()
			return Db().display[part[1]] and true or false
		end, function(value)
			Db().display[part[1]] = value
			PB.Apply()
		end)
	end

	local function Choices(kind)
		return ns.KeepOpen(function()
			local list = {}
			for _, name in ipairs(PB.MediaList(kind)) do
				list[#list + 1] = { name, name }
			end
			return list
		end)
	end
	Dropdown(frame, 'Font', 16, -428, Choices('font'), Get('font'), Set('font'))
	Dropdown(frame, 'Texture', 16, -484, Choices('statusbar'), Get('texture'), Set('texture'))
end

local function Page(parent)
	Heading(parent, 'Progression Bars')
	local PB = Core.Progress
	if not (PB and PB.db) then
		Label(parent, 'The Progression Bars module is disabled or failed to load.\nTurn it on in General (needs /reload).', 16, -50,
			'GameFontHighlight')
		return
	end
	ns.Tabs(parent, {
		{ 'General', function(frame) GeneralTab(frame, PB) end },
		{ 'Exp bar', function(frame) BarTab(frame, PB, 'exp') end },
		{ 'Artifact bar', function(frame) BarTab(frame, PB, 'artifact') end },
	})
end

ns.Options:AddPage('progress', 'Progression Bars', Page)
